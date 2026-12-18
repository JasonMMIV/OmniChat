// Synchronous image-generation "wire dialects".
//
// Image-output models on OpenAI-compatible providers go through one of five
// synchronous HTTP shapes. The protocol is picked from the provider **host**
// (plus `oauthProvider`), never from the model id: a relay or private gateway
// on an unknown host always stays on the standard OpenAI
// `/images/generations` + multipart `/images/edits` contract, so it can never
// be mis-switched into a native dialect.
//
// The model id is only used for two soft decisions:
//   * xAI rejects `size` — the OpenAI wire omits it for `grok*` models;
//   * DashScope's `wan*` families are asynchronous and are rejected with a
//     readable error instead of an opaque provider 400.
//
// Deliberately function-level and `Future`-only: no adapter interface, no
// capability matrix, no polling state machine. Gemini (Nano Banana) keeps its
// own `gemini_image_generation.dart` transport.

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

import '../../models/message_usage.dart';
import '../../models/token_usage.dart';
import '../pricing/pricing_types.dart';
import '../../providers/settings_provider.dart';
import 'api_request_encoding.dart';
import 'image_generation_result.dart';
import 'model_override_values.dart';
import 'stream_retry_policy.dart';

/// One synchronous image API dialect.
enum ImageWire { openai, xai, ark, dashscopeQwen, openRouter }

/// One reference image for an edit request. [src] is an http(s) URL or a
/// base64 `data:` URI (the only shapes every native wire accepts).
class ImageWireSource {
  const ImageWireSource(this.src);

  final String src;
}

/// One image entry of a provider response, still unresolved: either inline
/// base64 or a URL that the caller must download (with `ImageResultFetcher`).
class ImageWireItem {
  const ImageWireItem({
    this.base64Data,
    this.url,
    this.mime,
    this.model = '',
    this.error = '',
  });

  final String? base64Data;
  final String? url;
  final String? mime;
  final String model;

  /// Per-item provider error (Ark returns `{error: …}` instead of an image).
  final String error;

  bool get hasImage =>
      (base64Data != null && base64Data!.isNotEmpty) ||
      (url != null && url!.isNotEmpty);
}

class ImageWireResponse {
  const ImageWireResponse({required this.items, this.usage});

  final List<ImageWireItem> items;
  final TokenUsage? usage;
}

abstract final class ImageGenerationWire {
  ImageGenerationWire._();

  /// Per-request hard ceiling. Long generations hang without one; the value is
  /// generous enough for 4K output and short enough to fail visibly.
  static const Duration requestTimeout = Duration(seconds: 180);
  static const Duration openRouterTimeout = Duration(seconds: 240);

  /// JSON `data:` sources travel inside the request body, so the combined
  /// payload is bounded separately from the 20 MB per-file source cap (same
  /// numbers as the Agnes `extra_body.image` budget).
  static const int jsonSourceMaxSingleBytes = 10 * 1024 * 1024;
  static const int jsonSourceMaxTotalBytes = 20 * 1024 * 1024;

  /// Resolves the dialect from the provider host only.
  static ImageWire resolve(ProviderConfig cfg, String modelId) {
    final uri = Uri.tryParse(cfg.baseUrl.trim());
    if (uri == null) return ImageWire.openai;
    // A URL carrying credentials is never an official endpoint.
    if (uri.userInfo.isNotEmpty) return ImageWire.openai;
    // Official native endpoints are HTTPS-only; never route an http:// base
    // URL here (API keys and inline reference images would travel in clear).
    if (uri.scheme.toLowerCase() != 'https') return ImageWire.openai;
    final host = uri.host.toLowerCase();
    if (host.isEmpty) return ImageWire.openai;
    final path = uri.path.toLowerCase();
    final model = resolveApiModelId(cfg, modelId).toLowerCase();

    if (host == 'openrouter.ai') return ImageWire.openRouter;
    if (host == 'x.ai' || host.endsWith('.x.ai')) return ImageWire.xai;
    if (host.startsWith('ark.') &&
        (host.endsWith('.volces.com') || host.endsWith('.bytepluses.com'))) {
      return ImageWire.ark;
    }
    if ((host == 'dashscope.aliyuncs.com' ||
            host == 'dashscope-intl.aliyuncs.com') &&
        !(uri.hasPort && uri.port != 443) &&
        (path.startsWith('/compatible-mode/') ||
            path == '/compatible-mode' ||
            path.startsWith('/api/v1') ||
            path.isEmpty) &&
        (model.startsWith('qwen-image') || model.startsWith('wan'))) {
      return ImageWire.dashscopeQwen;
    }
    return ImageWire.openai;
  }

  /// True when the provider needs a non-OpenAI wire. The OpenAI path keeps its
  /// existing multipart/Agnes implementation in `ChatApiService`.
  static bool usesNativeWire(ProviderConfig cfg, String modelId) =>
      resolve(cfg, modelId) != ImageWire.openai;

  /// Endpoint URL for a native wire, or null when the base URL cannot be
  /// derived (the caller then keeps the OpenAI path).
  /// [edit] selects the image-to-image endpoint for wires that have a
  /// separate one (xAI); Ark/DashScope/OpenRouter reuse the generation
  /// endpoint with reference images in the body.
  static Uri? endpoint(
    ProviderConfig cfg,
    ImageWire wire, {
    bool edit = false,
  }) {
    final base = _stripTrailingSlash(cfg.baseUrl.trim());
    switch (wire) {
      case ImageWire.xai:
        return base.isEmpty
            ? null
            : Uri.tryParse('$base/images/${edit ? 'edits' : 'generations'}');
      case ImageWire.ark:
        if (base.isEmpty) return null;
        final normalized = base.toLowerCase().endsWith('/api/v3')
            ? base
            : '$base/api/v3';
        return Uri.tryParse('$normalized/images/generations');
      case ImageWire.openRouter:
        return base.isEmpty ? null : Uri.tryParse('$base/images');
      case ImageWire.dashscopeQwen:
        return _dashscopeEndpoint(cfg.baseUrl);
      case ImageWire.openai:
        return null;
    }
  }

  /// Sends one generation or edit request on a native wire.
  ///
  /// [headers] come from the caller (Authorization + custom headers); the body
  /// is built here and the caller's custom body / per-call overrides are merged
  /// last so they always win.
  static Future<Map<String, dynamic>> send(
    http.Client client,
    ProviderConfig cfg,
    String modelId,
    String prompt, {
    required Map<String, String> headers,
    List<ImageWireSource> sources = const <ImageWireSource>[],
    Map<String, dynamic>? extraBody,
    String? aspectRatio,
    String? imageSize,
  }) async {
    final wire = resolve(cfg, modelId);
    if (wire == ImageWire.openai) {
      throw StateError('ImageGenerationWire.send: OpenAI wire is not native');
    }
    final apiModelId = resolveApiModelId(cfg, modelId);
    if (wire == ImageWire.dashscopeQwen &&
        apiModelId.toLowerCase().startsWith('wan')) {
      throw const ImageToolException(
        'image_wire_unsupported',
        'DashScope Wan image models run asynchronously (submit + poll) and '
            'are not supported. Choose a qwen-image model or another provider.',
      );
    }
    final uri = endpoint(cfg, wire, edit: sources.isNotEmpty);
    if (uri == null) {
      throw const ImageToolException(
        'image_wire_unsupported',
        'The provider base URL cannot be used for image generation.',
      );
    }
    final body = buildBody(
      cfg,
      modelId,
      prompt,
      wire: wire,
      sources: sources,
      aspectRatio: aspectRatio,
      imageSize: imageSize,
    );
    _mergeOverrides(body, cfg, modelId, extraBody);
    if (wire == ImageWire.dashscopeQwen &&
        !_isModernQwen(apiModelId) &&
        _isExplicitRatio(aspectRatio) &&
        _qwenSize(apiModelId, aspectRatio!.trim()) == null) {
      final params = body['parameters'];
      if (params is! Map || params['size'] == null) {
        throw const ImageToolException(
          'option_not_supported',
          'The legacy qwen-image model supports only 1:1, 3:4, 4:3, 16:9 '
              'and 9:16 aspect ratios. Choose one of those or select '
              'qwen-image-2.x/3.x.',
        );
      }
    }
    final encoded = ApiRequestEncoding.encodeJsonBody(body);
    final timeout = wire == ImageWire.openRouter
        ? openRouterTimeout
        : requestTimeout;
    final http.Response response;
    try {
      response = await client
          .post(uri, headers: headers, body: encoded)
          .timeout(timeout);
    } on TimeoutException {
      throw const ImageToolException(
        'image_task_timeout',
        'The provider did not return the image before the request timed out.',
      );
    }
    return decodeResponse(response);
  }

  /// Builds the JSON body for [wire] (before custom overrides are merged).
  static Map<String, dynamic> buildBody(
    ProviderConfig cfg,
    String modelId,
    String prompt, {
    required ImageWire wire,
    List<ImageWireSource> sources = const <ImageWireSource>[],
    String? aspectRatio,
    String? imageSize,
  }) {
    final model = resolveApiModelId(cfg, modelId);
    final ratio = (aspectRatio ?? '').trim();
    final hasRatio = ratio.isNotEmpty && ratio.toLowerCase() != 'auto';
    switch (wire) {
      case ImageWire.xai:
        // xAI rejects `size`; the aspect ratio is the only geometry control.
        return <String, dynamic>{
          'model': model,
          'prompt': prompt,
          'n': 1,
          if (hasRatio) 'aspect_ratio': ratio,
          if (sources.length == 1)
            'image': <String, dynamic>{
              'type': 'image_url',
              'url': sources.first.src,
            }
          else if (sources.length > 1)
            'images': <Map<String, dynamic>>[
              for (final source in sources)
                <String, dynamic>{'type': 'image_url', 'url': source.src},
            ],
        };
      case ImageWire.ark:
        return <String, dynamic>{
          'model': model,
          'prompt': prompt,
          'response_format': 'url',
          if (sources.length == 1) 'image': sources.first.src,
          if (sources.length > 1)
            'image': <String>[for (final source in sources) source.src],
          if (_arkSize(ratio) != null) 'size': _arkSize(ratio),
        };
      case ImageWire.dashscopeQwen:
        return <String, dynamic>{
          'model': model,
          'input': <String, dynamic>{
            'messages': <Map<String, dynamic>>[
              <String, dynamic>{
                'role': 'user',
                'content': <Map<String, dynamic>>[
                  for (final source in sources)
                    <String, dynamic>{'image': source.src},
                  <String, dynamic>{'text': prompt},
                ],
              },
            ],
          },
          'parameters': <String, dynamic>{
            'n': 1,
            if (_qwenSize(model, ratio) != null)
              'size': _qwenSize(model, ratio),
          },
        };
      case ImageWire.openRouter:
        return <String, dynamic>{
          'model': model,
          'prompt': prompt,
          'response_format': 'url',
          'n': 1,
          if (hasRatio) 'aspect_ratio': ratio,
          if (sources.isNotEmpty)
            'input_references': <Map<String, dynamic>>[
              for (final source in sources)
                <String, dynamic>{
                  'type': 'image_url',
                  'image_url': <String, dynamic>{'url': source.src},
                },
            ],
        };
      case ImageWire.openai:
        throw StateError('ImageGenerationWire.buildBody: not an OpenAI body');
    }
  }

  /// Decodes an HTTP response, throwing [ApiHttpException] for non-2xx so the
  /// existing L1 policy keeps deciding what is retryable.
  static Map<String, dynamic> decodeResponse(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiHttpException(
        response.statusCode,
        response.body,
        headers: response.headers,
      );
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw const ImageToolException(
        'image_decode_failed',
        'The provider returned a non-JSON response.',
      );
    }
    if (decoded is! Map) {
      throw const ImageToolException(
        'image_decode_failed',
        'The provider returned a non-object body.',
      );
    }
    return decoded.cast<String, dynamic>();
  }

  /// Normalizes every supported response shape into unresolved items plus
  /// optional usage. Unknown shapes yield an empty list; the caller reports
  /// `image_generation_failed`.
  static ImageWireResponse parse(Map<String, dynamic> body) {
    final providerError = _providerError(body);
    if (providerError != null) {
      throw ImageToolException('image_task_failed', _clip(providerError));
    }
    final items = <ImageWireItem>[];

    void addItem(Map<dynamic, dynamic> raw) {
      final b64 = (raw['b64_json'] ?? raw['base64'] ?? '').toString().trim();
      final url = (raw['url'] ?? raw['image_url'] ?? '').toString().trim();
      final mime = normalizeImageMime(
        (raw['media_type'] ?? raw['mime_type'] ?? raw['output_format'])
            ?.toString(),
      );
      final model = (raw['model'] ?? '').toString();
      if (b64.isNotEmpty) {
        items.add(ImageWireItem(base64Data: b64, mime: mime, model: model));
        return;
      }
      if (url.isNotEmpty) {
        items.add(ImageWireItem(url: url, mime: mime, model: model));
        return;
      }
      // Ark reports per-item failures as `{error: {message: …}}` next to
      // successful items; surface the message instead of a generic failure.
      final error = raw['error'];
      String text = '';
      if (error is Map) {
        final message = (error['message'] ?? '').toString().trim();
        final code = (error['code'] ?? '').toString().trim();
        text = message.isNotEmpty
            ? message
            : (code.isNotEmpty && code != '0' ? code : '');
      } else {
        text = (error ?? '').toString().trim();
      }
      if (text.isNotEmpty) {
        items.add(ImageWireItem(error: _clip(text)));
      }
    }

    final data = body['data'];
    if (data is List) {
      for (final item in data) {
        if (item is Map) addItem(item);
      }
    }

    // SiliconFlow and other OpenAI-adjacent gateways return `images[]`.
    final images = body['images'];
    if (images is List) {
      for (final item in images) {
        if (item is String) {
          final url = item.trim();
          if (url.isNotEmpty) items.add(ImageWireItem(url: url));
        } else if (item is Map) {
          addItem(item);
        }
      }
    }

    // DashScope multimodal-generation shape.
    final output = body['output'];
    if (output is Map) {
      final choices = output['choices'];
      if (choices is List) {
        for (final choice in choices) {
          if (choice is! Map) continue;
          final message = choice['message'];
          final content = message is Map ? message['content'] : null;
          if (content is List) {
            for (final part in content) {
              if (part is! Map) continue;
              final raw = part['image'] ?? part['image_url'];
              final value = raw is Map ? raw['url'] : raw;
              final url = (value ?? '').toString().trim();
              if (url.isNotEmpty) items.add(ImageWireItem(url: url));
            }
          }
        }
      }
      final results = output['results'];
      if (results is List) {
        for (final result in results) {
          if (result is Map) addItem(result);
        }
      }
    }

    return ImageWireResponse(items: items, usage: parseUsage(body['usage']));
  }

  /// Parallel to `_openAIImagesUsage`: input/output pairs under both naming
  /// schemes, plus the OpenCode cost envelope when the provider sends one.
  static TokenUsage? parseUsage(dynamic raw) {
    if (raw is! Map) return null;
    final input =
        (raw['input_tokens'] ?? raw['prompt_tokens'] ?? 0) as int? ?? 0;
    final output =
        (raw['output_tokens'] ?? raw['completion_tokens'] ?? 0) as int? ?? 0;
    final total = (raw['total_tokens'] as int?) ?? (input + output);
    final details =
        (raw['input_tokens_details'] ?? raw['prompt_tokens_details']);
    final cached = details is Map ? (details['cached_tokens'] as int? ?? 0) : 0;
    final cacheWrite = details is Map
        ? (details['cache_write_tokens'] as int? ?? 0)
        : 0;
    final openCode = MessageUsage.tryParseOpenCode(raw);
    MessageUsage? messageUsage = openCode;
    if (messageUsage == null &&
        (input > 0 || output > 0 || cached > 0 || cacheWrite > 0)) {
      final uncached = input - cached - cacheWrite;
      messageUsage = MessageUsage.unknown(
        reason: CostUnavailableReason.unsupportedPricing,
        inputTokens: uncached > 0 ? uncached : 0,
        outputTokens: output,
        cacheReadTokens: cached,
        cacheWriteTokens: cacheWrite,
      );
    }
    return TokenUsage(
      promptTokens: input,
      completionTokens: output,
      cachedTokens: cached,
      totalTokens: total,
      messageUsage: messageUsage,
    );
  }

  /// Maps provider failures into the tool's readable codes. Returns null when
  /// the caller should keep its existing behavior (5xx/429 stay
  /// [ApiHttpException] and are handled by the transport policy).
  static ImageToolException? toolErrorFor(Object error) {
    if (error is ApiHttpException) {
      if (error.statusCode == 401 || error.statusCode == 403) {
        return ImageToolException('image_auth_expired', _clip(error.body));
      }
      if (error.statusCode == 402) {
        return const ImageToolException(
          'image_quota_exhausted',
          'The provider reports insufficient balance for image generation.',
        );
      }
      // 429 / 5xx stay ApiHttpException: they are transport-shaped and the
      // existing retry policy keeps deciding what happens next.
      if (error.statusCode == 429 || error.statusCode >= 500) return null;
      return ImageToolException('image_task_failed', _clip(error.body));
    }
    if (error is TimeoutException) {
      return const ImageToolException(
        'image_task_timeout',
        'The provider did not return the image before the request timed out.',
      );
    }
    return null;
  }

  /// Throws `image_source_too_large` when an inline JSON edit would exceed the
  /// data-URI budget. [byteSizes] are the raw source file sizes.
  static void ensureJsonSourceLimits(List<int> byteSizes) {
    var total = 0;
    for (final size in byteSizes) {
      if (size > jsonSourceMaxSingleBytes) {
        throw const ImageToolException(
          'image_source_too_large',
          'A source image exceeds the 10 MB limit for this provider.',
        );
      }
      total += size;
    }
    if (total > jsonSourceMaxTotalBytes) {
      throw const ImageToolException(
        'image_source_too_large',
        'The combined source images exceed the 20 MB limit for this provider.',
      );
    }
  }

  /// Derives the DashScope native endpoint from the chat-completions base URL.
  ///
  /// Only the two official hosts and the `/compatible-mode` (or native
  /// `/api/v1`) base shape qualify; custom relays keep the OpenAI wire. The
  /// international host is preserved instead of being rewritten to the
  /// China endpoint.
  static Uri? _dashscopeEndpoint(String baseUrl) {
    final uri = Uri.tryParse(baseUrl.trim());
    if (uri == null) return null;
    if (uri.userInfo.isNotEmpty) return null;
    final host = uri.host.toLowerCase();
    if (host != 'dashscope.aliyuncs.com' &&
        host != 'dashscope-intl.aliyuncs.com') {
      return null;
    }
    if (uri.hasPort && uri.port != 443) return null;
    if (uri.scheme.toLowerCase() != 'https') return null;
    final path = uri.path.toLowerCase();
    if (!(path.startsWith('/compatible-mode/') ||
        path == '/compatible-mode' ||
        path.startsWith('/api/v1') ||
        path.isEmpty)) {
      return null;
    }
    return Uri(
      scheme: uri.scheme,
      host: uri.host,
      path: '/api/v1/services/aigc/multimodal-generation/generation',
    );
  }

  /// Ark accepts `WxH` pixels; no per-version whitelist is maintained (a
  /// custom body `size` always wins because overrides merge last).
  static String? _arkSize(String ratio) {
    final dims = _ratioDimensions(ratio, base: 2048);
    return dims == null ? null : '${dims.$1}x${dims.$2}';
  }

  /// `qwen-image` (legacy) uses a fixed size table; 2.x/3.x accept computed
  /// dimensions around 1344 px using the same area-preserving formula as the
  /// upstream adapter (`imageDimensions(aspect, 1344, multiple: 16)`).
  /// DashScope spells sizes as `W*H`.
  static String? _qwenSize(String model, String ratio) {
    final id = model.toLowerCase();
    if (_isModernQwen(id)) {
      final dims = _squareDimensions(ratio, base: 1344);
      return dims == null ? null : '${dims.$1}*${dims.$2}';
    }
    switch (ratio) {
      case '1:1':
        return '1328*1328';
      case '3:4':
        return '1104*1472';
      case '4:3':
        return '1472*1104';
      case '16:9':
        return '1664*928';
      case '9:16':
        return '928*1664';
      default:
        return null;
    }
  }

  static bool _isModernQwen(String modelId) {
    final id = modelId.toLowerCase();
    return id.startsWith('qwen-image-2') || id.startsWith('qwen-image-3');
  }

  static bool _isExplicitRatio(String? aspectRatio) {
    final ratio = (aspectRatio ?? '').trim().toLowerCase();
    return ratio.isNotEmpty && ratio != 'auto';
  }

  /// Area-preserving ratio sizing: `scale = sqrt(w/h)`, both edges rounded to
  /// a multiple of 16. Matches the upstream `imageDimensions` helper.
  static (int, int)? _squareDimensions(String ratio, {required int base}) {
    final parts = ratio.split(':');
    if (parts.length != 2) return null;
    final w = num.tryParse(parts[0].trim());
    final h = num.tryParse(parts[1].trim());
    if (w == null || h == null || w <= 0 || h <= 0) return null;
    const multiple = 16;
    final scale = math.sqrt(w / h);
    int round(num value) =>
        (((value / multiple).round() * multiple).clamp(multiple, 4096)).toInt();
    return (round(base * scale), round(base / scale));
  }

  /// Long edge = [base], both edges rounded to a multiple of 16.
  static (int, int)? _ratioDimensions(String ratio, {required int base}) {
    final parts = ratio.split(':');
    if (parts.length != 2) return null;
    final w = int.tryParse(parts[0].trim());
    final h = int.tryParse(parts[1].trim());
    if (w == null || h == null || w <= 0 || h <= 0) return null;
    const multiple = 16;
    int round(num value) =>
        (((value / multiple).round() * multiple).clamp(multiple, 4096)).toInt();
    final int width;
    final int height;
    if (w >= h) {
      width = base;
      height = round(base * h / w);
    } else {
      height = base;
      width = round(base * w / h);
    }
    return (round(width), round(height));
  }

  /// Custom body then per-call overrides — always last, always winning.
  static void _mergeOverrides(
    Map<String, dynamic> body,
    ProviderConfig cfg,
    String modelId,
    Map<String, dynamic>? extraBody,
  ) {
    final custom = resolveCustomBody(cfg, modelId);
    if (custom.isNotEmpty) body.addAll(custom);
    if (extraBody != null && extraBody.isNotEmpty) {
      extraBody.forEach((key, value) {
        body[key] = value is String ? parseModelOverrideValue(value) : value;
      });
    }
  }

  /// Extracts a provider-level error from an HTTP-200 JSON envelope before
  /// attempting image extraction. Handles OpenAI/OpenRouter `error` objects and
  /// DashScope's top-level `{code, message}` failure shape.
  static String? _providerError(Map<String, dynamic> body) {
    final error = body['error'];
    if (error != null) {
      if (error is Map) {
        final code = error['code'];
        final message = (error['message'] ?? '').toString().trim();
        final codeText = code == null ? '' : code.toString().trim();
        if (codeText == '0' && message.isEmpty) return null;
        final detail = message.isNotEmpty ? message : codeText;
        if (detail.isNotEmpty && detail != '0') return detail;
      } else {
        final text = error.toString().trim();
        if (text.isNotEmpty) return text;
      }
    }
    final codeRaw = body['code'];
    final codeText = codeRaw == null ? '' : codeRaw.toString().trim();
    final lower = codeText.toLowerCase();
    final message = (body['message'] ?? body['msg'] ?? '').toString().trim();
    if (codeText.isEmpty ||
        lower == '0' ||
        lower == '200' ||
        lower == 'success' ||
        message.isEmpty ||
        _hasImageCollection(body)) {
      return null;
    }
    return message;
  }

  static bool _hasImageCollection(Map<String, dynamic> body) {
    final data = body['data'];
    if (data is List && data.isNotEmpty) return true;
    final images = body['images'];
    if (images is List && images.isNotEmpty) return true;
    final output = body['output'];
    if (output is Map) {
      final choices = output['choices'];
      if (choices is List && choices.isNotEmpty) return true;
      final results = output['results'];
      if (results is List && results.isNotEmpty) return true;
    }
    return false;
  }

  static String _stripTrailingSlash(String value) {
    var out = value;
    while (out.endsWith('/')) {
      out = out.substring(0, out.length - 1);
    }
    return out;
  }

  static String _clip(String value) {
    final text = value.trim();
    return text.length <= 300 ? text : '${text.substring(0, 300)}…';
  }
}
