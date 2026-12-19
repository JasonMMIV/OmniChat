// Responses media support matrix, media input builder and Files API uploader
// (OmniChat plan §5.2 / §5.8.1). Pure Dart over temp files and fake HTTP.

import 'dart:convert';
import 'dart:io';

import 'package:OmniChat/core/models/provider_oauth.dart';
import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/api/inline_media_budget.dart';
import 'package:OmniChat/core/services/api/responses_media.dart';
import 'package:OmniChat/core/services/api/responses_media_support.dart';
import 'package:OmniChat/core/services/api/stream_retry_policy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

class _FakeClient extends http.BaseClient {
  _FakeClient(this.handler);

  final Future<http.StreamedResponse> Function(http.BaseRequest request)
  handler;
  int sends = 0;
  int closes = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    sends++;
    return handler(request);
  }

  @override
  void close() {
    closes++;
  }
}

http.StreamedResponse _jsonResponse(int status, Object body) =>
    http.StreamedResponse(
      Stream<List<int>>.value(
        utf8.encode(body is String ? body : jsonEncode(body)),
      ),
      status,
      headers: const {'content-type': 'application/json'},
    );

ProviderConfig _officialConfig({
  String baseUrl = 'https://api.openai.com/v1',
  bool useResponses = true,
}) => ProviderConfig(
  id: 'openai',
  enabled: true,
  name: 'openai',
  apiKey: 'sk-test',
  baseUrl: baseUrl,
  providerType: ProviderKind.openai,
  useResponseApi: useResponses,
  models: const ['gpt-6.3-astra'],
);

ProviderConfig _oauthConfig(OAuthProvider provider) => ProviderConfig(
  id: provider.wireName,
  enabled: true,
  name: provider.wireName,
  apiKey: '',
  baseUrl: provider.defaultBaseUrl,
  providerType: provider == OAuthProvider.claude
      ? ProviderKind.claude
      : ProviderKind.openai,
  useResponseApi:
      provider == OAuthProvider.chatgpt || provider == OAuthProvider.grok,
  oauthProvider: provider,
  oauthCredentials: const <String, dynamic>{},
  models: const ['gpt-6.3-astra'],
);

void main() {
  setUp(ResponsesFiles.debugClearCache);

  group('ResponsesMediaSupport', () {
    const astra = 'gpt-6.3-astra';

    test('requires Responses + Astra', () {
      expect(
        ResponsesMediaSupport.resolve(
          _officialConfig(useResponses: false),
          astra,
        ),
        ResponsesMediaSupport.none,
      );
      expect(
        ResponsesMediaSupport.resolve(_officialConfig(), 'gpt-5.2'),
        ResponsesMediaSupport.none,
      );
      expect(ResponsesMediaSupport.isAstra('gpt-6.3-astra-2026-01-15'), isTrue);
      expect(ResponsesMediaSupport.isAstra('gpt-6.3-astra-preview'), isFalse);
    });

    test('official OpenAI API key gets audio and hosted video', () {
      expect(
        ResponsesMediaSupport.resolve(_officialConfig(), astra),
        ResponsesMediaSupport.audioAndVideo,
      );
      expect(
        ResponsesMediaSupport.resolve(
          _officialConfig(baseUrl: 'https://api.openai.com/v1/'),
          'gpt-6.3-astra-2026-01-15',
        ),
        ResponsesMediaSupport.audioAndVideo,
      );
      expect(
        ResponsesMediaSupport.resolve(
          _officialConfig(baseUrl: 'https://API.OPENAI.COM/v1'),
          astra,
        ),
        ResponsesMediaSupport.audioAndVideo,
      );
    });

    test('ChatGPT OAuth gets audio only', () {
      expect(
        ResponsesMediaSupport.resolve(
          _oauthConfig(OAuthProvider.chatgpt),
          astra,
        ),
        ResponsesMediaSupport.audio,
      );
    });

    test('other OAuth providers and relays get none', () {
      for (final provider in [
        OAuthProvider.grok,
        OAuthProvider.kimi,
        OAuthProvider.claude,
      ]) {
        expect(
          ResponsesMediaSupport.resolve(_oauthConfig(provider), astra),
          ResponsesMediaSupport.none,
          reason: provider.name,
        );
      }
      expect(
        ResponsesMediaSupport.resolve(
          _officialConfig(baseUrl: 'https://relay.example/v1'),
          astra,
        ),
        ResponsesMediaSupport.none,
      );
    });

    test('exact official URL gate rejects every variation', () {
      for (final url in <String>[
        'http://api.openai.com/v1',
        'https://api.openai.com/v1?x=1',
        'https://api.openai.com/v2',
        'https://api.openai.com',
        'https://user@api.openai.com/v1',
        'https://api.openai.com/v1#fragment',
        'https://api.openai.com:444/v1',
        'https://api.openai.com/v1beta',
      ]) {
        expect(
          ResponsesMediaSupport.resolve(_officialConfig(baseUrl: url), astra),
          ResponsesMediaSupport.none,
          reason: url,
        );
      }
    });
  });

  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('responses_media_test_');
  });

  tearDown(() async {
    try {
      await temp.delete(recursive: true);
    } catch (_) {}
  });

  Future<File> makeFile(String name, List<int> bytes) async {
    final file = File('${temp.path}/$name');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  Future<File> makeSparse(String name, int size) async {
    final file = File('${temp.path}/$name');
    final raf = await file.open(mode: FileMode.write);
    await raf.truncate(size);
    await raf.close();
    return file;
  }

  ResponsesFiles filesWith(
    http.Client Function() factory, {
    Map<String, String> headers = const {'Authorization': 'Bearer sk-test'},
    String providerId = 'openai',
    String? conversationId = 'conv_1',
    DateTime Function()? clock,
  }) => ResponsesFiles(
    clientFactory: factory,
    headers: headers,
    providerId: providerId,
    conversationId: conversationId,
    clock: clock,
  );

  group('ResponsesMediaInput audio', () {
    test('normalizes accepted MIME types in data URIs', () async {
      const cases = <String, String>{
        'audio/x-wav': 'audio/wav',
        'audio/wav': 'audio/wav',
        'audio/mp3': 'audio/mpeg',
        'audio/mpeg': 'audio/mpeg',
        'audio/m4a': 'audio/mp4',
        'audio/x-m4a': 'audio/mp4',
        'audio/ogg': 'audio/ogg',
        'audio/webm': 'audio/webm',
      };
      for (final entry in cases.entries) {
        final media = ResponsesMediaInput();
        final part = await media.build(
          support: ResponsesMediaSupport.audio,
          upstreamId: 'gpt-6.3-astra',
          uri: 'data:${entry.key};base64,AAAA',
          mime: entry.key,
          video: false,
        );
        expect(part, <String, dynamic>{
          'type': 'input_audio',
          'audio_url': 'data:${entry.value};base64,AAAA',
        }, reason: entry.key);
        expect(media.hasInlineMedia, isTrue);
      }
    });

    test('rejects unsupported audio formats', () async {
      final media = ResponsesMediaInput();
      await expectLater(
        media.build(
          support: ResponsesMediaSupport.audio,
          upstreamId: 'gpt-6.3-astra',
          uri: 'data:audio/flac;base64,AAAA',
          mime: 'audio/flac',
          video: false,
        ),
        throwsA(
          isA<ResponsesMediaError>().having(
            (e) => e.code,
            'code',
            ResponsesMediaError.unsupportedAudioFormat,
          ),
        ),
      );
    });

    test('rejects malformed data URIs with FormatException', () async {
      final media = ResponsesMediaInput();
      await expectLater(
        media.build(
          support: ResponsesMediaSupport.audio,
          upstreamId: 'gpt-6.3-astra',
          uri: 'data:audio/wav,not-base64',
          mime: 'audio/wav',
          video: false,
        ),
        throwsFormatException,
      );
      await expectLater(
        media.build(
          support: ResponsesMediaSupport.audio,
          upstreamId: 'gpt-6.3-astra',
          uri: 'data:audio/wav;base64,',
          mime: 'audio/wav',
          video: false,
        ),
        throwsFormatException,
      );
    });

    test('local small file inlines the exact base64 payload', () async {
      final bytes = <int>[1, 2, 3, 4, 5];
      final file = await makeFile('small.wav', bytes);
      final media = ResponsesMediaInput();
      final part = await media.build(
        support: ResponsesMediaSupport.audioAndVideo,
        upstreamId: 'gpt-6.3-astra',
        uri: file.path,
        mime: 'audio/wav',
        video: false,
      );
      expect(part['type'], 'input_audio');
      expect(part['audio_url'], 'data:audio/wav;base64,${base64Encode(bytes)}');
      expect(media.hasInlineMedia, isTrue);
    });

    test('rejects audio over 100 MiB before reading', () async {
      final file = await makeSparse('huge.wav', responsesAudioMaxBytes + 1);
      final media = ResponsesMediaInput();
      await expectLater(
        media.build(
          support: ResponsesMediaSupport.audio,
          upstreamId: 'gpt-6.3-astra',
          uri: file.path,
          mime: 'audio/wav',
          video: false,
        ),
        throwsA(
          isA<ResponsesMediaError>().having(
            (e) => e.code,
            'code',
            ResponsesMediaError.audioTooLarge,
          ),
        ),
      );
    });

    test(
      'official path uploads when inline total would exceed 4 MiB',
      () async {
        final bytes = List<int>.filled(3200000, 7);
        final file = await makeFile('large.wav', bytes);
        http.MultipartRequest? captured;
        final client = _FakeClient((request) async {
          captured = request as http.MultipartRequest;
          return _jsonResponse(200, {
            'id': 'file_audio_1',
            'status': 'processed',
          });
        });
        final files = filesWith(() => client);
        final media = ResponsesMediaInput(files: files);
        final part = await media.build(
          support: ResponsesMediaSupport.audioAndVideo,
          upstreamId: 'gpt-6.3-astra',
          uri: file.path,
          mime: 'audio/wav',
          video: false,
        );
        expect(part, <String, dynamic>{
          'type': 'input_audio',
          'file_id': 'file_audio_1',
        });
        expect(client.sends, 1);
        expect(media.hasInlineMedia, isFalse);
        expect(captured, isNotNull);
        expect(captured!.fields['purpose'], 'user_data');
        expect(captured!.fields['expires_after[anchor]'], 'created_at');
        expect(captured!.fields['expires_after[seconds]'], '3600');
        expect(captured!.files.single.filename, 'large.wav');
        expect(captured!.files.single.contentType.mimeType, 'audio/wav');
      },
    );

    test('OAuth inline path never uploads over 4 MiB', () async {
      final file = await makeFile('large.wav', List<int>.filled(3200000, 8));
      final client = _FakeClient(
        (request) async => _jsonResponse(200, {'id': 'unexpected'}),
      );
      final files = filesWith(() => client);
      final media = ResponsesMediaInput(files: files);
      final part = await media.build(
        support: ResponsesMediaSupport.audio,
        upstreamId: 'gpt-6.3-astra',
        uri: file.path,
        mime: 'audio/wav',
        video: false,
      );
      expect(part['type'], 'input_audio');
      expect(part['audio_url'], startsWith('data:audio/wav;base64,'));
      expect(client.sends, 0);
    });

    test(
      'inline audio over 24 MiB encoded rejects inline_audio_too_large',
      () async {
        final payload = 'A' * (inlineAudioBudgetBytes + 1);
        final media = ResponsesMediaInput();
        await expectLater(
          media.build(
            support: ResponsesMediaSupport.audio,
            upstreamId: 'gpt-6.3-astra',
            uri: 'data:audio/wav;base64,$payload',
            mime: 'audio/wav',
            video: false,
          ),
          throwsA(
            isA<ResponsesMediaError>().having(
              (e) => e.code,
              'code',
              ResponsesMediaError.inlineAudioTooLarge,
            ),
          ),
        );
      },
    );

    test('unsupported connection rejects audio', () async {
      final media = ResponsesMediaInput();
      await expectLater(
        media.build(
          support: ResponsesMediaSupport.none,
          upstreamId: 'gpt-6.3-astra',
          uri: 'data:audio/wav;base64,AAAA',
          mime: 'audio/wav',
          video: false,
        ),
        throwsA(
          isA<ResponsesMediaError>().having(
            (e) => e.code,
            'code',
            ResponsesMediaError.unsupportedAudioConnection,
          ),
        ),
      );
    });
  });

  group('ResponsesMediaInput video', () {
    test('rejects data URI and remote URL', () async {
      final media = ResponsesMediaInput();
      for (final uri in <String>[
        'data:video/mp4;base64,AAAA',
        'https://example.com/clip.mp4',
        'http://example.com/clip.mp4',
      ]) {
        await expectLater(
          media.build(
            support: ResponsesMediaSupport.audioAndVideo,
            upstreamId: 'gpt-6.3-astra',
            uri: uri,
            mime: 'video/mp4',
            video: true,
          ),
          throwsA(
            isA<ResponsesMediaError>().having(
              (e) => e.code,
              'code',
              ResponsesMediaError.unsupportedVideoConnection,
            ),
          ),
          reason: uri,
        );
      }
    });

    test(
      'ChatGPT OAuth rejects video with video_requires_openai_key',
      () async {
        final file = await makeFile('clip.mp4', [1, 2, 3, 4]);
        final media = ResponsesMediaInput();
        await expectLater(
          media.build(
            support: ResponsesMediaSupport.audio,
            upstreamId: 'gpt-6.3-astra',
            uri: file.path,
            mime: 'video/mp4',
            video: true,
          ),
          throwsA(
            isA<ResponsesMediaError>().having(
              (e) => e.code,
              'code',
              ResponsesMediaError.videoRequiresOpenAiKey,
            ),
          ),
        );
      },
    );

    test('missing and empty files throw FileSystemException', () async {
      final files = filesWith(
        () =>
            _FakeClient((request) async => _jsonResponse(200, {'id': 'nope'})),
      );
      final missing = File('${temp.path}/missing.mp4');
      await expectLater(
        ResponsesMediaInput(files: files).build(
          support: ResponsesMediaSupport.audioAndVideo,
          upstreamId: 'gpt-6.3-astra',
          uri: missing.path,
          mime: 'video/mp4',
          video: true,
        ),
        throwsA(isA<FileSystemException>()),
      );
      final empty = await makeFile('empty.mp4', const <int>[]);
      await expectLater(
        ResponsesMediaInput(files: files).build(
          support: ResponsesMediaSupport.audioAndVideo,
          upstreamId: 'gpt-6.3-astra',
          uri: empty.path,
          mime: 'video/mp4',
          video: true,
        ),
        throwsA(isA<FileSystemException>()),
      );
    });

    test('rejects video over 512 MiB before uploading', () async {
      final file = await makeSparse('huge.mp4', responsesVideoMaxBytes + 1);
      final client = _FakeClient(
        (request) async => _jsonResponse(200, {'id': 'unexpected'}),
      );
      final media = ResponsesMediaInput(files: filesWith(() => client));
      await expectLater(
        media.build(
          support: ResponsesMediaSupport.audioAndVideo,
          upstreamId: 'gpt-6.3-astra',
          uri: file.path,
          mime: 'video/mp4',
          video: true,
        ),
        throwsA(
          isA<ResponsesMediaError>().having(
            (e) => e.code,
            'code',
            ResponsesMediaError.videoTooLarge,
          ),
        ),
      );
      expect(client.sends, 0);
      expect(media.hasVideo, isFalse);
    });

    test('uploads via Files API and returns input_video_reference', () async {
      final file = await makeFile('clip.mp4', [1, 2, 3, 4]);
      http.MultipartRequest? captured;
      final client = _FakeClient((request) async {
        captured = request as http.MultipartRequest;
        return _jsonResponse(200, {
          'id': 'file_video_1',
          'status': 'processed',
        });
      });
      final files = filesWith(
        () => client,
        headers: const {
          'Authorization': 'Bearer sk-test',
          'OpenAI-Project': 'proj_1',
          'OpenAI-Organization': 'org_1',
          'x-api-key': 'drop-me',
          'X-Custom': 'drop-me',
        },
      );
      final media = ResponsesMediaInput(files: files);
      final part = await media.build(
        support: ResponsesMediaSupport.audioAndVideo,
        upstreamId: 'gpt-6.3-astra',
        uri: file.path,
        // Legacy generic MIME still uploads with the right video content type.
        mime: 'text/plain',
        video: true,
      );
      expect(part, <String, dynamic>{
        'type': 'input_video_reference',
        'execution': 'server',
        'file_id': 'file_video_1',
      });
      expect(media.hasVideo, isTrue);
      expect(client.sends, 1);
      expect(client.closes, 1);
      expect(captured, isNotNull);
      expect(captured!.followRedirects, isFalse);
      expect(
        captured!.headers.keys.map((k) => k.toLowerCase()).toSet(),
        <String>{'authorization', 'openai-project', 'openai-organization'},
      );
      expect(captured!.headers['Authorization'], 'Bearer sk-test');
      expect(captured!.fields['purpose'], 'user_data');
      expect(captured!.fields['expires_after[anchor]'], 'created_at');
      expect(captured!.fields['expires_after[seconds]'], '3600');
      expect(captured!.files.single.filename, 'clip.mp4');
      expect(captured!.files.single.contentType.mimeType, 'video/mp4');
    });

    test('missing Files uploader rejects with files_upload_failed', () async {
      final file = await makeFile('clip.mp4', [1, 2, 3, 4]);
      final media = ResponsesMediaInput();
      await expectLater(
        media.build(
          support: ResponsesMediaSupport.audioAndVideo,
          upstreamId: 'gpt-6.3-astra',
          uri: file.path,
          mime: 'video/mp4',
          video: true,
        ),
        throwsA(
          isA<ResponsesMediaError>().having(
            (e) => e.code,
            'code',
            ResponsesMediaError.filesUploadFailed,
          ),
        ),
      );
    });
  });

  group('video tool conflicts and restoreVideoTool', () {
    test('client function tools conflict before any upload', () async {
      final file = await makeFile('clip.mp4', [1, 2, 3, 4]);
      final client = _FakeClient(
        (request) async => _jsonResponse(200, {'id': 'unexpected'}),
      );
      final media = ResponsesMediaInput(
        files: filesWith(() => client),
        tools: const [
          {
            'type': 'function',
            'name': 'file_read',
            'parameters': {'type': 'object'},
          },
        ],
      );
      await expectLater(
        media.build(
          support: ResponsesMediaSupport.audioAndVideo,
          upstreamId: 'gpt-6.3-astra',
          uri: file.path,
          mime: 'video/mp4',
          video: true,
        ),
        throwsA(
          isA<ResponsesMediaError>()
              .having(
                (e) => e.code,
                'code',
                ResponsesMediaError.videoToolsConflict,
              )
              .having((e) => e.detail, 'detail', 'file_read'),
        ),
      );
      expect(client.sends, 0);
    });

    test('chat-style nested function tools conflict with their name', () async {
      final file = await makeFile('clip.mp4', [1, 2, 3, 4]);
      final media = ResponsesMediaInput(
        files: filesWith(
          () => _FakeClient(
            (request) async => _jsonResponse(200, {'id': 'unexpected'}),
          ),
        ),
        overrides: const {
          'tools': [
            {
              'type': 'function',
              'function': {'name': 'mcp_search'},
            },
          ],
        },
      );
      await expectLater(
        media.build(
          support: ResponsesMediaSupport.audioAndVideo,
          upstreamId: 'gpt-6.3-astra',
          uri: file.path,
          mime: 'video/mp4',
          video: true,
        ),
        throwsA(
          isA<ResponsesMediaError>()
              .having(
                (e) => e.code,
                'code',
                ResponsesMediaError.videoToolsConflict,
              )
              .having((e) => e.detail, 'detail', 'mcp_search'),
        ),
      );
    });

    test('allowed hosted server tools pass the preflight', () async {
      final file = await makeFile('clip.mp4', [1, 2, 3, 4]);
      final client = _FakeClient(
        (request) async => _jsonResponse(200, {'id': 'file_ok'}),
      );
      final media = ResponsesMediaInput(
        files: filesWith(() => client),
        tools: const [
          {'type': 'web_search'},
          {'type': 'web_search_preview'},
          {'type': 'file_search'},
          {'type': 'code_interpreter'},
          {'type': 'image_generation'},
          {'type': 'video_read', 'execution': 'server'},
        ],
      );
      final part = await media.build(
        support: ResponsesMediaSupport.audioAndVideo,
        upstreamId: 'gpt-6.3-astra',
        uri: file.path,
        mime: 'video/mp4',
        video: true,
      );
      expect(part['file_id'], 'file_ok');
      expect(client.sends, 1);
    });

    test('non-server video_read conflicts', () async {
      final file = await makeFile('clip.mp4', [1, 2, 3, 4]);
      for (final tool in <Map<String, dynamic>>[
        {'type': 'video_read'},
        {'type': 'video_read', 'execution': 'client'},
      ]) {
        final media = ResponsesMediaInput(
          files: filesWith(
            () => _FakeClient(
              (request) async => _jsonResponse(200, {'id': 'unexpected'}),
            ),
          ),
          tools: [tool],
        );
        await expectLater(
          media.build(
            support: ResponsesMediaSupport.audioAndVideo,
            upstreamId: 'gpt-6.3-astra',
            uri: file.path,
            mime: 'video/mp4',
            video: true,
          ),
          throwsA(
            isA<ResponsesMediaError>().having(
              (e) => e.code,
              'code',
              ResponsesMediaError.videoToolsConflict,
            ),
          ),
        );
      }
    });

    test('tool_choice only allows auto/required/video_read', () async {
      final file = await makeFile('clip.mp4', [1, 2, 3, 4]);
      for (final bad in <Object>[
        'none',
        <String, dynamic>{'type': 'file_search'},
        123,
      ]) {
        final media = ResponsesMediaInput(
          overrides: <String, dynamic>{'tool_choice': bad},
        );
        await expectLater(
          media.build(
            support: ResponsesMediaSupport.audioAndVideo,
            upstreamId: 'gpt-6.3-astra',
            uri: file.path,
            mime: 'video/mp4',
            video: true,
          ),
          throwsA(
            isA<ResponsesMediaError>().having(
              (e) => e.code,
              'code',
              ResponsesMediaError.toolChoiceConflict,
            ),
          ),
          reason: '$bad',
        );
      }
      for (final ok in <Object>[
        'auto',
        'required',
        <String, dynamic>{'type': 'video_read'},
      ]) {
        final client = _FakeClient(
          (request) async => _jsonResponse(200, {'id': 'file_ok'}),
        );
        final media = ResponsesMediaInput(
          files: filesWith(() => client),
          overrides: <String, dynamic>{'tool_choice': ok},
        );
        final part = await media.build(
          support: ResponsesMediaSupport.audioAndVideo,
          upstreamId: 'gpt-6.3-astra',
          uri: file.path,
          mime: 'video/mp4',
          video: true,
        );
        expect(part['file_id'], 'file_ok', reason: '$ok');
      }
    });

    test('conversation override rejects video', () async {
      final file = await makeFile('clip.mp4', [1, 2, 3, 4]);
      final media = ResponsesMediaInput(
        overrides: const {'conversation': 'conv_1'},
      );
      await expectLater(
        media.build(
          support: ResponsesMediaSupport.audioAndVideo,
          upstreamId: 'gpt-6.3-astra',
          uri: file.path,
          mime: 'video/mp4',
          video: true,
        ),
        throwsA(
          isA<ResponsesMediaError>().having(
            (e) => e.code,
            'code',
            ResponsesMediaError.conversationUnsupported,
          ),
        ),
      );
    });

    test(
      'restoreVideoTool dedups and restores when override replaces tools',
      () async {
        final file = await makeFile('clip.mp4', [1, 2, 3, 4]);
        final client = _FakeClient(
          (request) async => _jsonResponse(200, {'id': 'file_ok'}),
        );
        final media = ResponsesMediaInput(
          files: filesWith(() => client),
          overrides: const {
            'tools': [
              {'type': 'web_search'},
            ],
          },
        );
        await media.build(
          support: ResponsesMediaSupport.audioAndVideo,
          upstreamId: 'gpt-6.3-astra',
          uri: file.path,
          mime: 'video/mp4',
          video: true,
        );
        final body = <String, dynamic>{
          'tools': <dynamic>[
            <String, dynamic>{'type': 'web_search'},
            <String, dynamic>{'type': 'video_read', 'execution': 'client'},
          ],
        };
        media.restoreVideoTool(body);
        final tools = (body['tools'] as List).cast<Map<String, dynamic>>();
        expect(tools, hasLength(2));
        expect(tools[0]['type'], 'web_search');
        expect(tools[1], responsesVideoTool);

        final nonList = <String, dynamic>{'tools': 'oops'};
        media.restoreVideoTool(nonList);
        expect(nonList['tools'], <dynamic>[responsesVideoTool]);
      },
    );

    test(
      'restoreVideoTool is a no-op without tools override or video',
      () async {
        final noOverride = ResponsesMediaInput();
        final body = <String, dynamic>{'tools': <dynamic>[]};
        noOverride.restoreVideoTool(body);
        expect(body['tools'], isEmpty);

        final file = await makeFile('clip.mp4', [1, 2, 3, 4]);
        final media = ResponsesMediaInput(
          files: filesWith(
            () => _FakeClient(
              (request) async => _jsonResponse(200, {'id': 'file_ok'}),
            ),
          ),
          overrides: const {
            'tools': [
              {'type': 'web_search'},
            ],
          },
        );
        // No video built yet: hasVideo is false.
        final before = <String, dynamic>{
          'tools': <dynamic>[
            <String, dynamic>{'type': 'web_search'},
          ],
        };
        media.restoreVideoTool(before);
        expect((before['tools'] as List), hasLength(1));
        expect(file.existsSync(), isTrue);
      },
    );
  });

  group('overrides and validateLatest', () {
    test('custom input/model overrides conflict with media', () async {
      final file = await makeFile('a.wav', [1, 2, 3]);
      for (final overrides in <Map<String, dynamic>>[
        {'input': <dynamic>[]},
        {'model': 'gpt-6.3-astra-2026-01-15'},
      ]) {
        final media = ResponsesMediaInput(overrides: overrides);
        await expectLater(
          media.build(
            support: ResponsesMediaSupport.audioAndVideo,
            upstreamId: 'gpt-6.3-astra',
            uri: file.path,
            mime: 'audio/wav',
            video: false,
          ),
          throwsA(
            isA<ResponsesMediaError>().having(
              (e) => e.code,
              'code',
              ResponsesMediaError.customOverrideConflict,
            ),
          ),
        );
      }
      final sameModel = ResponsesMediaInput(
        overrides: const {'model': 'gpt-6.3-astra'},
      );
      final part = await sameModel.build(
        support: ResponsesMediaSupport.audioAndVideo,
        upstreamId: 'gpt-6.3-astra',
        uri: file.path,
        mime: 'audio/wav',
        video: false,
      );
      expect(part['type'], 'input_audio');
    });

    test('validateLatest checks only the latest turn media kinds', () {
      expect(
        () => ResponsesMediaInput.validateLatest(
          support: ResponsesMediaSupport.none,
          hasAudio: true,
          hasVideo: false,
        ),
        throwsA(
          isA<ResponsesMediaError>().having(
            (e) => e.code,
            'code',
            ResponsesMediaError.unsupportedAudioConnection,
          ),
        ),
      );
      expect(
        () => ResponsesMediaInput.validateLatest(
          support: ResponsesMediaSupport.audio,
          hasAudio: false,
          hasVideo: true,
        ),
        throwsA(
          isA<ResponsesMediaError>().having(
            (e) => e.code,
            'code',
            ResponsesMediaError.videoRequiresOpenAiKey,
          ),
        ),
      );
      expect(
        () => ResponsesMediaInput.validateLatest(
          support: ResponsesMediaSupport.none,
          hasAudio: false,
          hasVideo: true,
        ),
        throwsA(
          isA<ResponsesMediaError>().having(
            (e) => e.code,
            'code',
            ResponsesMediaError.unsupportedVideoConnection,
          ),
        ),
      );
      ResponsesMediaInput.validateLatest(
        support: ResponsesMediaSupport.audio,
        hasAudio: true,
        hasVideo: false,
      );
      ResponsesMediaInput.validateLatest(
        support: ResponsesMediaSupport.audioAndVideo,
        hasAudio: true,
        hasVideo: true,
      );
    });

    test('forCompaction returns the compaction placeholder', () async {
      final media = ResponsesMediaInput.forCompaction();
      final part = await media.build(
        support: ResponsesMediaSupport.none,
        upstreamId: 'gpt-6.3-astra',
        uri: 'missing.wav',
        mime: 'audio/wav',
        video: false,
      );
      expect(part, <String, dynamic>{
        'type': 'input_text',
        'text': '[Audio/Video attachment omitted during context compaction.]',
      });
    });
  });

  group('ResponsesFiles', () {
    Future<FileStat> statOf(File file) => file.stat();

    test('uploads multipart fields and caches by full scope', () async {
      final file = await makeFile('clip.mp4', [1, 2, 3, 4]);
      final stat = await statOf(file);
      var nextId = 0;
      final client = _FakeClient(
        (request) async => _jsonResponse(200, {
          'id': 'file_${++nextId}',
          'status': 'processed',
        }),
      );
      final files = filesWith(() => client);
      final first = await files.upload(file, stat, 'video/mp4');
      final second = await files.upload(file, stat, 'video/mp4');
      expect(first, 'file_1');
      expect(second, 'file_1');
      expect(client.sends, 1);

      // Different conversation id misses the cache.
      final otherConversation = filesWith(
        () => client,
        conversationId: 'conv_2',
      );
      final id2 = await otherConversation.upload(file, stat, 'video/mp4');
      expect(id2, 'file_2');
      expect(client.sends, 2);

      // Different authorization misses the cache.
      final otherAuth = filesWith(
        () => client,
        headers: const {'Authorization': 'Bearer other'},
      );
      final id3 = await otherAuth.upload(file, stat, 'video/mp4');
      expect(id3, 'file_3');
      expect(client.sends, 3);

      // Different mime misses the cache.
      final id4 = await filesWith(() => client)
          .upload(file, stat, 'video/webm');
      expect(id4, 'file_4');
      expect(client.sends, 4);

      // Different path misses the cache.
      final otherPath = await makeFile('clip2.mp4', [1, 2, 3, 4]);
      final id5 = await filesWith(() => client)
          .upload(otherPath, await statOf(otherPath), 'video/mp4');
      expect(id5, 'file_5');
      expect(client.sends, 5);
    });

    test('no cache without conversation id', () async {
      final file = await makeFile('clip.mp4', [1, 2, 3, 4]);
      final stat = await statOf(file);
      var nextId = 0;
      final client = _FakeClient(
        (request) async =>
            _jsonResponse(200, {'id': 'file_${++nextId}', 'status': 'done'}),
      );
      final files = filesWith(() => client, conversationId: null);
      expect(await files.upload(file, stat, 'video/mp4'), 'file_1');
      expect(await files.upload(file, stat, 'video/mp4'), 'file_2');
      expect(client.sends, 2);
      expect(ResponsesFiles.debugCacheSize, 0);
    });

    test('TTL expires after 59 minutes (provider expires_at wins)', () async {
      final file = await makeFile('clip.mp4', [1, 2, 3, 4]);
      final stat = await statOf(file);
      var now = DateTime.utc(2026, 1, 1, 12);
      var nextId = 0;
      final client = _FakeClient(
        (request) async =>
            _jsonResponse(200, {'id': 'file_${++nextId}', 'status': 'done'}),
      );
      ResponsesFiles make() => filesWith(() => client, clock: () => now);

      expect(await make().upload(file, stat, 'video/mp4'), 'file_1');
      now = now.add(const Duration(minutes: 30));
      expect(await make().upload(file, stat, 'video/mp4'), 'file_1');
      expect(client.sends, 1);
      now = now.add(const Duration(minutes: 30));
      expect(await make().upload(file, stat, 'video/mp4'), 'file_2');
      expect(client.sends, 2);

      // Provider expires_at = now + 120s -> cache dies after 60s.
      ResponsesFiles.debugClearCache();
      final expiring = _FakeClient(
        (request) async => _jsonResponse(200, {
          'id': 'file_exp',
          'status': 'processed',
          'expires_at':
              now.add(const Duration(seconds: 120)).millisecondsSinceEpoch ~/
              1000,
        }),
      );
      ResponsesFiles makeExpiring() =>
          filesWith(() => expiring, clock: () => now);
      expect(await makeExpiring().upload(file, stat, 'video/mp4'), 'file_exp');
      now = now.add(const Duration(seconds: 30));
      expect(await makeExpiring().upload(file, stat, 'video/mp4'), 'file_exp');
      expect(expiring.sends, 1);
      now = now.add(const Duration(seconds: 31));
      expect(await makeExpiring().upload(file, stat, 'video/mp4'), 'file_exp');
      expect(expiring.sends, 2);
    });

    test('FIFO eviction caps the cache at 128 entries', () async {
      final file = await makeFile('clip.mp4', [1, 2, 3, 4]);
      final stat = await statOf(file);
      var nextId = 0;
      final client = _FakeClient(
        (request) async =>
            _jsonResponse(200, {'id': 'file_${++nextId}', 'status': 'done'}),
      );
      for (var i = 0; i < responsesFilesCacheMaxEntries + 1; i++) {
        await filesWith(
          () => client,
          conversationId: 'conv_$i',
        ).upload(file, stat, 'video/mp4');
      }
      expect(client.sends, responsesFilesCacheMaxEntries + 1);
      expect(ResponsesFiles.debugCacheSize, responsesFilesCacheMaxEntries);
    });

    test('discardRejected only removes ids used by this attempt', () async {
      final file = await makeFile('clip.mp4', [1, 2, 3, 4]);
      final stat = await statOf(file);
      var nextId = 0;
      final client = _FakeClient(
        (request) async =>
            _jsonResponse(200, {'id': 'file_${++nextId}', 'status': 'done'}),
      );
      final files = filesWith(() => client);
      final id = await files.upload(file, stat, 'video/mp4');
      expect(id, 'file_1');
      expect(ResponsesFiles.debugCacheSize, 1);

      // Unused instance cannot remove the cached id.
      final unused = filesWith(() => client);
      expect(unused.isRejectionError('file_expired'), isTrue);
      unused.discardRejected('file_not_found');
      expect(ResponsesFiles.debugCacheSize, 1);

      files.discardRejected('some unrelated validation error');
      expect(ResponsesFiles.debugCacheSize, 1);

      files.discardRejected(
        '{"error":{"code":"file_expired","message":"$id"}}',
      );
      expect(ResponsesFiles.debugCacheSize, 0);

      final next = await filesWith(() => client)
          .upload(file, stat, 'video/mp4');
      expect(next, 'file_2');
    });

    test('isRejectionError matches file errors or any used id', () async {
      final file = await makeFile('clip.mp4', [1, 2, 3, 4]);
      final stat = await statOf(file);
      final client = _FakeClient(
        (request) async =>
            _jsonResponse(200, {'id': 'file_abc', 'status': 'done'}),
      );
      final files = filesWith(() => client);
      expect(files.used, isFalse);
      expect(files.isRejectionError('file_abc'), isFalse);
      await files.upload(file, stat, 'video/mp4');
      expect(files.used, isTrue);
      expect(files.isRejectionError('file_not_found'), isTrue);
      expect(files.isRejectionError('file_expired'), isTrue);
      expect(files.isRejectionError('something about file_abc'), isTrue);
      expect(files.isRejectionError('invalid_request'), isFalse);
    });

    test('non-2xx throws ApiHttpException with status and body', () async {
      final file = await makeFile('clip.mp4', [1, 2, 3, 4]);
      final stat = await statOf(file);
      final client = _FakeClient(
        (request) async => _jsonResponse(500, {'error': 'server exploded'}),
      );
      await expectLater(
        filesWith(() => client).upload(file, stat, 'video/mp4'),
        throwsA(
          isA<ApiHttpException>()
              .having((e) => e.statusCode, 'statusCode', 500)
              .having((e) => e.body, 'body', contains('server exploded')),
        ),
      );
    });

    test('rejects oversized, invalid and unusable responses', () async {
      final file = await makeFile('clip.mp4', [1, 2, 3, 4]);
      final stat = await statOf(file);
      final oversized = _FakeClient(
        (request) async =>
            _jsonResponse(200, 'A' * (responsesFilesResponseCapBytes + 16)),
      );
      await expectLater(
        filesWith(() => oversized).upload(file, stat, 'video/mp4'),
        throwsA(isA<HttpException>()),
      );
      final invalid = _FakeClient(
        (request) async => _jsonResponse(200, 'not json'),
      );
      await expectLater(
        filesWith(() => invalid).upload(file, stat, 'video/mp4'),
        throwsA(isA<HttpException>()),
      );
      final missingId = _FakeClient(
        (request) async => _jsonResponse(200, {'status': 'processed'}),
      );
      await expectLater(
        filesWith(() => missingId).upload(file, stat, 'video/mp4'),
        throwsA(isA<HttpException>()),
      );
      final errorStatus = _FakeClient(
        (request) async => _jsonResponse(200, {'id': 'x', 'status': 'error'}),
      );
      await expectLater(
        filesWith(() => errorStatus).upload(file, stat, 'video/mp4'),
        throwsA(isA<HttpException>()),
      );
    });
  });
}
