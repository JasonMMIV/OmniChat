import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../../utils/provider_url.dart';
import '../audio/wav_codec.dart';

enum NetworkTtsKind {
  openai,
  gemini,
  azure,
  minimax,
  qwen,
  groq,
  xai,
  elevenlabs,
  mimo,
  deepseek,
  volcengine,
}

String networkTtsKindDisplayName(NetworkTtsKind k) {
  switch (k) {
    case NetworkTtsKind.openai:
      return 'OpenAI';
    case NetworkTtsKind.gemini:
      return 'Gemini';
    case NetworkTtsKind.azure:
      return 'Azure';
    case NetworkTtsKind.minimax:
      return 'MiniMax';
    case NetworkTtsKind.qwen:
      return 'Qwen';
    case NetworkTtsKind.groq:
      return 'Groq';
    case NetworkTtsKind.xai:
      return 'xAI';
    case NetworkTtsKind.elevenlabs:
      return 'ElevenLabs';
    case NetworkTtsKind.mimo:
      return 'MiMo';
    case NetworkTtsKind.deepseek:
      return 'DeepSeek';
    case NetworkTtsKind.volcengine:
      return 'Volcengine (Doubao)';
  }
}

bool isValidAzureTtsEndpoint(String value) {
  final uri = Uri.tryParse(value.trim());
  return uri != null &&
      uri.hasAuthority &&
      uri.host.isNotEmpty &&
      (uri.scheme == 'http' || uri.scheme == 'https');
}

abstract class TtsServiceOptions {
  final String id;
  final bool enabled;
  final String name;
  final NetworkTtsKind kind;

  TtsServiceOptions({
    String? id,
    required this.enabled,
    required this.name,
    required this.kind,
  }) : id = id ?? const Uuid().v4();

  Map<String, dynamic> toJson();

  static TtsServiceOptions fromJson(Map<String, dynamic> json) {
    final type = (json['kind'] ?? '').toString();
    final enabled = json['enabled'] == true;
    final name = (json['name'] ?? '').toString();
    final id = (json['id'] ?? '').toString();
    switch (type) {
      case 'openai':
        return OpenAiTtsOptions(
          id: id.isEmpty ? null : id,
          enabled: enabled,
          name: name.isEmpty ? 'OpenAI TTS' : name,
          apiKey: (json['apiKey'] ?? '').toString(),
          baseUrl: (json['baseUrl'] ?? 'https://api.openai.com/v1').toString(),
          model: (json['model'] ?? 'gpt-4o-mini-tts').toString(),
          voice: (json['voice'] ?? 'alloy').toString(),
        );
      case 'gemini':
        return GeminiTtsOptions(
          id: id.isEmpty ? null : id,
          enabled: enabled,
          name: name.isEmpty ? 'Gemini TTS' : name,
          apiKey: (json['apiKey'] ?? '').toString(),
          baseUrl: json['baseUrl']?.toString(),
          model: json['model']?.toString(),
          voiceName: (json['voiceName'] ?? 'Kore').toString(),
        );
      case 'azure':
        return AzureTtsOptions(
          id: id.isEmpty ? null : id,
          enabled: enabled,
          name: name.isEmpty ? 'Azure TTS' : name,
          apiKey: (json['apiKey'] ?? '').toString(),
          baseUrl: (json['baseUrl'] ?? '').toString(),
          language: (json['language'] ?? 'zh-CN').toString(),
          voice: (json['voice'] ?? 'zh-CN-XiaoxiaoNeural').toString(),
        );
      case 'minimax':
        return MiniMaxTtsOptions(
          id: id.isEmpty ? null : id,
          enabled: enabled,
          name: name.isEmpty ? 'MiniMax TTS' : name,
          apiKey: (json['apiKey'] ?? '').toString(),
          baseUrl: (json['baseUrl'] ?? 'https://api.minimaxi.com/v1')
              .toString(),
          model: (json['model'] ?? 'speech-2.6-turbo').toString(),
          voiceId: (json['voiceId'] ?? 'female-shaonv').toString(),
          emotion: (json['emotion'] ?? 'calm').toString(),
          speed: _toDouble(json['speed'], 1.0),
        );
      case 'qwen':
        return QwenTtsOptions(
          id: id.isEmpty ? null : id,
          enabled: enabled,
          name: name.isEmpty ? 'Qwen TTS' : name,
          apiKey: (json['apiKey'] ?? '').toString(),
          baseUrl: (json['baseUrl'] ?? 'https://dashscope.aliyuncs.com/api/v1')
              .toString(),
          model: (json['model'] ?? 'qwen3-tts-flash').toString(),
          voice: (json['voice'] ?? 'Cherry').toString(),
          languageType: (json['languageType'] ?? 'Auto').toString(),
        );
      case 'groq':
        return GroqTtsOptions(
          id: id.isEmpty ? null : id,
          enabled: enabled,
          name: name.isEmpty ? 'Groq TTS' : name,
          apiKey: (json['apiKey'] ?? '').toString(),
          baseUrl: (json['baseUrl'] ?? 'https://api.groq.com/openai/v1')
              .toString(),
          model: (json['model'] ?? 'canopylabs/orpheus-v1-english').toString(),
          voice: (json['voice'] ?? 'austin').toString(),
        );
      case 'xai':
        return XaiTtsOptions(
          id: id.isEmpty ? null : id,
          enabled: enabled,
          name: name.isEmpty ? 'xAI TTS' : name,
          apiKey: (json['apiKey'] ?? '').toString(),
          baseUrl: (json['baseUrl'] ?? 'https://api.x.ai/v1').toString(),
          voiceId: (json['voiceId'] ?? 'eve').toString(),
          language: (json['language'] ?? 'auto').toString(),
        );
      case 'elevenlabs':
        return ElevenLabsTtsOptions(
          id: id.isEmpty ? null : id,
          enabled: enabled,
          name: name.isEmpty ? 'ElevenLabs TTS' : name,
          apiKey: (json['apiKey'] ?? '').toString(),
          baseUrl: (json['baseUrl'] ?? 'https://api.elevenlabs.io').toString(),
          modelId: (json['modelId'] ?? 'eleven_multilingual_v2').toString(),
          voiceId: (json['voiceId'] ?? '').toString(),
          outputFormat: (json['outputFormat'] ?? 'mp3_44100_128').toString(),
        );
      case 'mimo':
        return MimoTtsOptions(
          id: id.isEmpty ? null : id,
          enabled: enabled,
          name: name.isEmpty ? 'MiMo TTS' : name,
          apiKey: (json['apiKey'] ?? '').toString(),
          baseUrl: (json['baseUrl'] ?? 'https://api.xiaomimimo.com/v1')
              .toString(),
          model: (json['model'] ?? 'mimo-v2-tts').toString(),
          voice: (json['voice'] ?? 'mimo_default').toString(),
        );
      case 'deepseek':
        return DeepSeekTtsOptions(
          id: id.isEmpty ? null : id,
          enabled: enabled,
          name: name.isEmpty ? 'DeepSeek TTS' : name,
          apiKey: (json['apiKey'] ?? '').toString(),
          baseUrl: (json['baseUrl'] ?? DeepSeekTtsOptions.defaultBaseUrl)
              .toString(),
          voiceId: (json['voiceId'] ?? DeepSeekTtsOptions.defaultVoiceId)
              .toString(),
        );
      case 'volcengine':
        return VolcengineTtsOptions(
          id: id.isEmpty ? null : id,
          enabled: enabled,
          name: name.isEmpty ? 'Volcengine TTS' : name,
          apiKey: (json['apiKey'] ?? '').toString(),
          model:
              VolcengineTtsModel.byId(json['model']?.toString()) ??
              VolcengineTtsModel.v3,
          baseUrl: (json['baseUrl'] ?? '').toString(),
          voiceId: (json['voiceId'] ?? '').toString(),
        );
      default:
        // Fallback to OpenAI shape to avoid crash if kind missing
        return OpenAiTtsOptions(
          id: id.isEmpty ? null : id,
          enabled: enabled,
          name: name.isEmpty ? 'OpenAI TTS' : name,
          apiKey: (json['apiKey'] ?? '').toString(),
          baseUrl: (json['baseUrl'] ?? 'https://api.openai.com/v1').toString(),
          model: (json['model'] ?? 'gpt-4o-mini-tts').toString(),
          voice: (json['voice'] ?? 'alloy').toString(),
        );
    }
  }
}

double _toDouble(dynamic v, double def) {
  if (v == null) return def;
  if (v is num) return v.toDouble();
  try {
    return double.parse(v.toString());
  } catch (_) {
    return def;
  }
}

class OpenAiTtsOptions extends TtsServiceOptions {
  final String apiKey;
  final String baseUrl;
  final String model;
  final String voice;
  OpenAiTtsOptions({
    super.id,
    required super.enabled,
    required super.name,
    required this.apiKey,
    required this.baseUrl,
    required this.model,
    required this.voice,
  }) : super(kind: NetworkTtsKind.openai);

  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'enabled': enabled,
    'name': name,
    'kind': 'openai',
    'apiKey': apiKey,
    'baseUrl': baseUrl,
    'model': model,
    'voice': voice,
  };
}

class GeminiTtsOptions extends TtsServiceOptions {
  static const String defaultBaseUrl =
      'https://generativelanguage.googleapis.com/v1beta';
  static const String defaultModel = 'gemini-3.8-flash-lite-tts';
  static const String _previousDefaultModel = 'gemini-3.1-flash-tts-preview';
  static const Set<String> _retiredModels = <String>{
    _previousDefaultModel,
    'gemini-2.5-flash-preview-tts',
    'gemini-2.5-pro-preview-tts',
  };

  final String apiKey;
  final String baseUrl;
  final String model;
  final String voiceName;
  GeminiTtsOptions({
    super.id,
    required super.enabled,
    required super.name,
    required this.apiKey,
    String? baseUrl,
    String? model,
    required this.voiceName,
  }) : baseUrl = _normalizeBaseUrl(baseUrl),
       model = _normalizeModel(model, baseUrl),
       super(kind: NetworkTtsKind.gemini);

  static String _normalizeBaseUrl(String? raw) {
    final trimmed = (raw ?? '').trim();
    return trimmed.isEmpty ? defaultBaseUrl : trimmed;
  }

  static String _normalizeModel(String? raw, String? rawBaseUrl) {
    final trimmed = (raw ?? '').trim();
    final resolved = trimmed.isEmpty ? defaultModel : trimmed;
    if (!_retiredModels.contains(resolved)) return resolved;
    final endpoint = _normalizeBaseUrl(rawBaseUrl);
    // Only the official Google endpoint is migrated; a custom gateway may use
    // its own alias for the retired model name.
    final matchesOfficial =
        endpoint == defaultBaseUrl || endpoint == '$defaultBaseUrl/';
    return matchesOfficial ? defaultModel : resolved;
  }

  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'enabled': enabled,
    'name': name,
    'kind': 'gemini',
    'apiKey': apiKey,
    'baseUrl': baseUrl,
    'model': model,
    'voiceName': voiceName,
  };
}

class AzureTtsOptions extends TtsServiceOptions {
  final String apiKey;
  final String baseUrl;
  final String language;
  final String voice;

  AzureTtsOptions({
    super.id,
    required super.enabled,
    required super.name,
    required this.apiKey,
    required this.baseUrl,
    required this.language,
    required this.voice,
  }) : super(kind: NetworkTtsKind.azure);

  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'enabled': enabled,
    'name': name,
    'kind': 'azure',
    'apiKey': apiKey,
    'baseUrl': baseUrl,
    'language': language,
    'voice': voice,
  };
}

class MiniMaxTtsOptions extends TtsServiceOptions {
  final String apiKey;
  final String baseUrl;
  final String model;
  final String voiceId;
  final String emotion;
  final double speed;
  MiniMaxTtsOptions({
    super.id,
    required super.enabled,
    required super.name,
    required this.apiKey,
    required this.baseUrl,
    required this.model,
    required this.voiceId,
    required this.emotion,
    required this.speed,
  }) : super(kind: NetworkTtsKind.minimax);

  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'enabled': enabled,
    'name': name,
    'kind': 'minimax',
    'apiKey': apiKey,
    'baseUrl': baseUrl,
    'model': model,
    'voiceId': voiceId,
    'emotion': emotion,
    'speed': speed,
  };
}

class QwenTtsOptions extends TtsServiceOptions {
  final String apiKey;
  final String baseUrl;
  final String model;
  final String voice;
  final String languageType;
  QwenTtsOptions({
    super.id,
    required super.enabled,
    required super.name,
    required this.apiKey,
    required this.baseUrl,
    required this.model,
    required this.voice,
    required this.languageType,
  }) : super(kind: NetworkTtsKind.qwen);

  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'enabled': enabled,
    'name': name,
    'kind': 'qwen',
    'apiKey': apiKey,
    'baseUrl': baseUrl,
    'model': model,
    'voice': voice,
    'languageType': languageType,
  };
}

class GroqTtsOptions extends TtsServiceOptions {
  final String apiKey;
  final String baseUrl;
  final String model;
  final String voice;
  GroqTtsOptions({
    super.id,
    required super.enabled,
    required super.name,
    required this.apiKey,
    required this.baseUrl,
    required this.model,
    required this.voice,
  }) : super(kind: NetworkTtsKind.groq);

  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'enabled': enabled,
    'name': name,
    'kind': 'groq',
    'apiKey': apiKey,
    'baseUrl': baseUrl,
    'model': model,
    'voice': voice,
  };
}

class XaiTtsOptions extends TtsServiceOptions {
  final String apiKey;
  final String baseUrl;
  final String voiceId;
  final String language;
  XaiTtsOptions({
    super.id,
    required super.enabled,
    required super.name,
    required this.apiKey,
    required this.baseUrl,
    required this.voiceId,
    required this.language,
  }) : super(kind: NetworkTtsKind.xai);

  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'enabled': enabled,
    'name': name,
    'kind': 'xai',
    'apiKey': apiKey,
    'baseUrl': baseUrl,
    'voiceId': voiceId,
    'language': language,
  };
}

class ElevenLabsTtsOptions extends TtsServiceOptions {
  final String apiKey;
  final String baseUrl;
  final String modelId;
  final String voiceId;
  final String outputFormat; // e.g. mp3_44100_128

  ElevenLabsTtsOptions({
    super.id,
    required super.enabled,
    required super.name,
    required this.apiKey,
    required this.baseUrl,
    required this.modelId,
    required this.voiceId,
    this.outputFormat = 'mp3_44100_128',
  }) : super(kind: NetworkTtsKind.elevenlabs);

  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'enabled': enabled,
    'name': name,
    'kind': 'elevenlabs',
    'apiKey': apiKey,
    'baseUrl': baseUrl,
    'modelId': modelId,
    'voiceId': voiceId,
    'outputFormat': outputFormat,
  };
}

class MimoTtsOptions extends TtsServiceOptions {
  final String apiKey;
  final String baseUrl;
  final String model;
  final String voice;
  MimoTtsOptions({
    super.id,
    required super.enabled,
    required super.name,
    required this.apiKey,
    required this.baseUrl,
    required this.model,
    required this.voice,
  }) : super(kind: NetworkTtsKind.mimo);

  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'enabled': enabled,
    'name': name,
    'kind': 'mimo',
    'apiKey': apiKey,
    'baseUrl': baseUrl,
    'model': model,
    'voice': voice,
  };
}

/// DeepSeek `/v1/tools/tts` (24 kHz mono 16-bit PCM, voices `stella` / `tide`).
class DeepSeekTtsOptions extends TtsServiceOptions {
  static const String defaultBaseUrl = 'https://api.deepseek.com/v1';
  static const String defaultVoiceId = 'stella';
  static const List<String> voices = <String>['stella', 'tide'];

  final String apiKey;
  final String baseUrl;
  final String voiceId;

  DeepSeekTtsOptions({
    super.id,
    required super.enabled,
    required super.name,
    required this.apiKey,
    String baseUrl = defaultBaseUrl,
    String voiceId = defaultVoiceId,
  }) : baseUrl = baseUrl.trim().isEmpty ? defaultBaseUrl : baseUrl.trim(),
       voiceId = voices.contains(voiceId.trim())
           ? voiceId.trim()
           : defaultVoiceId,
       super(kind: NetworkTtsKind.deepseek);

  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'enabled': enabled,
    'name': name,
    'kind': 'deepseek',
    'apiKey': apiKey,
    'baseUrl': baseUrl,
    'voiceId': voiceId,
  };
}

/// Doubao Speech 2.0 / 3.0. They use different hosts, wire protocols and
/// voices, so the model is part of the persisted option set.
enum VolcengineTtsModel {
  v3('doubao-seed-tts-3.0', 'https://voice.cn-beijing.volces.com/api/v3', {
    'multi_female_tuanzi_v3_uranus_bigtts': 'tuanzi',
    'multi_male_taocheng_v3_uranus_bigtts': 'xiaotian',
    'multi_male_m191_v3_uranus_bigtts': 'yunzhou',
    'multi_male_marcus_v3_uranus_bigtts': 'marcus',
  }),
  v2('doubao-seed-tts-2.0', 'https://openspeech.bytedance.com/api/v3', {
    'zh_female_vv_uranus_bigtts': 'vivi',
    'zh_female_xiaohe_uranus_bigtts': 'xiaohe',
    'zh_male_m191_uranus_bigtts': 'yunzhou',
    'zh_male_taocheng_uranus_bigtts': 'xiaotian',
    'zh_female_tuanzi_uranus_bigtts': 'tuanzi',
  });

  const VolcengineTtsModel(this.id, this.baseUrl, this.voices);

  final String id;
  final String baseUrl;
  final Map<String, String> voices;

  String get defaultVoiceId => voices.keys.first;

  String get displayName => this == v3 ? 'Doubao 3.0' : 'Doubao 2.0';

  static VolcengineTtsModel? byId(String? id) {
    final value = (id ?? '').trim();
    for (final model in values) {
      if (model.id == value || model.name == value) return model;
    }
    return null;
  }

  /// Rejects path-breaking ids and voices that belong to the other model.
  bool acceptsVoice(String voiceId) {
    final id = voiceId.trim();
    return id.isNotEmpty &&
        id != '.' &&
        id != '..' &&
        !values.any((model) => model != this && model.voices.containsKey(id));
  }
}

class VolcengineTtsOptions extends TtsServiceOptions {
  final String apiKey;
  final VolcengineTtsModel model;
  final String baseUrl;
  final String voiceId;

  VolcengineTtsOptions({
    super.id,
    required super.enabled,
    required super.name,
    required this.apiKey,
    this.model = VolcengineTtsModel.v3,
    String baseUrl = '',
    String voiceId = '',
  }) : baseUrl = baseUrl.trim().isEmpty ? model.baseUrl : baseUrl.trim(),
       voiceId = voiceId.trim().isEmpty ? model.defaultVoiceId : voiceId.trim(),
       super(kind: NetworkTtsKind.volcengine);

  static bool validBaseUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    return uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty &&
        !uri.hasFragment;
  }

  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'enabled': enabled,
    'name': name,
    'kind': 'volcengine',
    'apiKey': apiKey,
    'baseUrl': baseUrl,
    'model': model.id,
    'voiceId': voiceId,
  };
}

class NetworkTtsResult {
  final Uint8List bytes;
  final String mime; // e.g. audio/mpeg or audio/wav
  final int? sampleRate; // for PCM->WAV info
  NetworkTtsResult({required this.bytes, required this.mime, this.sampleRate});
}

class NetworkTtsService {
  static Future<NetworkTtsResult> synthesize({
    required TtsServiceOptions options,
    required String text,
    http.Client? client,
    FutureOr<bool> Function()? cancelled,
  }) async {
    final c = client ?? http.Client();
    try {
      switch (options.kind) {
        case NetworkTtsKind.openai:
          return _openAiSpeech(options as OpenAiTtsOptions, text, c, cancelled);
        case NetworkTtsKind.gemini:
          return _geminiSpeech(options as GeminiTtsOptions, text, c, cancelled);
        case NetworkTtsKind.azure:
          return _azureSpeech(options as AzureTtsOptions, text, c, cancelled);
        case NetworkTtsKind.minimax:
          return _miniMaxSpeech(
            options as MiniMaxTtsOptions,
            text,
            c,
            cancelled,
          );
        case NetworkTtsKind.qwen:
          return _qwenSpeech(options as QwenTtsOptions, text, c, cancelled);
        case NetworkTtsKind.groq:
          return _groqSpeech(options as GroqTtsOptions, text, c, cancelled);
        case NetworkTtsKind.xai:
          return _xaiSpeech(options as XaiTtsOptions, text, c, cancelled);
        case NetworkTtsKind.elevenlabs:
          return _elevenLabsSpeech(
            options as ElevenLabsTtsOptions,
            text,
            c,
            cancelled,
          );
        case NetworkTtsKind.mimo:
          return _mimoSpeech(options as MimoTtsOptions, text, c, cancelled);
        case NetworkTtsKind.deepseek:
          return _deepSeekSpeech(
            options as DeepSeekTtsOptions,
            text,
            c,
            cancelled,
          );
        case NetworkTtsKind.volcengine:
          return _volcengineSpeech(
            options as VolcengineTtsOptions,
            text,
            c,
            cancelled,
          );
      }
    } finally {
      if (client == null) {
        try {
          c.close();
        } catch (_) {}
      }
    }
  }

  static Future<NetworkTtsResult> _openAiSpeech(
    OpenAiTtsOptions opt,
    String text,
    http.Client c,
    FutureOr<bool> Function()? cancelled,
  ) async {
    final uri = Uri.parse(
      opt.baseUrl.endsWith('/')
          ? '${opt.baseUrl}audio/speech'
          : '${opt.baseUrl}/audio/speech',
    );
    final body = jsonEncode({
      'model': opt.model,
      'input': text,
      'voice': opt.voice,
      'response_format': 'mp3',
    });
    final req = http.Request('POST', uri)
      ..headers['Authorization'] = 'Bearer ${opt.apiKey}'
      ..headers['Content-Type'] = 'application/json'
      ..body = body;
    final resp = await c.send(req);
    if (cancelled != null && await cancelled()) {
      throw _Cancelled();
    }
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      final text = await resp.stream.bytesToString();
      throw Exception(
        'OpenAI TTS failed: ${resp.statusCode} ${resp.reasonPhrase} $text',
      );
    }
    final bytes = await resp.stream.toBytes();
    return NetworkTtsResult(
      bytes: Uint8List.fromList(bytes),
      mime: 'audio/mpeg',
    );
  }

  static const Duration _geminiRequestTimeout = Duration(seconds: 60);
  static const int _geminiMaxResponseBytes = 10 * 1024 * 1024;

  static Future<NetworkTtsResult> _geminiSpeech(
    GeminiTtsOptions opt,
    String text,
    http.Client c,
    FutureOr<bool> Function()? cancelled,
  ) async {
    final uri = Uri.parse(
      opt.baseUrl.endsWith('/')
          ? '${opt.baseUrl}models/${opt.model}:generateContent'
          : '${opt.baseUrl}/models/${opt.model}:generateContent',
    );
    final body = jsonEncode({
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': text},
          ],
        },
      ],
      'generationConfig': {
        'responseModalities': ['AUDIO'],
        'speechConfig': {
          'voiceConfig': {
            'prebuiltVoiceConfig': {'voiceName': opt.voiceName},
          },
        },
      },
      'model': opt.model,
    });

    final req = http.Request('POST', uri)
      ..headers['x-goog-api-key'] = opt.apiKey
      ..headers['Content-Type'] = 'application/json'
      ..body = body;
    final resp = await c.send(req).timeout(_geminiRequestTimeout);
    if (cancelled != null && await cancelled()) {
      throw _Cancelled();
    }
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      final errorBytes = await _readLimitedBytes(
        resp.stream,
        maxBytes: _geminiMaxResponseBytes,
        timeout: _geminiRequestTimeout,
      );
      final errorText = utf8.decode(errorBytes, allowMalformed: true);
      throw Exception(
        'Gemini TTS failed: ${resp.statusCode} ${resp.reasonPhrase} $errorText',
      );
    }
    final responseBytes = await _readLimitedBytes(
      resp.stream,
      maxBytes: _geminiMaxResponseBytes,
      timeout: _geminiRequestTimeout,
    );
    final jsonObj =
        jsonDecode(utf8.decode(responseBytes)) as Map<String, dynamic>;
    final candidates = (jsonObj['candidates'] as List?) ?? const [];
    if (candidates.isEmpty) {
      throw Exception('Gemini TTS: empty candidates');
    }
    final parts =
        (((candidates[0] as Map)['content'] as Map)['parts'] as List?);
    if (parts == null || parts.isEmpty) {
      throw Exception('Gemini TTS: empty audio parts');
    }
    final inline = (parts[0] as Map)['inlineData'] as Map?;
    if (inline == null) throw Exception('Gemini TTS: no inlineData');
    final dataB64 = (inline['data'] ?? '').toString();
    if (dataB64.isEmpty) throw Exception('Gemini TTS: empty audio data');
    final bytes = Uint8List.fromList(base64Decode(dataB64));
    final mime = (inline['mimeType'] ?? inline['mime_type'] ?? '')
        .toString()
        .trim();
    final type = mime.isEmpty ? ContentType.binary : ContentType.parse(mime);
    if (isRiffWav(bytes) ||
        const <String>{
          'audio/wav',
          'audio/wave',
          'audio/x-wav',
        }.contains(type.mimeType)) {
      final WavInfo wav;
      try {
        wav = parseWav(bytes);
      } on WavFormatException catch (e) {
        throw FormatException('Invalid Gemini WAV audio: ${e.message}');
      }
      return NetworkTtsResult(
        bytes: bytes,
        mime: 'audio/wav',
        sampleRate: wav.sampleRate,
      );
    }
    if (!const <String>{
      'audio/l16',
      'audio/pcm',
      'audio/pcm16',
      'audio/x-pcm',
      'application/octet-stream',
    }.contains(type.mimeType)) {
      throw FormatException(
        'Unsupported Gemini audio format: ${type.mimeType}',
      );
    }
    int? parameter(String name, int fallback) {
      final raw = type.parameters[name];
      if (raw == null || raw.trim().isEmpty) return fallback;
      return int.tryParse(raw.trim());
    }

    final rate = parameter('rate', 24000);
    final channels = parameter('channels', 1);
    if (rate == null || channels == null) {
      throw const FormatException('Invalid Gemini PCM audio parameters.');
    }
    final blockAlign = channels * 2;
    if (channels <= 0 ||
        channels > 0x7fff ||
        rate <= 0 ||
        rate > 0xffffffff ~/ blockAlign ||
        bytes.isEmpty ||
        bytes.length % blockAlign != 0) {
      throw const FormatException('Invalid Gemini 16-bit PCM audio.');
    }
    return NetworkTtsResult(
      bytes: _pcmToWav(bytes, sampleRate: rate, channels: channels),
      mime: 'audio/wav',
      sampleRate: rate,
    );
  }

  static Future<NetworkTtsResult> _azureSpeech(
    AzureTtsOptions opt,
    String text,
    http.Client c,
    FutureOr<bool> Function()? cancelled,
  ) async {
    final configuredBase = opt.baseUrl.trim();
    if (!isValidAzureTtsEndpoint(configuredBase)) {
      throw Exception('Azure TTS endpoint must be an absolute HTTP(S) URL');
    }
    final base = Uri.parse(configuredBase);
    final basePath = base.path.endsWith('/')
        ? base.path.substring(0, base.path.length - 1)
        : base.path;
    final uri = base.replace(
      path: basePath.endsWith('/cognitiveservices/v1')
          ? basePath
          : '$basePath/cognitiveservices/v1',
    );
    final attributeEscape = const HtmlEscape(HtmlEscapeMode.attribute);
    final textEscape = const HtmlEscape(HtmlEscapeMode.element);
    final body =
        '<speak version="1.0" xml:lang="${attributeEscape.convert(opt.language)}">'
        '<voice name="${attributeEscape.convert(opt.voice)}">'
        '${textEscape.convert(text)}</voice></speak>';
    final abort = Completer<void>();
    var finished = false;

    Future<bool> cancellationRequested() async {
      if (cancelled == null || !await cancelled()) return false;
      if (!abort.isCompleted) abort.complete();
      return true;
    }

    Future<void> monitorCancellation() async {
      while (!finished) {
        if (await cancellationRequested()) return;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }

    if (cancelled != null) unawaited(monitorCancellation());
    const fallbackDelays = <Duration>[
      Duration(milliseconds: 200),
      Duration(milliseconds: 600),
    ];
    late http.StreamedResponse resp;
    try {
      for (var attempt = 0; ; attempt++) {
        if (await cancellationRequested()) throw _Cancelled();
        final req =
            http.AbortableRequest('POST', uri, abortTrigger: abort.future)
              ..headers['Ocp-Apim-Subscription-Key'] = opt.apiKey
              ..headers['Content-Type'] = 'application/ssml+xml'
              ..headers['X-Microsoft-OutputFormat'] =
                  'audio-24khz-96kbitrate-mono-mp3'
              ..headers['User-Agent'] = 'OmniChat'
              ..body = body;
        resp = await c.send(req);
        if (await cancellationRequested()) {
          await _cancelAzureResponseStream(resp.stream);
          throw _Cancelled();
        }
        if (!const <int>{429, 502, 503}.contains(resp.statusCode) ||
            attempt == fallbackDelays.length) {
          break;
        }
        final delay =
            _azureRetryAfterDelay(resp.headers['retry-after']) ??
            fallbackDelays[attempt];
        await _cancelAzureResponseStream(resp.stream);
        await _waitForAzureRetry(delay, cancellationRequested);
      }
      final responseBytes = await _readAzureResponseBytes(
        resp.stream,
        abort.future,
      );
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw Exception(
          'Azure TTS failed: ${resp.statusCode} ${resp.reasonPhrase} '
          '${utf8.decode(responseBytes, allowMalformed: true)}',
        );
      }
      return NetworkTtsResult(bytes: responseBytes, mime: 'audio/mpeg');
    } on http.RequestAbortedException {
      throw _Cancelled();
    } finally {
      finished = true;
    }
  }

  static Future<NetworkTtsResult> _miniMaxSpeech(
    MiniMaxTtsOptions opt,
    String text,
    http.Client c,
    FutureOr<bool> Function()? cancelled,
  ) async {
    final uri = Uri.parse(
      opt.baseUrl.endsWith('/')
          ? '${opt.baseUrl}t2a_v2'
          : '${opt.baseUrl}/t2a_v2',
    );
    final body = jsonEncode({
      'model': opt.model,
      'text': text,
      'stream': true,
      'output_format': 'hex',
      'stream_options': {'exclude_aggregated_audio': true},
      'voice_setting': {
        'voice_id': opt.voiceId,
        'emotion': opt.emotion,
        'speed': opt.speed,
      },
    });

    final req = http.Request('POST', uri)
      ..headers['Authorization'] = 'Bearer ${opt.apiKey}'
      ..headers['Content-Type'] = 'application/json'
      ..headers['Accept'] = 'text/event-stream'
      ..body = body;

    final resp = await c.send(req);
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      final txt = await resp.stream.bytesToString();
      throw Exception(
        'MiniMax TTS failed: ${resp.statusCode} ${resp.reasonPhrase} $txt',
      );
    }

    final controller = StreamController<List<int>>();
    final buf = BytesBuilder(copy: false);
    // Parse SSE line-by-line
    final completer = Completer<void>();
    final sub = resp.stream.listen(
      (chunk) {
        controller.add(chunk);
      },
      onDone: () {
        controller.close();
      },
      onError: (e, st) {
        controller.addError(e, st);
        controller.close();
      },
    );

    final transformer = const Utf8Decoder()
        .bind(controller.stream)
        .transform(const LineSplitter());
    transformer.listen(
      (line) {
        if (cancelled != null) {
          // best-effort cancellation gate
        }
        if (!line.startsWith('data:')) return;
        final dataStr = line.substring(5).trim();
        if (dataStr == '[DONE]') return;
        try {
          final obj = jsonDecode(dataStr) as Map<String, dynamic>;
          final data = obj['data'] as Map<String, dynamic>?;
          final audioHex = (data?['audio'] ?? '').toString();
          if (audioHex.isEmpty) return;
          buf.add(_hexToBytes(audioHex));
        } catch (_) {
          // ignore malformed lines
        }
      },
      onDone: () {
        if (!completer.isCompleted) completer.complete();
      },
      onError: (e, st) {
        if (!completer.isCompleted) completer.completeError(e, st);
      },
    );

    await completer.future;
    try {
      await sub.cancel();
    } catch (_) {}

    final bytes = buf.takeBytes();
    return NetworkTtsResult(
      bytes: Uint8List.fromList(bytes),
      mime: 'audio/mpeg',
      sampleRate: 32000,
    );
  }

  static Future<NetworkTtsResult> _elevenLabsSpeech(
    ElevenLabsTtsOptions opt,
    String text,
    http.Client c,
    FutureOr<bool> Function()? cancelled,
  ) async {
    final base = opt.baseUrl.endsWith('/')
        ? opt.baseUrl.substring(0, opt.baseUrl.length - 1)
        : opt.baseUrl;
    final outputFmt = (opt.outputFormat.isEmpty)
        ? 'mp3_44100_128'
        : opt.outputFormat;
    final uri = Uri.parse(
      '$base/v1/text-to-speech/${opt.voiceId}?output_format=$outputFmt',
    );
    final body = jsonEncode({'text': text, 'model_id': opt.modelId});
    final req = http.Request('POST', uri)
      ..headers['xi-api-key'] = opt.apiKey
      ..headers['Content-Type'] = 'application/json'
      ..body = body;
    final resp = await c.send(req);
    if (cancelled != null && await cancelled()) {
      throw _Cancelled();
    }
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      final txt = await resp.stream.bytesToString();
      throw Exception(
        'ElevenLabs TTS failed: ${resp.statusCode} ${resp.reasonPhrase} $txt',
      );
    }
    final bytes = await resp.stream.toBytes();
    // Determine mime based on output format
    final lower = outputFmt.toLowerCase();
    final mime = lower.startsWith('mp3_')
        ? 'audio/mpeg'
        : lower.startsWith('pcm_')
        ? 'audio/wav' // we don't convert PCM to WAV here; default to mp3
        : lower.startsWith('opus_')
        ? 'audio/ogg'
        : 'application/octet-stream';
    return NetworkTtsResult(bytes: Uint8List.fromList(bytes), mime: mime);
  }

  static Future<NetworkTtsResult> _qwenSpeech(
    QwenTtsOptions opt,
    String text,
    http.Client c,
    FutureOr<bool> Function()? cancelled,
  ) async {
    final uri = Uri.parse(
      opt.baseUrl.endsWith('/')
          ? '${opt.baseUrl}services/aigc/text-to-speech/synthesis'
          : '${opt.baseUrl}/services/aigc/text-to-speech/synthesis',
    );
    final body = jsonEncode({
      'model': opt.model,
      'input': {'text': text},
      'parameters': {
        'voice': opt.voice,
        if (opt.languageType.isNotEmpty && opt.languageType != 'Auto')
          'language_type': opt.languageType,
      },
    });
    final req = http.Request('POST', uri)
      ..headers['Authorization'] = 'Bearer ${opt.apiKey}'
      ..headers['Content-Type'] = 'application/json'
      ..body = body;
    final resp = await c.send(req);
    if (cancelled != null && await cancelled()) throw _Cancelled();
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      final txt = await resp.stream.bytesToString();
      throw Exception(
        'Qwen TTS failed: ${resp.statusCode} ${resp.reasonPhrase} $txt',
      );
    }
    final bytes = await resp.stream.toBytes();
    return NetworkTtsResult(
      bytes: Uint8List.fromList(bytes),
      mime: 'audio/mpeg',
    );
  }

  static Future<NetworkTtsResult> _groqSpeech(
    GroqTtsOptions opt,
    String text,
    http.Client c,
    FutureOr<bool> Function()? cancelled,
  ) async {
    final uri = Uri.parse(
      opt.baseUrl.endsWith('/')
          ? '${opt.baseUrl}audio/speech'
          : '${opt.baseUrl}/audio/speech',
    );
    final body = jsonEncode({
      'model': opt.model,
      'input': text,
      'voice': opt.voice,
      'response_format': 'mp3',
    });
    final req = http.Request('POST', uri)
      ..headers['Authorization'] = 'Bearer ${opt.apiKey}'
      ..headers['Content-Type'] = 'application/json'
      ..body = body;
    final resp = await c.send(req);
    if (cancelled != null && await cancelled()) throw _Cancelled();
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      final txt = await resp.stream.bytesToString();
      throw Exception(
        'Groq TTS failed: ${resp.statusCode} ${resp.reasonPhrase} $txt',
      );
    }
    final bytes = await resp.stream.toBytes();
    return NetworkTtsResult(
      bytes: Uint8List.fromList(bytes),
      mime: 'audio/mpeg',
    );
  }

  static Future<NetworkTtsResult> _xaiSpeech(
    XaiTtsOptions opt,
    String text,
    http.Client c,
    FutureOr<bool> Function()? cancelled,
  ) async {
    final uri = Uri.parse(
      opt.baseUrl.endsWith('/')
          ? '${opt.baseUrl}audio/speech'
          : '${opt.baseUrl}/audio/speech',
    );
    final body = jsonEncode({
      'input': text,
      'voice': opt.voiceId,
      if (opt.language.isNotEmpty && opt.language != 'auto')
        'language': opt.language,
    });
    final req = http.Request('POST', uri)
      ..headers['Authorization'] = 'Bearer ${opt.apiKey}'
      ..headers['Content-Type'] = 'application/json'
      ..body = body;
    final resp = await c.send(req);
    if (cancelled != null && await cancelled()) throw _Cancelled();
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      final txt = await resp.stream.bytesToString();
      throw Exception(
        'xAI TTS failed: ${resp.statusCode} ${resp.reasonPhrase} $txt',
      );
    }
    final bytes = await resp.stream.toBytes();
    return NetworkTtsResult(
      bytes: Uint8List.fromList(bytes),
      mime: 'audio/mpeg',
    );
  }

  static Future<NetworkTtsResult> _mimoSpeech(
    MimoTtsOptions opt,
    String text,
    http.Client c,
    FutureOr<bool> Function()? cancelled,
  ) async {
    final uri = Uri.parse(
      opt.baseUrl.endsWith('/')
          ? '${opt.baseUrl}audio/speech'
          : '${opt.baseUrl}/audio/speech',
    );
    final body = jsonEncode({
      'model': opt.model,
      'input': text,
      'voice': opt.voice,
    });
    final req = http.Request('POST', uri)
      ..headers['Authorization'] = 'Bearer ${opt.apiKey}'
      ..headers['Content-Type'] = 'application/json'
      ..body = body;
    final resp = await c.send(req);
    if (cancelled != null && await cancelled()) throw _Cancelled();
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      final txt = await resp.stream.bytesToString();
      throw Exception(
        'MiMo TTS failed: ${resp.statusCode} ${resp.reasonPhrase} $txt',
      );
    }
    final bytes = await resp.stream.toBytes();
    return NetworkTtsResult(
      bytes: Uint8List.fromList(bytes),
      mime: 'audio/mpeg',
    );
  }

  // ---------------------------------------------------------------------------
  // DeepSeek (`/v1/tools/tts`) — 24 kHz mono 16-bit PCM.
  // ---------------------------------------------------------------------------

  static const Duration _deepSeekRequestTimeout = Duration(seconds: 60);
  static const int _deepSeekMaxResponseBytes = 10 * 1024 * 1024;

  static Future<NetworkTtsResult> _deepSeekSpeech(
    DeepSeekTtsOptions opt,
    String text,
    http.Client c,
    FutureOr<bool> Function()? cancelled,
  ) async {
    final normalized = ensureProviderApiVersion(
      opt.baseUrl,
      providerType: 'openai',
    ).url;
    final base = normalized.endsWith('/')
        ? normalized.substring(0, normalized.length - 1)
        : normalized;
    final uri = Uri.parse('$base/tools/tts');
    final body = jsonEncode({
      'text': text,
      'voice_id': opt.voiceId,
      'format': 'pcm',
      'filter_markdown': false,
    });
    final req = http.Request('POST', uri)
      ..headers['Authorization'] = 'Bearer ${opt.apiKey.trim()}'
      ..headers['Content-Type'] = 'application/json'
      ..body = body;
    final resp = await c.send(req).timeout(_deepSeekRequestTimeout);
    if (cancelled != null && await cancelled()) throw _Cancelled();
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      final errorBytes = await _readLimitedBytes(
        resp.stream,
        maxBytes: 1024 * 1024,
        timeout: _deepSeekRequestTimeout,
      );
      final errorText = utf8.decode(errorBytes, allowMalformed: true);
      throw Exception(
        'DeepSeek TTS failed: ${resp.statusCode} ${resp.reasonPhrase} '
        '${errorText.length > 300 ? '${errorText.substring(0, 300)}…' : errorText}',
      );
    }
    final rawMime = (resp.headers['content-type'] ?? '').trim().toLowerCase();
    final mime = rawMime.split(';').first.trim();
    if (mime.isNotEmpty &&
        mime != 'audio/pcm' &&
        mime != 'application/octet-stream') {
      throw FormatException('Unsupported DeepSeek audio format: $mime');
    }
    final pcm = await _readLimitedBytes(
      resp.stream,
      maxBytes: _deepSeekMaxResponseBytes,
      timeout: _deepSeekRequestTimeout,
    );
    if (cancelled != null && await cancelled()) throw _Cancelled();
    // A half sample means the provider truncates the stream; a WAV header
    // around uneven data would hide that.
    if (pcm.isEmpty || pcm.length.isOdd) {
      throw const FormatException('Incomplete DeepSeek PCM audio.');
    }
    return NetworkTtsResult(
      bytes: _pcmToWav(pcm, sampleRate: 24000),
      mime: 'audio/wav',
      sampleRate: 24000,
    );
  }

  // ---------------------------------------------------------------------------
  // Volcengine / Doubao (`/api/v3`) — NDJSON (v3) and JSON lines (v2).
  // ---------------------------------------------------------------------------

  static const Duration _volcengineRequestTimeout = Duration(seconds: 30);
  static const Duration _volcengineStreamTimeout = Duration(seconds: 120);
  static const int _volcengineMaxResponseBytes = 16 * 1024 * 1024;

  static Future<NetworkTtsResult> _volcengineSpeech(
    VolcengineTtsOptions opt,
    String text,
    http.Client c,
    FutureOr<bool> Function()? cancelled,
  ) async {
    if (cancelled != null && await cancelled()) throw _Cancelled();
    if (opt.apiKey.trim().isEmpty ||
        !VolcengineTtsOptions.validBaseUrl(opt.baseUrl) ||
        !opt.model.acceptsVoice(opt.voiceId)) {
      throw const FormatException('Invalid Volcengine TTS configuration.');
    }
    final v3 = opt.model == VolcengineTtsModel.v3;
    final base = Uri.parse(opt.baseUrl);
    final segments = base.pathSegments
        .where((segment) => segment.isNotEmpty)
        .toList();
    final uri = base.replace(
      pathSegments: <String>[
        ...segments,
        if (v3) ...<String>[
          'text-to-speech',
          opt.voiceId,
          'streaming',
        ] else ...<String>['tts', 'unidirectional'],
      ],
    );
    const output = <String, dynamic>{'format': 'mp3', 'sample_rate': 24000};
    final abort = Completer<void>();
    var finished = false;

    Future<bool> cancellationRequested() async {
      if (cancelled == null || !await cancelled()) return false;
      if (!abort.isCompleted) abort.complete();
      return true;
    }

    Future<void> monitorCancellation() async {
      while (!finished) {
        if (await cancellationRequested()) return;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }

    if (cancelled != null) unawaited(monitorCancellation());
    http.StreamedResponse? response;
    StreamIterator<String>? lines;
    try {
      final request =
          http.AbortableRequest('POST', uri, abortTrigger: abort.future)
            ..followRedirects = false
            ..headers.addAll(<String, String>{
              'Content-Type': 'application/json',
              'X-Api-Key': opt.apiKey.trim(),
              if (v3)
                'X-Request-Id': const Uuid().v4()
              else ...<String, String>{
                'X-Api-Request-Id': const Uuid().v4(),
                'X-Api-Resource-Id': 'seed-tts-2.0',
              },
            })
            ..body = jsonEncode({
              if (v3) ...<String, dynamic>{
                'model_id': opt.model.id,
                'text': text,
                'output_format': output,
              } else
                'req_params': <String, dynamic>{
                  'speaker': opt.voiceId,
                  'text': text,
                  'audio_params': output,
                },
            });
      response = await c.send(request).timeout(_volcengineRequestTimeout);
      if (await cancellationRequested()) throw _Cancelled();
      if (response.statusCode != 200) {
        await _drainResponseStream(response.stream);
        throw HttpException(
          'Volcengine TTS failed (HTTP ${response.statusCode}).',
        );
      }
      // Bound even an unterminated line from a misconfigured gateway.
      var remaining = _volcengineMaxResponseBytes;
      lines = StreamIterator<String>(
        response.stream
            .map((chunk) {
              remaining -= chunk.length;
              if (remaining < 0) {
                throw const HttpException('Volcengine TTS response too large.');
              }
              return chunk;
            })
            .transform(utf8.decoder)
            .transform(const LineSplitter()),
      );
      final result = await _readVolcengineAudio(
        lines,
        opt.model,
      ).timeout(_volcengineStreamTimeout);
      if (await cancellationRequested()) throw _Cancelled();
      return result;
    } on http.RequestAbortedException {
      throw _Cancelled();
    } on http.ClientException {
      // ClientException can embed the URL, including custom gateway credentials.
      throw const HttpException('Volcengine TTS connection failed.');
    } on FormatException {
      // Decoder messages may echo private response text.
      throw const FormatException('Invalid Volcengine TTS response.');
    } finally {
      finished = true;
      if (!abort.isCompleted) abort.complete();
      try {
        await lines?.cancel();
      } catch (_) {}
    }
  }

  static Future<NetworkTtsResult> _readVolcengineAudio(
    StreamIterator<String> lines,
    VolcengineTtsModel model,
  ) async {
    final audio = BytesBuilder(copy: false);
    NetworkTtsResult finish() {
      if (audio.isEmpty) throw const FormatException();
      return NetworkTtsResult(bytes: audio.takeBytes(), mime: 'audio/mpeg');
    }

    while (await lines.moveNext()) {
      final line = lines.current;
      if (line.trim().isEmpty) continue;
      final event = jsonDecode(line);
      if (event is! Map<String, dynamic>) throw const FormatException();
      Object? data;
      if (model == VolcengineTtsModel.v3) {
        switch (event['event']) {
          case 'ready':
          case 'alignment':
            continue;
          case 'audio':
            data = event['audio'];
            break;
          case 'final':
            if (event['reason'] != 'TTS_STREAM_FINAL_REASON_CLOSED') {
              throw const HttpException('Volcengine TTS ended unexpectedly.');
            }
            return finish();
          case 'error':
            throw const HttpException('Volcengine TTS synthesis failed.');
          default:
            throw const FormatException();
        }
      } else {
        final rawCode = event['code'];
        final code = rawCode is num ? rawCode.toInt() : null;
        if (code == null) throw const FormatException();
        if (code == 0) {
          data = event['data'];
          if (data == null && event['sentence'] != null) continue;
        } else if (code == 20000000) {
          return finish();
        } else {
          throw HttpException('Volcengine TTS failed (code $code).');
        }
      }
      if (data is! String || data.isEmpty) throw const FormatException();
      try {
        audio.add(base64Decode(data));
      } on FormatException {
        throw const FormatException('Invalid Volcengine TTS response.');
      }
    }
    throw const HttpException('Incomplete Volcengine TTS stream.');
  }
}

Future<void> _drainResponseStream(Stream<List<int>> stream) async {
  try {
    await stream.drain<void>();
  } catch (_) {}
}

Duration? _azureRetryAfterDelay(String? value) {
  final raw = value?.trim();
  if (raw == null || raw.isEmpty) return null;
  final seconds = int.tryParse(raw);
  if (seconds != null && seconds >= 0) return Duration(seconds: seconds);
  try {
    final delay = HttpDate.parse(raw)
        .toUtc()
        .difference(DateTime.now().toUtc());
    return delay.isNegative ? Duration.zero : delay;
  } catch (_) {
    return null;
  }
}

Future<void> _cancelAzureResponseStream(Stream<List<int>> stream) async {
  try {
    await stream.listen((_) {}).cancel();
  } catch (_) {}
}

Future<void> _waitForAzureRetry(
  Duration delay,
  FutureOr<bool> Function() cancelled,
) async {
  final elapsed = Stopwatch()..start();
  while (elapsed.elapsed < delay) {
    if (await cancelled()) throw _Cancelled();
    final remaining = delay - elapsed.elapsed;
    await Future<void>.delayed(
      remaining < const Duration(milliseconds: 50)
          ? remaining
          : const Duration(milliseconds: 50),
    );
  }
  if (await cancelled()) throw _Cancelled();
}

Future<Uint8List> _readLimitedBytes(
  Stream<List<int>> stream, {
  required int maxBytes,
  required Duration timeout,
}) async {
  final builder = BytesBuilder(copy: false);
  await for (final chunk in stream.timeout(timeout)) {
    if (builder.length + chunk.length > maxBytes) {
      throw FormatException('Response body exceeds $maxBytes bytes');
    }
    builder.add(chunk);
  }
  return builder.takeBytes();
}

Future<Uint8List> _readAzureResponseBytes(
  Stream<List<int>> stream,
  Future<void> abortTrigger,
) async {
  final chunks = BytesBuilder(copy: false);
  final iterator = StreamIterator<List<int>>(stream);
  var aborted = false;
  unawaited(
    abortTrigger.then((_) async {
      aborted = true;
      try {
        await iterator.cancel();
      } catch (_) {}
    }),
  );
  try {
    while (await iterator.moveNext()) {
      chunks.add(iterator.current);
    }
    if (aborted) throw _Cancelled();
  } finally {
    try {
      await iterator.cancel();
    } catch (_) {}
  }
  return chunks.takeBytes();
}

class _Cancelled implements Exception {}

/// PCM16 → WAV。實作已收斂到 `lib/core/services/audio/wav_codec.dart`，
/// 避免 STT／TTS 各有一份 header 實作（plan §6.3）。
Uint8List _pcmToWav(
  Uint8List pcm, {
  required int sampleRate,
  int channels = 1,
  int bitsPerSample = 16,
}) => pcm16MonoToWav(
  pcm,
  sampleRate: sampleRate,
  channels: channels,
  bitsPerSample: bitsPerSample,
);

Uint8List _hexToBytes(String hex) {
  final clean = hex.replaceAll(RegExp(r'\s+'), '');
  if (clean.length % 2 != 0) {
    throw FormatException('Hex string must have even length');
  }
  final out = Uint8List(clean.length ~/ 2);
  for (int i = 0; i < clean.length; i += 2) {
    out[i ~/ 2] = int.parse(clean.substring(i, i + 2), radix: 16);
  }
  return out;
}
