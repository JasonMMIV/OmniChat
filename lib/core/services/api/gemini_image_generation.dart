// Gemini image generation over `generateContent` (Nano Banana family).
//
// Two entry points share this service:
//   * the built-in `generate_image` tool (one image, exact-path ledger);
//   * the chat transport when the selected model outputs images.
//
// Imagen (`predict` / `generateImages`) and non-Google providers are out of
// scope. Capability tables are deliberately conservative: an option a family
// cannot prove support for is rejected with `option_not_supported` instead of
// being silently dropped.

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../providers/settings_provider.dart';
import '../../utils/provider_url.dart';
import '../file/generated_image_store.dart';
import '../web/ssrf_guard.dart';
import 'google_service_account_auth.dart';
import 'image_generation_result.dart';
import 'model_override_values.dart';

/// Gemini image families. [unknown] means "not a verified image model"; the
/// tool must not guess capabilities for it.
enum GeminiImageFamily {
  nanoBanana3,
  nanoBanana21,
  nanoBanana2,
  nanoBanana2Lite,
  nanoBananaPro,
  nanoBananaLegacy,
  unknown,
}

/// One local reference image for an edit request.
class GeminiImageSource {
  const GeminiImageSource({required this.bytes, required this.mime});

  final Uint8List bytes;
  final String mime;
}

/// Request options. Null means "use the family default / omit the field".
class GeminiImageRequest {
  const GeminiImageRequest({
    required this.prompt,
    this.images = const <GeminiImageSource>[],
    this.aspectRatio,
    this.imageSize,
    this.background,
    this.outputFormat,
    this.thinkingLevel,
    this.googleSearch = false,
    this.extraHeaders,
    this.extraBody,
    this.requestTimeout,
  });

  final String prompt;
  final List<GeminiImageSource> images;
  final String? aspectRatio;

  /// `1K` / `2K` / `4K` / `8K` (family-dependent).
  final String? imageSize;

  /// `auto` / `transparent` / `opaque`.
  final String? background;

  /// `png` / `jpeg`.
  final String? outputFormat;
  final String? thinkingLevel;
  final bool googleSearch;
  final Map<String, String>? extraHeaders;
  final Map<String, dynamic>? extraBody;

  /// Test seam; null uses the family default (5 min for NB3, 2 min otherwise).
  final Duration? requestTimeout;
}

class GeminiImageResult {
  const GeminiImageResult({
    required this.bytes,
    required this.mime,
    required this.modelName,
    this.providerModelId = '',
  });

  final Uint8List bytes;
  final String mime;
  final String modelName;
  final String providerModelId;
}

class GeminiImageCapabilities {
  const GeminiImageCapabilities({
    required this.family,
    required this.imageSizes,
    required this.maxReferenceImages,
    required this.supportsTransparentBackground,
    required this.defaultResponseModalities,
    required this.thinkingLevel,
    required this.googleSearch,
    required this.supportsEditing,
  });

  final GeminiImageFamily family;
  final Set<String> imageSizes;
  final int maxReferenceImages;
  final bool supportsTransparentBackground;
  final List<String> defaultResponseModalities;
  final bool thinkingLevel;
  final bool googleSearch;
  final bool supportsEditing;

  bool supportsImageSize(String value) => imageSizes.contains(value);
}

abstract final class GeminiImageGeneration {
  // Output caps live in `GeneratedImageStore` so the tool, chat save path and
  // response decoding cannot drift apart.

  static const Duration altFamilyTimeout = Duration(seconds: 120);
  static const Duration nanoBanana3Timeout = Duration(minutes: 5);
  static const int maxRedirects = 3;

  static const Set<String> transparentCapable = <String>{
    'transparent',
    'opaque',
    'auto',
  };

  static const Set<String> allowedAspectRatios = <String>{
    'auto',
    '1:1',
    '3:4',
    '4:3',
    '2:3',
    '3:2',
    '16:9',
    '9:16',
  };

  /// Family aliases after [normalizeModelId].
  static const Map<GeminiImageFamily, List<String>> _familyAliases =
      <GeminiImageFamily, List<String>>{
        GeminiImageFamily.nanoBanana3: <String>[
          'gemini-nano-banana-3',
          'nano-banana-3',
          'nano-banana-3.0',
        ],
        GeminiImageFamily.nanoBanana21: <String>[
          'gemini-nano-banana-2.1',
          'nano-banana-2.1',
        ],
        GeminiImageFamily.nanoBanana2: <String>[
          'gemini-3.1-flash-image',
          'nano-banana-2',
        ],
        GeminiImageFamily.nanoBanana2Lite: <String>[
          'gemini-3.1-flash-lite-image',
          'nano-banana-2-lite',
          'nano-banana-lite',
        ],
        GeminiImageFamily.nanoBananaPro: <String>[
          'gemini-3-pro-image',
          'nano-banana-pro',
        ],
        GeminiImageFamily.nanoBananaLegacy: <String>[
          'gemini-2.5-flash-image',
          'nano-banana',
        ],
      };

  /// Strips the provider prefix, `:variant`, `-preview` and trailing date
  /// suffixes so `gemini-3-pro-image-preview-11-2025` finds `gemini-3-pro-image`.
  static String normalizeModelId(String raw) {
    var id = raw.trim().toLowerCase();
    final slash = id.lastIndexOf('/');
    if (slash >= 0) id = id.substring(slash + 1);
    final colon = id.indexOf(':');
    if (colon >= 0) id = id.substring(0, colon);
    id = id.replaceAll(RegExp(r'-preview(?:-\d{2,4}){0,3}(?:-\d{4})?$'), '');
    id = id.replaceAll(
      RegExp(r'-(?:\d{4}-\d{2}-\d{2}|\d{8}|\d{2}-\d{2})$'),
      '',
    );
    return id;
  }

  static GeminiImageFamily familyOf(String? raw) {
    final id = normalizeModelId(raw ?? '');
    if (id.isEmpty) return GeminiImageFamily.unknown;
    for (final entry in _familyAliases.entries) {
      if (entry.value.contains(id)) return entry.key;
    }
    return GeminiImageFamily.unknown;
  }

  /// True for any verified Gemini image family.
  static bool isGeminiImageId(String? raw) =>
      familyOf(raw) != GeminiImageFamily.unknown;

  /// Canonical API model id for official Google / Vertex endpoints. A custom
  /// relay keeps whatever alias its owner defined.
  static String modelNameFor(ProviderConfig config, String apiModelId) {
    final id = apiModelId.trim();
    if (id.isEmpty) return id;
    final normalized = normalizeModelId(id);
    if (!normalized.startsWith('nano-banana')) return id;
    if (!_isOfficialGoogle(config)) return id;
    return switch (familyOf(id)) {
      GeminiImageFamily.nanoBanana3 => 'gemini-nano-banana-3',
      GeminiImageFamily.nanoBanana21 => 'gemini-nano-banana-2.1',
      GeminiImageFamily.nanoBanana2 => 'gemini-3.1-flash-image',
      GeminiImageFamily.nanoBanana2Lite => 'gemini-3.1-flash-lite-image',
      GeminiImageFamily.nanoBananaPro => 'gemini-3-pro-image',
      GeminiImageFamily.nanoBananaLegacy => 'gemini-2.5-flash-image',
      GeminiImageFamily.unknown => id,
    };
  }

  static bool _isOfficialGoogle(ProviderConfig config) {
    if (config.vertexAI == true) return true;
    final host = Uri.tryParse(config.baseUrl.trim())?.host.toLowerCase() ?? '';
    return host.isEmpty || host == 'generativelanguage.googleapis.com';
  }

  static GeminiImageCapabilities capabilitiesOf(GeminiImageFamily family) {
    switch (family) {
      case GeminiImageFamily.nanoBanana3:
        return const GeminiImageCapabilities(
          family: GeminiImageFamily.nanoBanana3,
          imageSizes: <String>{'1K', '2K', '4K', '8K'},
          maxReferenceImages: 14,
          supportsTransparentBackground: true,
          defaultResponseModalities: <String>['IMAGE'],
          thinkingLevel: true,
          googleSearch: true,
          supportsEditing: true,
        );
      case GeminiImageFamily.nanoBanana21:
        return const GeminiImageCapabilities(
          family: GeminiImageFamily.nanoBanana21,
          imageSizes: <String>{'1K', '2K', '4K'},
          maxReferenceImages: 14,
          supportsTransparentBackground: false,
          defaultResponseModalities: <String>['TEXT', 'IMAGE'],
          thinkingLevel: true,
          googleSearch: true,
          supportsEditing: true,
        );
      case GeminiImageFamily.nanoBanana2:
        return const GeminiImageCapabilities(
          family: GeminiImageFamily.nanoBanana2,
          imageSizes: <String>{'1K', '2K', '4K'},
          maxReferenceImages: 14,
          supportsTransparentBackground: false,
          defaultResponseModalities: <String>['TEXT', 'IMAGE'],
          thinkingLevel: true,
          googleSearch: true,
          supportsEditing: true,
        );
      case GeminiImageFamily.nanoBanana2Lite:
        return const GeminiImageCapabilities(
          family: GeminiImageFamily.nanoBanana2Lite,
          // The Lite model uses the provider default; no resolution selector.
          imageSizes: <String>{},
          maxReferenceImages: 4,
          supportsTransparentBackground: false,
          defaultResponseModalities: <String>['TEXT', 'IMAGE'],
          thinkingLevel: true,
          googleSearch: true,
          supportsEditing: true,
        );
      case GeminiImageFamily.nanoBananaPro:
        return const GeminiImageCapabilities(
          family: GeminiImageFamily.nanoBananaPro,
          imageSizes: <String>{'1K', '2K', '4K'},
          maxReferenceImages: 14,
          supportsTransparentBackground: false,
          defaultResponseModalities: <String>['TEXT', 'IMAGE'],
          thinkingLevel: true,
          googleSearch: true,
          supportsEditing: true,
        );
      case GeminiImageFamily.nanoBananaLegacy:
        return const GeminiImageCapabilities(
          family: GeminiImageFamily.nanoBananaLegacy,
          imageSizes: <String>{},
          maxReferenceImages: 3,
          supportsTransparentBackground: false,
          defaultResponseModalities: <String>['TEXT', 'IMAGE'],
          thinkingLevel: false,
          googleSearch: false,
          supportsEditing: true,
        );
      case GeminiImageFamily.unknown:
        return const GeminiImageCapabilities(
          family: GeminiImageFamily.unknown,
          imageSizes: <String>{},
          maxReferenceImages: 0,
          supportsTransparentBackground: false,
          defaultResponseModalities: <String>[],
          thinkingLevel: false,
          googleSearch: false,
          supportsEditing: false,
        );
    }
  }

  /// Validates tool/override options before any request. Throws
  /// `ImageToolException('option_not_supported')` when the family cannot honour
  /// the value, so the tool card can show a readable message.
  static void validateOptions(
    GeminiImageCapabilities caps, {
    String? aspectRatio,
    String? imageSize,
    String? background,
    String? outputFormat,
  }) {
    final ratio = (aspectRatio ?? '').trim();
    if (ratio.isNotEmpty && !allowedAspectRatios.contains(ratio)) {
      throw ImageToolException(
        'option_not_supported',
        'Aspect ratio "$ratio" is not supported by ${_familyLabel(caps.family)}.',
      );
    }
    final size = (imageSize ?? '').trim().toUpperCase();
    if (size.isNotEmpty) {
      if (caps.imageSizes.isEmpty) {
        throw ImageToolException(
          'option_not_supported',
          '${_familyLabel(caps.family)} uses the provider default image size; '
              'remove "8K" / "4K" / "resolution".',
        );
      }
      if (!caps.supportsImageSize(size)) {
        throw ImageToolException(
          'option_not_supported',
          'Image size "$size" is not supported by '
              '${_familyLabel(caps.family)} '
              '(allowed: ${caps.imageSizes.join(', ')}).',
        );
      }
    }
    final bg = (background ?? '').trim().toLowerCase();
    if (bg.isNotEmpty && !transparentCapable.contains(bg)) {
      throw ImageToolException(
        'option_not_supported',
        'Background "$bg" must be auto, transparent or opaque.',
      );
    }
    if (bg == 'transparent' && !caps.supportsTransparentBackground) {
      throw ImageToolException(
        'option_not_supported',
        'Transparent backgrounds are only supported by Nano Banana 3.',
      );
    }
    final format = (outputFormat ?? '').trim().toLowerCase();
    if (format.isNotEmpty && format != 'png' && format != 'jpeg') {
      throw ImageToolException(
        'option_not_supported',
        'Output format "$format" must be png or jpeg.',
      );
    }
    if (bg == 'transparent' && format == 'jpeg') {
      throw const ImageToolException(
        'option_not_supported',
        'Transparent output requires PNG.',
      );
    }
  }

  /// Builds and sends one `generateContent` image request.
  static Future<GeminiImageResult> generate(
    http.Client client,
    ProviderConfig config,
    String modelId,
    GeminiImageRequest request,
  ) async {
    final apiModelId = _apiModelId(config, modelId);
    final family = familyOf(apiModelId);
    if (family == GeminiImageFamily.unknown) {
      throw const ImageToolException('image_model_unavailable');
    }
    final caps = capabilitiesOf(family);
    final override = config.modelOverrides[modelId];
    String? overrideText(String key) {
      if (override is! Map) return null;
      final value = override[key];
      if (value == null) return null;
      final text = value.toString().trim();
      return text.isEmpty ? null : text;
    }

    final thinkingLevel = (request.thinkingLevel ?? '').trim().isNotEmpty
        ? request.thinkingLevel!.trim()
        : overrideText('thinkingLevel');
    final googleSearch =
        request.googleSearch ||
        (override is Map && override['googleSearch'] == true);
    validateOptions(
      caps,
      aspectRatio: request.aspectRatio,
      imageSize: request.imageSize,
      background: request.background,
      outputFormat: request.outputFormat,
    );
    if (request.images.length > caps.maxReferenceImages) {
      throw ImageToolException(
        'invalid_arguments',
        '${_familyLabel(family)} accepts at most '
            '${caps.maxReferenceImages} reference images.',
      );
    }
    final vertex = config.vertexAI == true;
    if (family == GeminiImageFamily.nanoBanana3 && vertex) {
      final location = (config.location ?? '').trim().toLowerCase();
      if (location.isNotEmpty && location != 'global') {
        throw const ImageToolException(
          'vertex_region_not_supported',
          'Nano Banana 3 is only available on the Vertex "global" location.',
        );
      }
    }
    final modelName = modelNameFor(config, apiModelId);
    final url = resolveProviderRequestUrl(
      baseUrl: config.baseUrl,
      providerType: 'google',
      modelId: modelName,
      vertexAI: vertex,
      location: config.location,
      projectId: config.projectId,
    ).url;

    final parts = <Map<String, dynamic>>[
      <String, dynamic>{'text': request.prompt},
      for (final image in request.images)
        <String, dynamic>{
          'inline_data': <String, dynamic>{
            'mime_type': image.mime,
            'data': base64Encode(image.bytes),
          },
        },
    ];

    final size = (request.imageSize ?? '').trim().toUpperCase();
    final background = (request.background ?? '').trim().toLowerCase();
    final format = (request.outputFormat ?? '').trim().toLowerCase();
    final effectiveFormat = background == 'transparent' ? 'png' : format;
    final imageConfig = <String, dynamic>{
      if ((request.aspectRatio ?? '').trim().isNotEmpty &&
          request.aspectRatio != 'auto')
        'aspectRatio': request.aspectRatio!.trim(),
      if (size.isNotEmpty) 'imageSize': size,
      if (background.isNotEmpty && background != 'auto')
        'background': background.toUpperCase(),
      if (vertex && effectiveFormat.isNotEmpty)
        'imageOutputOptions': <String, dynamic>{
          'mimeType': effectiveFormat == 'jpeg' ? 'image/jpeg' : 'image/png',
        },
    };
    final generationConfig = <String, dynamic>{
      'responseModalities': caps.defaultResponseModalities,
      if (imageConfig.isNotEmpty) 'imageConfig': imageConfig,
      if (!vertex && effectiveFormat.isNotEmpty)
        'responseFormat': <String, dynamic>{
          'image': <String, dynamic>{
            'mimeType': effectiveFormat == 'jpeg' ? 'IMAGE_JPEG' : 'IMAGE_PNG',
          },
        },
      if (caps.thinkingLevel && thinkingLevel != null)
        'thinkingConfig': <String, dynamic>{'thinkingLevel': thinkingLevel},
    };
    final body = <String, dynamic>{
      'contents': <Map<String, dynamic>>[
        <String, dynamic>{'role': 'user', 'parts': parts},
      ],
      'generationConfig': generationConfig,
      if (googleSearch && caps.googleSearch)
        'tools': <Map<String, dynamic>>[
          <String, dynamic>{'google_search': <String, dynamic>{}},
        ],
    };
    final custom = _customBody(config, modelId);
    if (custom.isNotEmpty) body.addAll(custom);
    if (request.extraBody != null && request.extraBody!.isNotEmpty) {
      body.addAll(request.extraBody!);
    }

    final headers = <String, String>{'Content-Type': 'application/json'};
    if (vertex) {
      final token = await _vertexAccessToken(config);
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
      final project = (config.projectId ?? '').trim();
      if (project.isNotEmpty) headers['X-Goog-User-Project'] = project;
    } else {
      final apiKey = config.apiKey.trim();
      if (apiKey.isNotEmpty) headers['x-goog-api-key'] = apiKey;
    }
    headers.addAll(_customHeaders(config, modelId));
    if (request.extraHeaders != null) {
      headers.addAll(request.extraHeaders!);
    }

    final timeout =
        request.requestTimeout ??
        (family == GeminiImageFamily.nanoBanana3
            ? nanoBanana3Timeout
            : altFamilyTimeout);
    final httpResponse = await client
        .send(
          http.Request('POST', Uri.parse(url))
            ..headers.addAll(headers)
            ..body = jsonEncode(body),
        )
        .timeout(timeout);
    final responseBytes = await httpResponse.stream.toBytes().timeout(timeout);
    if (httpResponse.statusCode < 200 || httpResponse.statusCode >= 300) {
      throw ImageToolException(
        'image_generation_failed',
        _clip(
          'Gemini image request failed (HTTP '
          '${httpResponse.statusCode}): '
          '${utf8.decode(responseBytes, allowMalformed: true)}',
        ),
      );
    }
    final decoded = jsonDecode(
      utf8.decode(responseBytes, allowMalformed: true),
    );
    if (decoded is! Map<String, dynamic>) {
      throw const ImageToolException('image_decode_failed');
    }
    return _parseResponse(
      client,
      decoded,
      modelName,
      // Only a Vertex response may point at a protected file URI; never
      // forward the API key to an arbitrary download host.
      bearerToken: vertex ? headers['Authorization'] : null,
    );
  }

  static Future<GeminiImageResult> _parseResponse(
    http.Client client,
    Map<String, dynamic> json,
    String modelName, {
    String? bearerToken,
  }) async {
    final blockReason = (json['promptFeedback'] as Map?)?['blockReason'];
    final candidates = json['candidates'];
    if (candidates is! List || candidates.isEmpty) {
      throw ImageToolException(
        'image_blocked',
        blockReason == null ? 'Gemini returned no candidates.' : '$blockReason',
      );
    }
    final candidate = candidates.first;
    if (candidate is! Map) {
      throw const ImageToolException('image_generation_failed');
    }
    final finishReason = (candidate['finishReason'] ?? '').toString();
    final content = candidate['content'];
    final parts = content is Map ? content['parts'] : null;
    if (parts is List) {
      for (final raw in parts) {
        if (raw is! Map) continue;
        if (raw['thought'] == true) continue;
        final inline = raw['inlineData'] ?? raw['inline_data'];
        if (inline is Map) {
          final payload = _decodeInline(inline);
          if (payload != null) {
            return GeminiImageResult(
              bytes: payload.bytes,
              mime: payload.mime,
              modelName: modelName,
            );
          }
        }
        final fileData = raw['fileData'] ?? raw['file_data'];
        if (fileData is Map) {
          final uri = (fileData['fileUri'] ?? fileData['file_uri'] ?? '')
              .toString()
              .trim();
          if (uri.isEmpty) continue;
          final downloaded = await _download(
            client,
            uri,
            bearerToken: bearerToken,
          );
          return GeminiImageResult(
            bytes: downloaded.bytes,
            mime: downloaded.mime,
            modelName: modelName,
          );
        }
      }
    }
    final blocked = <String>{
      'SAFETY',
      'IMAGE_SAFETY',
      'IMAGE_PROHIBITED_CONTENT',
      'PROHIBITED_CONTENT',
      'BLOCKLIST',
      'SPII',
      'RECITATION',
    };
    final reason = blockReason?.toString() ?? finishReason;
    if (blocked.contains(reason)) {
      throw ImageToolException('image_blocked', reason);
    }
    throw const ImageToolException('image_generation_failed');
  }

  static ({Uint8List bytes, String mime})? _decodeInline(Map inline) {
    final data = (inline['data'] ?? '').toString().trim();
    if (data.isEmpty) return null;
    final cleaned = data.replaceAll(RegExp(r'\s'), '');
    // Bound the decoded size before allocating.
    if ((cleaned.length * 3) ~/ 4 > GeneratedImageStore.maxOutputBytes) {
      throw const ImageToolException('image_too_large');
    }
    late Uint8List bytes;
    try {
      bytes = base64Decode(cleaned);
    } catch (_) {
      throw const ImageToolException('image_decode_failed');
    }
    final declared = normalizeImageMime(
      (inline['mimeType'] ?? inline['mime_type'])?.toString(),
    );
    final mime = detectImageMime(bytes) ?? declared;
    if (mime == null) {
      throw const ImageToolException('image_decode_failed');
    }
    return (bytes: bytes, mime: mime);
  }

  static Future<({Uint8List bytes, String mime})> _download(
    http.Client client,
    String rawUrl, {
    String? bearerToken,
  }) async {
    var current = Uri.tryParse(rawUrl.trim());
    if (current == null ||
        (current.scheme != 'http' && current.scheme != 'https')) {
      throw const ImageToolException('image_download_blocked');
    }
    final guard = SsrfGuard();
    for (var hop = 0; hop <= maxRedirects; hop++) {
      final block = await guard.check(current!);
      if (block != null) {
        throw ImageToolException('image_download_blocked', block.reason);
      }
      final request = http.Request('GET', current)
        ..followRedirects = false
        ..headers['User-Agent'] = 'OmniChat image tool';
      // Vertex file references live on Google Cloud Storage; only send the
      // bearer there so a crafted fileData cannot exfiltrate the token.
      final host = current.host.toLowerCase();
      if (bearerToken != null &&
          (host == 'googleapis.com' || host.endsWith('.googleapis.com'))) {
        request.headers['Authorization'] = bearerToken;
      }
      final streamed = await client.send(request).timeout(altFamilyTimeout);
      if (streamed.statusCode >= 300 && streamed.statusCode < 400) {
        final location = (streamed.headers['location'] ?? '').trim();
        await streamed.stream.drain<void>();
        if (location.isEmpty) {
          throw const ImageToolException('image_download_blocked');
        }
        current = current.resolve(location);
        continue;
      }
      if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
        await streamed.stream.drain<void>();
        throw const ImageToolException('image_generation_failed');
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in streamed.stream.timeout(altFamilyTimeout)) {
        if (builder.length + chunk.length >
            GeneratedImageStore.maxOutputBytes) {
          throw const ImageToolException('image_too_large');
        }
        builder.add(chunk);
      }
      final bytes = builder.takeBytes();
      final mime = detectImageMime(bytes);
      if (mime == null) {
        throw const ImageToolException('image_decode_failed');
      }
      return (bytes: bytes, mime: mime);
    }
    throw const ImageToolException('image_download_blocked');
  }

  static Future<String?> _vertexAccessToken(ProviderConfig config) async {
    final json = (config.serviceAccountJson ?? '').trim();
    if (json.isNotEmpty) {
      try {
        return await GoogleServiceAccountAuth.getAccessTokenFromJson(json);
      } catch (_) {
        return null;
      }
    }
    final apiKey = config.apiKey.trim();
    return apiKey.isEmpty ? null : apiKey;
  }

  static String _apiModelId(ProviderConfig config, String modelId) =>
      resolveApiModelId(config, modelId);

  static Map<String, String> _customHeaders(
    ProviderConfig config,
    String modelId,
  ) => resolveCustomHeaders(config, modelId);

  static Map<String, dynamic> _customBody(
    ProviderConfig config,
    String modelId,
  ) => resolveCustomBody(config, modelId);

  static String _familyLabel(GeminiImageFamily family) => switch (family) {
    GeminiImageFamily.nanoBanana3 => 'Nano Banana 3',
    GeminiImageFamily.nanoBanana21 => 'Nano Banana 2.1',
    GeminiImageFamily.nanoBanana2 => 'Nano Banana 2',
    GeminiImageFamily.nanoBanana2Lite => 'Nano Banana 2 Lite',
    GeminiImageFamily.nanoBananaPro => 'Nano Banana Pro',
    GeminiImageFamily.nanoBananaLegacy => 'Nano Banana (legacy)',
    GeminiImageFamily.unknown => 'this model',
  };

  static String _clip(String value) {
    final text = value.trim();
    return text.length <= 500 ? text : '${text.substring(0, 500)}…';
  }
}
