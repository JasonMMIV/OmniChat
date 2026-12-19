// OpenAI Responses audio / hosted-video media support (GPT-6.3 Astra).
//
// Ported from Chevey339/kelivo@47e09051c
// (`lib/core/services/api/providers/openai/responses_media.dart`, AGPL-3.0),
// modified for OmniChat on 2026-12-19:
//   - Inline audio budget uses OmniChat's shared 24 MiB `inlineMediaBudgetBytes`
//     (32 MiB JSON body cap minus 8 MiB headroom) instead of 50 MiB.
//   - `ResponsesFiles` takes an injected streaming client factory (never
//     `DioHttpClient`, which buffers the whole multipart body in memory).
//   - Path remapping is injected (`fixPath`) so this module stays pure Dart.
// See THIRD_PARTY_NOTICES.md.
//
// Design notes (OmniChat plan §5.2):
//   - Video is hosted via the Files API (`purpose=user_data`, 1h expiry) and
//     referenced as `input_video_reference` + the `video_read` server tool.
//   - Audio is inline (`input_audio.audio_url`) on the official key when the
//     running inline total is ≤ 4 MiB, otherwise uploaded and referenced as
//     `input_audio.file_id`. ChatGPT OAuth can only inline.
//   - Hosted video cannot coexist with client function / MCP tools; the
//     conflict is checked BEFORE any upload so a large file is never sent.
//   - `toString()` never includes file paths, base64 payloads or response
//     bodies.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:path/path.dart' as p;

import 'attachment_kind.dart';
import 'inline_media_budget.dart';
import 'native_input_parts.dart';
import 'responses_media_support.dart';
import 'stream_retry_policy.dart' show ApiHttpException;

/// Canonical `video_read` server tool declaration for hosted video.
const Map<String, dynamic> responsesVideoTool = <String, dynamic>{
  'type': 'video_read',
  'execution': 'server',
};

/// Raw ceiling for one uploaded audio file (100 MiB).
const int responsesAudioMaxBytes = 100 * 1024 * 1024;

/// Raw ceiling for one hosted video file (512 MiB).
const int responsesVideoMaxBytes = 512 * 1024 * 1024;

/// Cumulative inline audio threshold above which the official API-key path
/// switches to the Files API (4 MiB).
const int _preferUploadAfterBytes = 4 * 1024 * 1024;

/// Files API response JSON ceiling (bounded read).
const int responsesFilesResponseCapBytes = 256 * 1024;

/// Maximum cached file-id entries (FIFO eviction).
const int responsesFilesCacheMaxEntries = 128;

/// Uploaded file lifetime (provider expires_at wins when present).
const Duration responsesFilesTtl = Duration(hours: 1);
const Duration _responsesFilesExpiryLeeway = Duration(minutes: 1);

/// Typed, code-carrying media error. `detail` is a fixed safe message (or a
/// tool name); it never carries file paths, base64 payloads or HTTP bodies.
class ResponsesMediaError implements Exception {
  const ResponsesMediaError(this.code, [this.detail = '']);

  static const String unsupportedVideoConnection =
      'unsupported_video_connection';
  static const String unsupportedAudioConnection =
      'unsupported_audio_connection';
  static const String videoRequiresOpenAiKey = 'video_requires_openai_key';
  static const String audioEnableInput = 'audio_enable_input';
  static const String videoEnableInput = 'video_enable_input';
  static const String inlineMediaTooLarge = 'inline_media_too_large';
  static const String inlineAudioTooLarge = 'inline_audio_too_large';
  static const String videoTooLarge = 'video_too_large';
  static const String audioTooLarge = 'audio_too_large';
  static const String unsupportedAudioFormat = 'unsupported_audio_format';
  static const String customOverrideConflict = 'custom_override_conflict';
  static const String videoToolsConflict = 'video_tools_conflict';
  static const String conversationUnsupported = 'conversation_unsupported';
  static const String toolChoiceConflict = 'tool_choice_conflict';
  static const String fileUnreadable = 'file_unreadable';
  static const String filesUploadFailed = 'files_upload_failed';

  final String code;
  final String detail;

  @override
  String toString() => detail.isEmpty
      ? 'ResponsesMediaError($code)'
      : 'ResponsesMediaError($code): $detail';
}

/// Per-request Responses media builder (audio + hosted video).
///
/// One instance is created per send attempt: video file uploads are cached
/// process-wide in [ResponsesFiles], so a retry / tool follow-up round reverts
/// to cache hits instead of re-uploading large files.
class ResponsesMediaInput {
  ResponsesMediaInput({
    this.files,
    Map<String, dynamic>? overrides,
    this.tools,
    this.fixPath,
  }) : overrides = overrides ?? const <String, dynamic>{};

  ResponsesMediaInput.forCompaction()
    : files = null,
      overrides = const <String, dynamic>{},
      tools = const <Map<String, dynamic>>[],
      fixPath = null,
      _compacting = true;

  final ResponsesFiles? files;

  /// Merged custom-body overrides (`_customBody` + `extraBody`), used for
  /// preflight checks (client tools, `tool_choice`, custom `input`/`model`).
  final Map<String, dynamic> overrides;

  /// Projected Responses tool list that will actually be sent (excluding the
  /// canonical `video_read` entry added by this builder).
  final List<Map<String, dynamic>>? tools;

  /// Injected path remapper (e.g. `SandboxPathResolver.fix`).
  final String Function(String path)? fixPath;

  int _inlineBytes = 0;
  bool hasVideo = false;
  bool _hasMedia = false;
  bool _compacting = false;
  bool _videoToolsChecked = false;

  /// Whether any media descriptor was processed (audio, video or omitted).
  bool get hasMedia => _hasMedia;

  /// Whether any inline (base64) media was reserved on this request.
  bool get hasInlineMedia => _inlineBytes > 0;

  /// Inline (encoded) bytes reserved so far.
  int get inlineBytes => _inlineBytes;

  /// Whether the compaction placeholder mode is active.
  bool get isCompaction => _compacting;

  /// Latest-turn defense: reject unsupported media before any upload or body
  /// is built. Historical turns are never validated (they must not block
  /// continuing a text conversation).
  static void validateLatest({
    required ResponsesMediaSupport support,
    required bool hasAudio,
    required bool hasVideo,
  }) {
    if (hasAudio && support == ResponsesMediaSupport.none) {
      throw const ResponsesMediaError(
        ResponsesMediaError.unsupportedAudioConnection,
        'Responses audio input requires GPT-6.3 Astra with OpenAI or ChatGPT.',
      );
    }
    if (hasVideo && support != ResponsesMediaSupport.audioAndVideo) {
      throw ResponsesMediaError(
        support == ResponsesMediaSupport.audio
            ? ResponsesMediaError.videoRequiresOpenAiKey
            : ResponsesMediaError.unsupportedVideoConnection,
        'This connection does not support video_read. Use GPT-6.3 Astra with '
        'an OpenAI API key.',
      );
    }
  }

  /// Build one Responses content part for [uri] (`video` chooses the hosted
  /// video shape; otherwise audio).
  ///
  /// Throws [ResponsesMediaError] for validation / budget failures,
  /// [FileSystemException] for missing/empty/unreadable local files and
  /// [FormatException] for malformed `data:` audio URIs.
  Future<Map<String, dynamic>> build({
    required ResponsesMediaSupport support,
    required String upstreamId,
    required String uri,
    required String mime,
    required bool video,
  }) async {
    _hasMedia = true;
    if (_compacting) {
      return <String, dynamic>{
        'type': 'input_text',
        'text': '[Audio/Video attachment omitted during context compaction.]',
      };
    }
    _checkOverrides(upstreamId);
    if (video) {
      if (support != ResponsesMediaSupport.audioAndVideo) {
        throw ResponsesMediaError(
          support == ResponsesMediaSupport.audio
              ? ResponsesMediaError.videoRequiresOpenAiKey
              : ResponsesMediaError.unsupportedVideoConnection,
          'This connection does not support video_read. Use GPT-6.3 Astra '
          'with an OpenAI API key.',
        );
      }
      return _buildVideo(uri: uri, mime: mime);
    }
    if (support == ResponsesMediaSupport.none) {
      throw const ResponsesMediaError(
        ResponsesMediaError.unsupportedAudioConnection,
        'Responses audio input requires GPT-6.3 Astra with OpenAI or '
        'ChatGPT.',
      );
    }
    final wireMime = responsesAudioWireMime(mime);
    if (wireMime == null) {
      throw const ResponsesMediaError(
        ResponsesMediaError.unsupportedAudioFormat,
        'Unsupported Responses audio format. Use WAV, MP3, M4A or OGG.',
      );
    }
    if (uri.toLowerCase().startsWith('data:')) {
      return _buildInlineAudioDataUri(uri, wireMime);
    }
    if (uri.startsWith('http://') || uri.startsWith('https://')) {
      throw const ResponsesMediaError(
        ResponsesMediaError.fileUnreadable,
        'Audio must be a local file or data URI.',
      );
    }
    return _buildAudioFile(uri: uri, wireMime: wireMime, support: support);
  }

  /// Restores the canonical server `video_read` tool when a custom `tools`
  /// override replaced the tool list. No-op when no video was used or when
  /// `tools` was not overridden.
  void restoreVideoTool(Map<String, dynamic> body) {
    if (!hasVideo || !overrides.containsKey('tools')) return;
    final raw = body['tools'];
    final next = <dynamic>[];
    if (raw is List) {
      for (final entry in raw) {
        if (entry is Map && (entry['type'] ?? '').toString() == 'video_read') {
          continue;
        }
        next.add(entry);
      }
    }
    next.add(Map<String, dynamic>.from(responsesVideoTool));
    body['tools'] = next;
  }

  Future<Map<String, dynamic>> _buildVideo({
    required String uri,
    required String mime,
  }) async {
    final lower = uri.toLowerCase();
    if (lower.startsWith('data:')) {
      throw const ResponsesMediaError(
        ResponsesMediaError.unsupportedVideoConnection,
        'Hosted video must be a local file, not a data URI.',
      );
    }
    if (lower.startsWith('http://') || lower.startsWith('https://')) {
      throw const ResponsesMediaError(
        ResponsesMediaError.unsupportedVideoConnection,
        'Hosted video must be a local file, not a remote URL.',
      );
    }
    _checkVideoTools();
    final file = _resolveFile(uri);
    final stat = await _statFile(file);
    if (stat.size > responsesVideoMaxBytes) {
      throw const ResponsesMediaError(
        ResponsesMediaError.videoTooLarge,
        'Hosted video cannot exceed 512 MB.',
      );
    }
    final uploader = files;
    if (uploader == null) {
      throw const ResponsesMediaError(
        ResponsesMediaError.filesUploadFailed,
        'Video requires the OpenAI Files API.',
      );
    }
    final wireMime = responsesVideoWireMime(mime, uri);
    String id;
    try {
      id = await uploader.upload(file, stat, wireMime);
    } on ResponsesMediaError {
      rethrow;
    } catch (e) {
      throw ResponsesMediaError(
        ResponsesMediaError.filesUploadFailed,
        _safeUploadDetail(e),
      );
    }
    hasVideo = true;
    return <String, dynamic>{
      'type': 'input_video_reference',
      'execution': 'server',
      'file_id': id,
    };
  }

  Map<String, dynamic> _buildInlineAudioDataUri(String uri, String wireMime) {
    final comma = uri.indexOf(',');
    if (comma < 0) {
      throw const FormatException('Invalid audio data URI.');
    }
    final header = uri.substring(0, comma).toLowerCase();
    if (!header.endsWith(';base64')) {
      throw const FormatException('Audio data URI must be base64 encoded.');
    }
    final payload = uri.substring(comma + 1);
    if (payload.isEmpty) {
      throw const FormatException('Audio data URI is empty.');
    }
    final prefix = 'data:$wireMime;base64,';
    _reserve(prefix.length + payload.length);
    return <String, dynamic>{
      'type': 'input_audio',
      'audio_url': '$prefix$payload',
    };
  }

  Future<Map<String, dynamic>> _buildAudioFile({
    required String uri,
    required String wireMime,
    required ResponsesMediaSupport support,
  }) async {
    final file = _resolveFile(uri);
    final stat = await _statFile(file);
    if (stat.size > responsesAudioMaxBytes) {
      throw const ResponsesMediaError(
        ResponsesMediaError.audioTooLarge,
        'OpenAI audio uploads cannot exceed 100 MiB.',
      );
    }
    final prefix = 'data:$wireMime;base64,';
    final encodedLength = inlineMediaEncodedLength(stat.size);
    final uploader = files;
    if (support == ResponsesMediaSupport.audioAndVideo &&
        uploader != null &&
        _inlineBytes + prefix.length + encodedLength >
            _preferUploadAfterBytes) {
      String id;
      try {
        id = await uploader.upload(file, stat, wireMime);
      } on ResponsesMediaError {
        rethrow;
      } catch (e) {
        throw ResponsesMediaError(
          ResponsesMediaError.filesUploadFailed,
          _safeUploadDetail(e),
        );
      }
      return <String, dynamic>{'type': 'input_audio', 'file_id': id};
    }
    _reserve(prefix.length + encodedLength);
    final buffer = StringBuffer();
    var actualLength = 0;
    await for (final chunk
        in file.openRead(0, stat.size).transform(base64.encoder)) {
      buffer.write(chunk);
      actualLength += chunk.length;
    }
    if (actualLength != encodedLength) {
      throw const FormatException('Audio size changed while reading.');
    }
    return <String, dynamic>{
      'type': 'input_audio',
      'audio_url': '$prefix${buffer.toString()}',
    };
  }

  void _reserve(int bytes) {
    if (_inlineBytes + bytes > inlineAudioBudgetBytes) {
      throw const ResponsesMediaError(
        ResponsesMediaError.inlineAudioTooLarge,
        'Inline audio exceeds 24 MiB including base64 and earlier recordings. '
        'Shorten the audio or start a new chat.',
      );
    }
    _inlineBytes += bytes;
  }

  void _checkOverrides(String upstreamId) {
    if (overrides.containsKey('input')) {
      throw const ResponsesMediaError(
        ResponsesMediaError.customOverrideConflict,
        'Remove the custom input or model override before sending audio or '
        'video.',
      );
    }
    if (overrides.containsKey('model')) {
      final model = overrides['model']?.toString().trim() ?? '';
      if (model != upstreamId) {
        throw const ResponsesMediaError(
          ResponsesMediaError.customOverrideConflict,
          'Remove the custom input or model override before sending audio or '
          'video.',
        );
      }
    }
  }

  void _checkVideoTools() {
    if (_videoToolsChecked) return;
    if (overrides['conversation'] != null) {
      throw const ResponsesMediaError(
        ResponsesMediaError.conversationUnsupported,
        'Video input cannot use the Conversations API.',
      );
    }
    final toolChoice = overrides['tool_choice'];
    if (toolChoice != null) {
      var ok = false;
      if (toolChoice is String) {
        ok = toolChoice == 'auto' || toolChoice == 'required';
      } else if (toolChoice is Map) {
        ok = (toolChoice['type'] ?? '').toString() == 'video_read';
      }
      if (!ok) {
        throw const ResponsesMediaError(
          ResponsesMediaError.toolChoiceConflict,
          'Video input requires the video_read tool.',
        );
      }
    }
    final rawTools = overrides['tools'] is List
        ? overrides['tools'] as List
        : (tools ?? const <Map<String, dynamic>>[]);
    for (final raw in rawTools) {
      if (raw is! Map) continue;
      final type = (raw['type'] ?? '').toString();
      if (type == 'video_read') {
        final execution = (raw['execution'] ?? '').toString();
        if (execution != 'server') {
          throw const ResponsesMediaError(
            ResponsesMediaError.videoToolsConflict,
            'video_read',
          );
        }
        continue;
      }
      if (_allowedHostedVideoServerTools.contains(type)) continue;
      var name = type;
      if (type == 'function') {
        final fn = raw['function'];
        if (fn is Map) {
          name = (fn['name'] ?? 'function').toString();
        } else {
          name = (raw['name'] ?? 'function').toString();
        }
      }
      throw ResponsesMediaError(
        ResponsesMediaError.videoToolsConflict,
        name.isEmpty ? 'function' : name,
      );
    }
    _videoToolsChecked = true;
  }

  File _resolveFile(String path) {
    final fixed = fixPath != null ? fixPath!(path) : path;
    return File(fixed);
  }

  Future<FileStat> _statFile(File file) async {
    final stat = await file.stat();
    if (stat.type != FileSystemEntityType.file || stat.size <= 0) {
      throw FileSystemException(
        'Media attachment is missing or empty.',
        file.path,
      );
    }
    return stat;
  }

  static const Set<String> _allowedHostedVideoServerTools = <String>{
    'video_read',
    'web_search',
    'web_search_preview',
    'file_search',
    'code_interpreter',
    'image_generation',
  };
}

/// Responses audio wire MIME (wav / mp3 / m4a / ogg / webm), or null when
/// the format is not supported by the Responses API.
String? responsesAudioWireMime(String mime) {
  final format = NativeInputParts.audioFormatFor(mime);
  switch (format) {
    case 'wav':
      return 'audio/wav';
    case 'mp3':
      return 'audio/mpeg';
    case 'm4a':
      return 'audio/mp4';
    case 'ogg':
      return 'audio/ogg';
  }
  final base = mime.trim().toLowerCase().split(';').first.trim();
  if (base == 'audio/webm') return 'audio/webm';
  return null;
}

/// Hosted-video upload MIME. Keeps an explicit `video/*` MIME, otherwise
/// infers from the file extension so a legacy `text/plain` attachment still
/// uploads with the right content type.
String responsesVideoWireMime(String mime, String pathOrName) {
  final lower = mime.trim().toLowerCase();
  if (lower.startsWith('video/')) return lower;
  switch (attachmentExtension(pathOrName)) {
    case 'mp4':
    case 'm4v':
      return 'video/mp4';
    case 'mov':
      return 'video/quicktime';
    case 'webm':
      return 'video/webm';
    case 'mkv':
      return 'video/x-matroska';
    case 'avi':
      return 'video/x-msvideo';
    case 'wmv':
      return 'video/x-ms-wmv';
    case 'flv':
      return 'video/x-flv';
    case 'mpeg':
    case 'mpg':
      return 'video/mpeg';
    case '3gp':
    case '3gpp':
      return 'video/3gpp';
    default:
      return 'video/mp4';
  }
}

String _safeUploadDetail(Object error) {
  if (error is ApiHttpException) return 'HTTP ${error.statusCode}';
  if (error is HttpException) return 'HTTP error';
  return error.runtimeType.toString();
}

class _ResponsesFileCacheEntry {
  const _ResponsesFileCacheEntry(this.id, this.expiresAt);

  final String id;
  final DateTime expiresAt;
}

/// OpenAI Files API uploader with a process-wide, credential-free file-id cache.
///
/// Cache key hashes provider id, conversation id, authorization header and
/// the source file identity (path, size, mtime, mime); raw tokens are never
/// stored, only `{id, expires}`. Not persisted, not backed up.
class ResponsesFiles {
  ResponsesFiles({
    required http.Client Function() clientFactory,
    required Map<String, String> headers,
    required this.providerId,
    this.conversationId,
    DateTime Function()? clock,
  }) : _clientFactory = clientFactory,
       _headers = _sanitizeHeaders(headers),
       _clock = clock ?? DateTime.now;

  static final Map<String, _ResponsesFileCacheEntry> _cache =
      <String, _ResponsesFileCacheEntry>{};

  final http.Client Function() _clientFactory;
  final Map<String, String> _headers;
  final String providerId;
  final String? conversationId;
  final DateTime Function() _clock;
  final Set<String> _used = <String>{};

  /// Whether this attempt used at least one file id (cache hit or upload).
  bool get used => _used.isNotEmpty;

  /// File ids used by this attempt (read-only view).
  Set<String> get usedIds => Set<String>.unmodifiable(_used);

  /// Test hook: clear the process-wide cache.
  static void debugClearCache() => _cache.clear();

  /// Test hook: current cache entry count.
  static int get debugCacheSize => _cache.length;

  static Map<String, String> _sanitizeHeaders(Map<String, String> headers) {
    final out = <String, String>{};
    for (final entry in headers.entries) {
      final lower = entry.key.toLowerCase();
      if (lower == 'authorization' ||
          lower == 'openai-project' ||
          lower == 'openai-organization') {
        out[entry.key] = entry.value;
      }
    }
    return Map<String, String>.unmodifiable(out);
  }

  String? _headerValue(String lowerName) {
    for (final entry in _headers.entries) {
      if (entry.key.toLowerCase() == lowerName) return entry.value;
    }
    return null;
  }

  /// Whether [error] references one of this attempt's used file ids, or a
  /// generic `file_not_found` / `file_expired` provider error.
  bool isRejectionError(String error) {
    if (error.contains('file_not_found') || error.contains('file_expired')) {
      return true;
    }
    for (final id in _used) {
      if (id.isNotEmpty && error.contains(id)) return true;
    }
    return false;
  }

  /// Drop cached file ids referenced by a rejected request. Only ids used by
  /// this attempt may be removed.
  void discardRejected(String error) {
    final global =
        error.contains('file_not_found') || error.contains('file_expired');
    final toRemove = <String>{};
    for (final id in _used) {
      if (id.isEmpty) continue;
      if (global || error.contains(id)) toRemove.add(id);
    }
    if (toRemove.isEmpty) return;
    _cache.removeWhere((_, entry) => toRemove.contains(entry.id));
  }

  String _cacheKey(File file, FileStat stat, String mime) {
    final payload = <Object?>[
      providerId,
      conversationId,
      _headerValue('authorization'),
      _headerValue('openai-organization'),
      _headerValue('openai-project'),
      file.path,
      stat.size,
      stat.modified.microsecondsSinceEpoch,
      mime,
    ];
    return sha256.convert(utf8.encode(jsonEncode(payload))).toString();
  }

  void _purgeExpired(DateTime now) {
    _cache.removeWhere((_, entry) => !entry.expiresAt.isAfter(now));
  }

  /// Streams [file] as `multipart/form-data` to the Files API.
  ///
  /// Throws [ApiHttpException] for non-2xx responses (status/headers/body,
  /// bounded to [responsesFilesResponseCapBytes]) and [HttpException] for
  /// malformed / unusable responses.
  Future<String> upload(File file, FileStat stat, String mime) async {
    final now = _clock();
    _purgeExpired(now);
    final hasConversation = (conversationId ?? '').trim().isNotEmpty;
    final key = _cacheKey(file, stat, mime);
    if (hasConversation) {
      final hit = _cache[key];
      if (hit != null && hit.expiresAt.isAfter(now)) {
        _used.add(hit.id);
        return hit.id;
      }
      if (hit != null) _cache.remove(key);
    }

    final request = http.MultipartRequest(
      'POST',
      Uri.parse('https://api.openai.com/v1/files'),
    );
    request.followRedirects = false;
    request.headers.addAll(_headers);
    request.fields['purpose'] = 'user_data';
    request.fields['expires_after[anchor]'] = 'created_at';
    request.fields['expires_after[seconds]'] = '3600';
    MediaType contentType;
    try {
      contentType = MediaType.parse(mime);
    } catch (_) {
      contentType = MediaType('application', 'octet-stream');
    }
    request.files.add(
      http.MultipartFile(
        'file',
        file.openRead(0, stat.size),
        stat.size,
        filename: p.basename(file.path),
        contentType: contentType,
      ),
    );

    final client = _clientFactory();
    try {
      final streamed = await client.send(request);
      final bytes = await _readBounded(
        streamed.stream,
        responsesFilesResponseCapBytes,
      );
      if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
        final body = utf8.decode(bytes, allowMalformed: true);
        throw ApiHttpException(
          streamed.statusCode,
          body,
          headers: streamed.headers,
        );
      }
      Map<String, dynamic> decoded;
      try {
        final parsed = jsonDecode(utf8.decode(bytes, allowMalformed: true));
        if (parsed is! Map) throw const FormatException('not an object');
        decoded = parsed.cast<String, dynamic>();
      } catch (_) {
        throw const HttpException('Invalid OpenAI file upload response.');
      }
      final id = (decoded['id'] ?? '').toString().trim();
      final status = (decoded['status'] ?? '').toString().trim().toLowerCase();
      if (id.isEmpty || status == 'error') {
        throw const HttpException('OpenAI did not return a usable file ID.');
      }
      _used.add(id);
      if (hasConversation) {
        final storedAt = _clock();
        final rawExpires = decoded['expires_at'];
        final expiresSeconds = rawExpires is num
            ? rawExpires.toInt()
            : int.tryParse('${rawExpires ?? ''}');
        final expiresAt = (expiresSeconds != null && expiresSeconds > 0)
            ? DateTime.fromMillisecondsSinceEpoch(
                expiresSeconds * 1000,
                isUtc: true,
              ).subtract(_responsesFilesExpiryLeeway)
            : storedAt
                  .add(responsesFilesTtl)
                  .subtract(_responsesFilesExpiryLeeway);
        if (_cache.length >= responsesFilesCacheMaxEntries &&
            !_cache.containsKey(key)) {
          _cache.remove(_cache.keys.first);
        }
        _cache[key] = _ResponsesFileCacheEntry(id, expiresAt);
      }
      return id;
    } finally {
      try {
        client.close();
      } catch (_) {}
    }
  }

  static Future<List<int>> _readBounded(
    Stream<List<int>> stream,
    int maxBytes,
  ) async {
    final builder = BytesBuilder(copy: false);
    await for (final chunk in stream) {
      if (builder.length + chunk.length > maxBytes) {
        throw const HttpException('OpenAI file upload response is too large.');
      }
      builder.add(chunk);
    }
    return builder.takeBytes();
  }
}
