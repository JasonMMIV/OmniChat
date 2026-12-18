// Built-in `generate_image` tool (P0).
//
// One tool, two modes:
//   * `images` omitted / empty  -> text-to-image (`/images/generations`).
//   * `images` non-empty        -> image-to-image / reference (`/images/edits`,
//                                  Agnes via generations + `extra_body.image`).
//
// The Add-ons kill switch (`workspace_tools_disabled_v1`) is the only thing
// that removes the tool. A missing image model keeps the tool advertised and
// returns an actionable `requires_user_action: select_image_model` error so the
// chat card can offer a Select model button.

import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../providers/settings_provider.dart';
import '../api/chat_api_service.dart';
import '../api/gemini_image_generation.dart';
import '../api/image_generation_result.dart';
import '../file/generated_image_store.dart';
import '../file/tool_image_access_ledger.dart';
import 'image_tool_budget.dart';
import 'image_tool_source_policy.dart';

typedef ImagePreviewPersister = Future<void> Function({
  required String content,
  required String imagePath,
  String? imageSha256,
});

abstract final class GenerateImageTool {
  GenerateImageTool._();

  static const String name = 'generate_image';

  static const List<String> aspectRatios = <String>[
    'auto',
    '1:1',
    '3:4',
    '4:3',
    '2:3',
    '3:2',
    '16:9',
    '9:16',
  ];

  /// Gemini Nano Banana resolutions. 8K is NB3-only; families without a
  /// resolution table reject any explicit value.
  static const List<String> resolutions = <String>['1K', '2K', '4K', '8K'];

  static const List<String> backgrounds = <String>[
    'auto',
    'transparent',
    'opaque',
  ];

  static const List<String> outputFormats = <String>['png', 'jpeg'];

  /// Maximum reference images across every supported model; the family limit
  /// is enforced after model resolution (OpenAI ≤4, NB3 14, …).
  static const int maxReferenceImages = 14;

  static const Set<String> _allowedArgs = <String>{
    'prompt',
    'images',
    'aspect_ratio',
    'resolution',
    'background',
    'output_format',
  };

  static Map<String, dynamic> definition() => <String, dynamic>{
    'type': 'function',
    'function': <String, dynamic>{
      'name': name,
      'description':
          'Generate exactly one image from a text prompt, or use existing '
          'images as references or image-to-image sources. The image is '
          'saved and shown to the user in the conversation, but it is not '
          'automatically attached to your context. The result includes the '
          'saved path: pass that path in images for a follow-up edit, or '
          'call file_view_image with the path if you need to inspect the '
          'image visually (when that tool is available). Omit images for '
          'text-to-image. Provide local image paths in images to use them as '
          'references or as the basis for a new image. The maximum reference '
          'count depends on the selected model (OpenAI-compatible 4, Gemini '
          'Nano Banana 3 up to 14); exceeding it returns invalid_arguments. '
          'Paths must come from a previous generate_image result, a '
          'workspace file, or the [image:<path>] marker in the current user '
          'message; remote URLs are rejected. One output image per call; do '
          'not loop on the same prompt. resolution/background/output_format '
          'apply only to models that support them (8K and transparent output '
          'are Nano Banana 3 only); an unsupported value returns '
          'option_not_supported. If the tool returns image_model_not_configured, '
          'stop and tell the user to choose an image model; the app shows a '
          'Select model card. If it returns image_to_image_not_supported, '
          'tell the user to choose a model that accepts source images. Do '
          'not claim to see visual details unless you actually received the '
          'image.',
      'parameters': <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'prompt': <String, dynamic>{
            'type': 'string',
            'minLength': 1,
            'maxLength': 4000,
            'description':
                'Detailed image prompt. Preserve the user intent; include '
                'subject, style, composition, lighting, and text only when '
                'the user asked for it. For image-to-image, describe the '
                'desired result; do not assume the source must be preserved.',
          },
          'images': <String, dynamic>{
            'type': 'array',
            'maxItems': maxReferenceImages,
            'items': <String, dynamic>{'type': 'string'},
            'description':
                'Optional local paths of source images to edit or use as '
                'references. Omit or leave empty for text-to-image. Copy '
                'the [image:<path>] marker from the user message when the '
                'user wants to edit an attached image. Do not pass remote '
                'URLs. The selected model may accept fewer than 14 paths.',
          },
          'aspect_ratio': <String, dynamic>{
            'type': 'string',
            'enum': aspectRatios,
            'description':
                'Optional aspect ratio. Omit to use the app image ratio '
                'setting (text-to-image) or preserve the source ratio '
                '(images provided). Use "auto" when the provider should '
                'decide.',
          },
          'resolution': <String, dynamic>{
            'type': 'string',
            'enum': resolutions,
            'description':
                'Optional output resolution. Omit for the provider default. '
                '8K is Nano Banana 3 only; other models accept 1K-4K or '
                'nothing at all.',
          },
          'background': <String, dynamic>{
            'type': 'string',
            'enum': backgrounds,
            'description':
                'Optional background handling. "transparent" (Nano Banana 3 '
                'only) forces a transparent PNG; "opaque" forces an opaque '
                'result; omit or "auto" lets the model decide.',
          },
          'output_format': <String, dynamic>{
            'type': 'string',
            'enum': outputFormats,
            'description':
                'Optional output image format. Transparent output is always '
                'PNG.',
          },
        },
        'required': <String>['prompt'],
        'additionalProperties': false,
      },
    },
  };

  /// Whether the tool is advertised to this chat model.
  ///
  /// Deliberately does NOT look at the image model selection: a user who has
  /// not configured one must still discover the feature through the card.
  static bool shouldAdvertise({
    required SettingsProvider settings,
    required String chatProviderKey,
    required String chatModelId,
  }) {
    if (!settings.isWorkspaceToolEnabled(name)) return false;
    try {
      final chatCfg = settings.getProviderConfig(chatProviderKey);
      if (ChatApiService.shouldUseOpenAIImagesApi(chatCfg, chatModelId)) {
        return false;
      }
    } catch (_) {
      return false; // fail closed: unknown chat provider
    }
    return true;
  }

  /// Runs one call. Never throws to the orchestration layer.
  static Future<String> execute({
    required SettingsProvider settings,
    required ImageToolBudget budget,
    required Map<String, dynamic> args,
    String? messageId,
    String? toolCallId,
    List<String> currentUserImagePaths = const <String>[],
    String? workspacePath,
    Set<http.Client>? activeClients,
    http.Client Function(ProviderConfig config)? httpClientFactory,
    ImagePreviewPersister? persistImagePreview,
    void Function(Map<String, dynamic> image)? onImageGenerated,
  }) async {
    http.Client? client;
    var reserved = false;
    try {
      final parsed = _validateArgs(args);
      if (parsed.error != null) {
        return _error('invalid_arguments', parsed.error!);
      }
      final prompt = parsed.prompt!;
      final imagePaths = parsed.images;
      final usedEdits = imagePaths.isNotEmpty;

      final model = _resolveModel(settings, edit: usedEdits);
      if (model.error != null) return model.error!;
      final config = model.config!;
      final modelId = model.modelId!;

      // Family-specific options are rejected before the request instead of
      // being dropped: the model card must explain why 8K/transparent failed.
      final isGemini = ChatApiService.isGeminiImageModel(config, modelId);
      if (isGemini) {
        final family = GeminiImageGeneration.familyOf(
          ChatApiService.apiModelId(config, modelId),
        );
        final caps = GeminiImageGeneration.capabilitiesOf(family);
        final effectiveRatio =
            (args['aspect_ratio'] as String?) ??
            (usedEdits ? 'auto' : settings.imageAspectRatio);
        try {
          GeminiImageGeneration.validateOptions(
            caps,
            aspectRatio: effectiveRatio,
            imageSize: parsed.resolution,
            background: parsed.background,
            outputFormat: parsed.outputFormat,
          );
        } on ImageToolException catch (e) {
          return _error(e.code, e.detail);
        }
        if (imagePaths.length > caps.maxReferenceImages) {
          return _error(
            'invalid_arguments',
            'The selected image model accepts at most '
                '${caps.maxReferenceImages} reference images.',
          );
        }
      } else if (parsed.resolution != null ||
          (parsed.background != null && parsed.background != 'auto') ||
          parsed.outputFormat != null) {
        return _error(
          'option_not_supported',
          'resolution, background and output_format are only supported by '
              'Gemini image models. Remove them and retry.',
        );
      }

      var sources = const <ImageToolSource>[];
      if (usedEdits) {
        final policy = ImageToolSourcePolicy(
          workspaceRoot: workspacePath,
          trustedPaths: ToolImageAccessLedger.snapshot(),
          currentUserImagePaths: currentUserImagePaths,
        );
        final resolved = <ImageToolSource>[];
        for (final path in imagePaths) {
          try {
            resolved.add(await policy.resolve(path));
          } on ImageToolSourceException catch (e) {
            return _error(e.code, e.detail);
          }
        }
        sources = resolved;
      }

      try {
        budget.reserveAttempt();
        reserved = true;
      } on ImageBudgetExceeded {
        return _error(
          'image_limit_reached',
          'This turn already used its image budget '
              '(${budget.maxSuccesses} images / ${budget.maxAttempts} attempts). '
              'Stop generating images and tell the user.',
        );
      }

      // The factory receives the **image** provider: the chat turn often runs
      // on a different provider (e.g. Claude OAuth chat + OpenRouter images),
      // so proxy/OAuth from the chat client would be the wrong credentials.
      client = httpClientFactory != null
          ? httpClientFactory(config)
          : http.Client();
      activeClients?.add(client);
      final payload = await ChatApiService.generateImageForTool(
        client,
        config,
        modelId,
        prompt,
        imagePaths: <String>[for (final s in sources) s.canonicalPath],
        aspectRatio:
            (args['aspect_ratio'] as String?) ??
            (usedEdits ? 'auto' : settings.imageAspectRatio),
        imageSize: parsed.resolution,
        background: parsed.background,
        outputFormat: parsed.outputFormat,
      );

      if (_wasCancelled(client, activeClients)) {
        budget.completeFailure();
        reserved = false;
        return _cancelled();
      }

      SavedGeneratedImage saved;
      try {
        saved = await GeneratedImageStore.save(
          payload.bytes,
          mime: payload.mime,
          usedEdits: usedEdits,
        );
      } on GeneratedImageStoreException catch (e) {
        budget.completeFailure();
        reserved = false;
        if (_wasCancelled(client, activeClients)) return _cancelled();
        return _error(e.code, e.detail);
      }

      if (_wasCancelled(client, activeClients)) {
        try {
          final file = File(saved.path);
          if (await file.exists()) await file.delete();
        } catch (_) {}
        budget.completeFailure();
        reserved = false;
        return _cancelled();
      }

      // Record the exact path *before* counting a success: if anything below
      // throws, the outer catch reports a failure for a file that already
      // exists, so the trust boundary must be established first.
      ToolImageAccessLedger.allow(saved.path);
      budget.completeSuccess();
      // The attempt is settled: anything throwing below must not be counted
      // as a second failure for a file that already exists.
      reserved = false;

      final note = usedEdits
          ? 'Image-to-image result saved and shown to the user in the '
                'conversation. It is not attached to your context '
                'automatically. Call file_view_image with the path if you '
                'need to inspect it visually; pass the path in images to '
                'keep editing it.'
          : 'Image generated and shown to the user in the conversation. It '
                'is not attached to your context automatically. Call '
                'file_view_image with the path if you need to inspect it '
                'visually; do not claim visual details you did not receive.';

      final content = jsonEncode(<String, dynamic>{
        'type': 'image_generation',
        'mode': usedEdits ? 'image_to_image' : 'text_to_image',
        'status': 'ok',
        'path': saved.path,
        'mime': saved.mime,
        'width': saved.width,
        'height': saved.height,
        'model': modelId,
        'aspect_ratio':
            (args['aspect_ratio'] as String?) ??
            (usedEdits ? 'auto' : settings.imageAspectRatio),
        if (parsed.resolution != null) 'resolution': parsed.resolution,
        if (parsed.background != null) 'background': parsed.background,
        if (parsed.outputFormat != null) 'output_format': parsed.outputFormat,
        if (usedEdits)
          'source_paths': <String>[for (final s in sources) s.canonicalPath],
        'note': note,
      });
      // The marker stays for the inline UI fallback/export, but
      // ToolImagePlan intentionally does not auto-attach generate_image
      // results to the next model round.
      final result = '$content\n[image:${saved.path}]';

      if (persistImagePreview != null) {
        // UI-only extras must never turn a successful generation into an
        // error result (or a second budget failure).
        try {
          await persistImagePreview(
            content: result,
            imagePath: saved.path,
            imageSha256: saved.sha256,
          );
        } catch (_) {}
      }
      onImageGenerated?.call(<String, dynamic>{
        'path': saved.path,
        'mime': saved.mime,
        'width': saved.width,
        'height': saved.height,
        'mode': usedEdits ? 'image_to_image' : 'text_to_image',
      });
      return result;
    } on ImageToolException catch (e) {
      if (reserved) budget.completeFailure();
      // Only a transport-shaped failure is a Stop; actionable codes
      // (image_source_*, image_api_disabled, …) must survive a racing Stop.
      if (e.code == 'image_generation_failed' &&
          _wasCancelled(client, activeClients)) {
        return _cancelled();
      }
      return _error(e.code, e.detail);
    } catch (e) {
      if (reserved) budget.completeFailure();
      if (_wasCancelled(client, activeClients)) {
        return _cancelled();
      }
      return _error('image_generation_failed', _clip(e.toString()));
    } finally {
      if (client != null) {
        activeClients?.remove(client);
        try {
          client.close();
        } catch (_) {}
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Argument / model resolution
  // ---------------------------------------------------------------------------

  /// Stop closes the client through `cancelActiveImageGenerations()`, which
  /// also removes it from [activeClients]. A client that is no longer tracked
  /// while this call is still running was aborted by the user, not by a
  /// provider failure.
  static bool _wasCancelled(
    http.Client? client,
    Set<http.Client>? activeClients,
  ) =>
      client != null &&
      activeClients != null &&
      !activeClients.contains(client);

  static _ParsedArgs _validateArgs(Map<String, dynamic> args) {
    for (final key in args.keys) {
      if (!_allowedArgs.contains(key)) {
        if (key == 'image') {
          return const _ParsedArgs(
            error:
                'Use "images" (an array of local paths), not "image". Omit '
                'the argument entirely for text-to-image.',
          );
        }
        return _ParsedArgs(error: 'Unknown argument "$key".');
      }
    }
    final rawPrompt = args['prompt'];
    if (rawPrompt is! String) {
      return const _ParsedArgs(error: '"prompt" must be a string.');
    }
    final prompt = rawPrompt.trim();
    if (prompt.isEmpty) {
      return const _ParsedArgs(error: '"prompt" must not be empty.');
    }
    if (prompt.length > 4000) {
      return const _ParsedArgs(
        error: '"prompt" must be 4000 characters or fewer.',
      );
    }
    final images = <String>[];
    final rawImages = args['images'];
    if (rawImages != null) {
      if (rawImages is! List) {
        return const _ParsedArgs(error: '"images" must be an array of paths.');
      }
      if (rawImages.length > maxReferenceImages) {
        return const _ParsedArgs(
          error:
              '"images" accepts at most $maxReferenceImages paths; the '
              'selected model may accept fewer.',
        );
      }
      for (final item in rawImages) {
        if (item is! String) {
          return const _ParsedArgs(
            error: '"images" must contain local path strings.',
          );
        }
        final value = item.trim();
        if (value.isEmpty) continue;
        if (!images.contains(value)) images.add(value);
      }
    }
    final rawRatio = args['aspect_ratio'];
    if (rawRatio != null) {
      if (rawRatio is! String || !aspectRatios.contains(rawRatio)) {
        return const _ParsedArgs(
          error:
              'Invalid "aspect_ratio". Use one of: '
              'auto, 1:1, 3:4, 4:3, 2:3, 3:2, 16:9, 9:16.',
        );
      }
    }
    String? resolution;
    final rawResolution = args['resolution'];
    if (rawResolution != null) {
      if (rawResolution is! String) {
        return const _ParsedArgs(error: '"resolution" must be a string.');
      }
      final value = rawResolution.trim().toUpperCase();
      if (!resolutions.contains(value)) {
        return const _ParsedArgs(
          error: 'Invalid "resolution". Use one of: 1K, 2K, 4K, 8K.',
        );
      }
      resolution = value;
    }
    String? background;
    final rawBackground = args['background'];
    if (rawBackground != null) {
      if (rawBackground is! String) {
        return const _ParsedArgs(error: '"background" must be a string.');
      }
      final value = rawBackground.trim().toLowerCase();
      if (!backgrounds.contains(value)) {
        return const _ParsedArgs(
          error: 'Invalid "background". Use auto, transparent or opaque.',
        );
      }
      background = value;
    }
    String? outputFormat;
    final rawFormat = args['output_format'];
    if (rawFormat != null) {
      if (rawFormat is! String) {
        return const _ParsedArgs(error: '"output_format" must be a string.');
      }
      final value = rawFormat.trim().toLowerCase();
      if (!outputFormats.contains(value)) {
        return const _ParsedArgs(
          error: 'Invalid "output_format". Use png or jpeg.',
        );
      }
      outputFormat = value;
    }
    return _ParsedArgs(
      prompt: prompt,
      images: images,
      resolution: resolution,
      background: background,
      outputFormat: outputFormat,
    );
  }

  static _ResolvedModel _resolveModel(
    SettingsProvider settings, {
    required bool edit,
  }) {
    final providerKey = settings.imageModelProvider;
    final modelId = settings.imageModelId;
    final filter = edit ? 'image_edit' : 'image_generation';
    if (providerKey == null || modelId == null) {
      return _ResolvedModel(
        error: _selectModelError(
          'image_model_not_configured',
          'No image generation model is selected. Ask the user to choose '
              'one; the app shows a Select model card.',
          filter: filter,
        ),
      );
    }
    final ProviderConfig config;
    try {
      config = settings.getProviderConfig(providerKey);
    } catch (_) {
      return _ResolvedModel(
        error: _selectModelError(
          'image_model_unavailable',
          'The selected image model is no longer available. Ask the user to '
              'choose one; the app shows a Select model card.',
          filter: filter,
        ),
      );
    }
    if (!ChatApiService.isToolImageModel(config, modelId)) {
      return _ResolvedModel(
        error: _selectModelError(
          'image_model_not_image_output',
          'The selected model cannot generate images. Ask the user to choose '
              'an image-output model; the app shows a Select model card.',
          filter: filter,
        ),
      );
    }
    // Gemini image families never use the OpenAI Images API; the legacy toggle
    // only gates OpenAI-compatible models.
    final isGemini = ChatApiService.isGeminiImageModel(config, modelId);
    if (!isGemini &&
        !ChatApiService.shouldUseOpenAIImagesApi(config, modelId)) {
      return _ResolvedModel(
        error: _selectModelError(
          'image_api_disabled',
          'The Images API is disabled for the selected image model. Ask the '
              'user to enable it or choose another model.',
          filter: filter,
        ),
      );
    }
    if (edit && !ChatApiService.isToolImageEditModel(config, modelId)) {
      return _ResolvedModel(
        error: _selectModelError(
          'image_to_image_not_supported',
          'The selected image model cannot use source images. Ask the user to '
              'choose a model that accepts image-to-image input; the app '
              'shows a Select model card.',
          filter: 'image_edit',
        ),
      );
    }
    return _ResolvedModel(config: config, modelId: modelId);
  }

  /// Actionable error JSON: the chat card reads `requires_user_action` and
  /// `action.filter` to offer the Select model CTA.
  static String _selectModelError(
    String code,
    String message, {
    String filter = 'image_generation',
  }) => jsonEncode(<String, dynamic>{
    'type': 'tool_error',
    'error': code,
    'message': message,
    'tool': name,
    'requires_user_action': 'select_image_model',
    'action': <String, dynamic>{'type': 'select_image_model', 'filter': filter},
  });

  static String _error(String code, String message) {
    return jsonEncode(<String, dynamic>{
      'type': 'tool_error',
      'error': code,
      'message': _clip(message.isEmpty ? code : message),
      'tool': name,
    });
  }

  static String _cancelled() =>
      _error('cancelled', 'Image generation was cancelled by the user.');

  static String _clip(String value) {
    final text = value.trim();
    return text.length <= 500 ? text : '${text.substring(0, 500)}…';
  }
}

class _ParsedArgs {
  const _ParsedArgs({
    this.prompt,
    this.images = const <String>[],
    this.resolution,
    this.background,
    this.outputFormat,
    this.error,
  });

  final String? prompt;
  final List<String> images;
  final String? resolution;
  final String? background;
  final String? outputFormat;
  final String? error;
}

class _ResolvedModel {
  const _ResolvedModel({this.config, this.modelId, this.error});

  final ProviderConfig? config;
  final String? modelId;
  final String? error;
}

/// Re-exported so callers can build the image budget without importing the
/// implementation detail file.
typedef GenerateImageBudget = ImageToolBudget;
