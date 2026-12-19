// Responses media transport integration (OmniChat plan §5.4 / §5.8.1):
// wire shapes, Files API cache reuse, tool conflicts, 400 file retry, decoder
// filtering, override conflicts and planner inline-budget propagation.
//
// The official `api.openai.com/v1` gate is exact, so a loopback HttpServer
// cannot exercise it; the tests inject scripted `http.Client`s through the
// `ChatApiService.debug*Factory` seams instead.

import 'dart:convert';
import 'dart:io';

import 'package:OmniChat/core/models/provider_oauth.dart';
import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/api/chat_api_service.dart';
import 'package:OmniChat/core/services/api/inline_media_budget.dart';
import 'package:OmniChat/core/services/api/responses_media.dart';
import 'package:OmniChat/core/services/api/stream_retry_policy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

class _ScriptedClient extends http.BaseClient {
  _ScriptedClient(this.handler);

  final Future<http.StreamedResponse> Function(http.BaseRequest request)
  handler;
  int sends = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    sends++;
    return handler(request);
  }

  @override
  void close() {}
}

class _UploadClient extends http.BaseClient {
  _UploadClient({this.ids = const <String>[]});

  final List<String> ids;
  final List<http.MultipartRequest> requests = <http.MultipartRequest>[];
  int closes = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final multipart = request as http.MultipartRequest;
    requests.add(multipart);
    final id = requests.length <= ids.length
        ? ids[requests.length - 1]
        : 'file_${requests.length}';
    return _jsonResponse(200, <String, dynamic>{
      'id': id,
      'status': 'processed',
    });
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

http.StreamedResponse _sseResponse(List<Map<String, dynamic>> events) {
  final payload = events.map((e) => 'data: ${jsonEncode(e)}\n').join('\n');
  return http.StreamedResponse(
    Stream<List<int>>.value(utf8.encode(payload)),
    200,
    headers: const {'content-type': 'text/event-stream'},
  );
}

List<Map<String, dynamic>> _responsesTextEvents(String text) => [
  <String, dynamic>{'type': 'response.output_text.delta', 'delta': text},
  <String, dynamic>{
    'type': 'response.completed',
    'response': <String, dynamic>{
      'usage': <String, dynamic>{
        'input_tokens': 1,
        'output_tokens': 1,
        'total_tokens': 2,
      },
    },
  },
];

ProviderConfig _astraConfig() => ProviderConfig(
  id: 'openai',
  enabled: true,
  name: 'openai',
  apiKey: 'sk-test',
  baseUrl: 'https://api.openai.com/v1',
  providerType: ProviderKind.openai,
  useResponseApi: true,
  models: const ['gpt-6.3-astra'],
  modelOverrides: const {
    'gpt-6.3-astra': {
      'input': ['text', 'audio', 'video', 'pdf'],
      'output': ['text'],
      'inputV': 2,
    },
  },
);

ProviderConfig _astraOAuthConfig() => ProviderConfig(
  id: 'ChatGPT',
  enabled: true,
  name: 'ChatGPT',
  apiKey: '',
  baseUrl: 'https://api.openai.com/v1',
  providerType: ProviderKind.openai,
  useResponseApi: true,
  oauthProvider: OAuthProvider.chatgpt,
  oauthCredentials: const <String, dynamic>{},
  models: const ['gpt-6.3-astra'],
  modelOverrides: const {
    'gpt-6.3-astra': {
      'input': ['text', 'audio', 'video', 'pdf'],
      'output': ['text'],
      'inputV': 2,
    },
  },
);

ProviderConfig _geminiConfig({
  bool official = true,
  Map<String, dynamic>? override,
}) => ProviderConfig(
  id: official ? 'google' : 'gemini-relay',
  enabled: true,
  name: 'gemini',
  apiKey: 'test-key',
  baseUrl: official
      ? 'https://generativelanguage.googleapis.com/v1beta'
      : 'https://relay.example/v1',
  providerType: ProviderKind.google,
  models: const ['gemini-2.5-flash'],
  modelOverrides: {
    'gemini-2.5-flash':
        override ??
        const <String, dynamic>{
          'input': ['text', 'audio', 'video', 'pdf'],
          'output': ['text'],
          'inputV': 2,
        },
  },
);

ProviderConfig _relayChatConfig() => ProviderConfig(
  id: 'relay',
  enabled: true,
  name: 'relay',
  apiKey: 'test-key',
  baseUrl: 'https://relay.example/v1',
  providerType: ProviderKind.openai,
  models: const ['qwen-vl-max'],
  modelOverrides: const {
    'qwen-vl-max': {
      'input': ['text', 'image', 'video'],
      'output': ['text'],
      'inputV': 2,
    },
  },
);

List<Map<String, dynamic>> _userContentBlocks(
  Map<String, dynamic> body,
  String key,
) {
  final root = (body[key] as List).cast<Map>();
  final user = root.firstWhere(
    (item) => item['role'] == 'user',
    orElse: () => root.last,
  );
  final content = user['content'];
  if (content is List) {
    return content
        .whereType<Map>()
        .map((m) => m.cast<String, dynamic>())
        .toList();
  }
  return const <Map<String, dynamic>>[];
}

String? _videoReferenceIdFromBody(Map<String, dynamic> body) {
  final input = (body['input'] as List).whereType<Map>();
  for (final item in input) {
    final content = item['content'];
    if (content is! List) continue;
    for (final block in content.whereType<Map>()) {
      if (block['type'] == 'input_video_reference') {
        return block['file_id']?.toString();
      }
    }
  }
  return null;
}

void main() {
  late _UploadClient uploadClient;

  setUp(() {
    ResponsesFiles.debugClearCache();
    uploadClient = _UploadClient(ids: const ['file_default']);
  });

  tearDown(() {
    ChatApiService.debugClientFactory = null;
    ChatApiService.debugMediaUploadClientFactory = null;
    ResponsesFiles.debugClearCache();
  });

  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('responses_media_transport_');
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

  void wire({required _ScriptedClient chat, _UploadClient? upload}) {
    ChatApiService.debugClientFactory = (_) => chat;
    ChatApiService.debugMediaUploadClientFactory = () => upload ?? uploadClient;
  }

  test('official API key inlines small audio as input_audio', () async {
    final wav = await makeFile('a.wav', [1, 2, 3, 4]);
    final bodies = <Map<String, dynamic>>[];
    final chat = _ScriptedClient((request) async {
      final bytes = await request.finalize().toBytes();
      bodies.add(
        (jsonDecode(utf8.decode(bytes)) as Map).cast<String, dynamic>(),
      );
      return _sseResponse(_responsesTextEvents('done'));
    });
    wire(chat: chat);

    final chunks = await ChatApiService.sendMessageStream(
      config: _astraConfig(),
      modelId: 'gpt-6.3-astra',
      messages: <Map<String, dynamic>>[
        <String, dynamic>{
          'role': 'user',
          'content': 'listen',
          '_native_media': <Map<String, dynamic>>[
            <String, dynamic>{
              'path': wav.path,
              'name': 'a.wav',
              'mime': 'audio/wav',
              'kind': 'audio',
            },
          ],
        },
      ],
      stream: true,
      requestId: 'resp-audio-inline',
    ).toList();

    expect(chunks.any((c) => c.content.contains('done')), isTrue);
    expect(chat.sends, 1);
    expect(uploadClient.requests, isEmpty);
    final blocks = _userContentBlocks(bodies.single, 'input');
    final audio = blocks.firstWhere((b) => b['type'] == 'input_audio');
    expect(
      audio['audio_url'],
      'data:audio/wav;base64,${base64Encode([1, 2, 3, 4])}',
    );
    expect(bodies.single.containsKey('tools'), isFalse);
  });

  test('official API key uploads audio over 4 MiB inline threshold', () async {
    final wav = await makeFile('large.wav', List<int>.filled(3200000, 1));
    uploadClient = _UploadClient(ids: const ['file_audio_1']);
    final bodies = <Map<String, dynamic>>[];
    final chat = _ScriptedClient((request) async {
      final bytes = await request.finalize().toBytes();
      bodies.add(
        (jsonDecode(utf8.decode(bytes)) as Map).cast<String, dynamic>(),
      );
      return _sseResponse(_responsesTextEvents('ok'));
    });
    wire(chat: chat);

    await ChatApiService.sendMessageStream(
      config: _astraConfig(),
      modelId: 'gpt-6.3-astra',
      messages: <Map<String, dynamic>>[
        <String, dynamic>{
          'role': 'user',
          'content': 'listen',
          '_native_media': <Map<String, dynamic>>[
            <String, dynamic>{
              'path': wav.path,
              'name': 'large.wav',
              'mime': 'audio/wav',
              'kind': 'audio',
            },
          ],
        },
      ],
      stream: true,
      requestId: 'resp-audio-upload',
    ).toList();

    expect(uploadClient.requests, hasLength(1));
    expect(uploadClient.requests.single.fields['purpose'], 'user_data');
    expect(
      uploadClient.requests.single.fields['expires_after[seconds]'],
      '3600',
    );
    final blocks = _userContentBlocks(bodies.single, 'input');
    final audio = blocks.firstWhere((b) => b['type'] == 'input_audio');
    expect(audio['file_id'], 'file_audio_1');
    expect(audio.containsKey('audio_url'), isFalse);
  });

  test(
    'official API key hosts video via Files API + video_read tool',
    () async {
      final mp4 = await makeFile('clip.mp4', [1, 2, 3, 4]);
      uploadClient = _UploadClient(ids: const ['file_video_1']);
      final bodies = <Map<String, dynamic>>[];
      final chat = _ScriptedClient((request) async {
        final bytes = await request.finalize().toBytes();
        bodies.add(
          (jsonDecode(utf8.decode(bytes)) as Map).cast<String, dynamic>(),
        );
        return _sseResponse(_responsesTextEvents('watched'));
      });
      wire(chat: chat);

      await ChatApiService.sendMessageStream(
        config: _astraConfig(),
        modelId: 'gpt-6.3-astra',
        messages: <Map<String, dynamic>>[
          <String, dynamic>{
            'role': 'user',
            'content': 'what happens?',
            '_native_media': <Map<String, dynamic>>[
              <String, dynamic>{
                'path': mp4.path,
                'name': 'clip.mp4',
                'mime': 'video/mp4',
                'kind': 'video',
              },
            ],
          },
        ],
        stream: true,
        requestId: 'resp-video',
      ).toList();

      expect(uploadClient.requests, hasLength(1));
      final blocks = _userContentBlocks(bodies.single, 'input');
      final video = blocks.firstWhere(
        (b) => b['type'] == 'input_video_reference',
      );
      expect(video, <String, dynamic>{
        'type': 'input_video_reference',
        'execution': 'server',
        'file_id': 'file_video_1',
      });
      final tools = (bodies.single['tools'] as List).cast<Map>();
      expect(
        tools.any(
          (t) => t['type'] == 'video_read' && t['execution'] == 'server',
        ),
        isTrue,
      );
      expect(bodies.single['tool_choice'], 'auto');
    },
  );

  test(
    'client function tools conflict with hosted video before upload',
    () async {
      final mp4 = await makeFile('clip.mp4', [1, 2, 3, 4]);
      final chat = _ScriptedClient(
        (request) async => _sseResponse(_responsesTextEvents('unexpected')),
      );
      wire(chat: chat);

      await expectLater(
        ChatApiService.sendMessageStream(
          config: _astraConfig(),
          modelId: 'gpt-6.3-astra',
          messages: <Map<String, dynamic>>[
            <String, dynamic>{
              'role': 'user',
              'content': 'watch',
              '_native_media': <Map<String, dynamic>>[
                <String, dynamic>{
                  'path': mp4.path,
                  'name': 'clip.mp4',
                  'mime': 'video/mp4',
                  'kind': 'video',
                },
              ],
            },
          ],
          tools: const [
            {
              'type': 'function',
              'function': {
                'name': 'file_read',
                'description': 'read a file',
                'parameters': {
                  'type': 'object',
                  'properties': <String, dynamic>{},
                },
              },
            },
          ],
          stream: true,
          requestId: 'resp-video-tools',
        ).toList(),
        throwsA(
          isA<ResponsesMediaError>().having(
            (e) => e.code,
            'code',
            ResponsesMediaError.videoToolsConflict,
          ),
        ),
      );
      expect(chat.sends, 0);
      expect(uploadClient.requests, isEmpty);
    },
  );

  test('follow-up round reuses the cached Files API id', () async {
    final mp4 = await makeFile('clip.mp4', [1, 2, 3, 4]);
    uploadClient = _UploadClient(ids: const ['file_video_cached']);
    final bodies = <Map<String, dynamic>>[];
    final chat = _ScriptedClient((request) async {
      final bytes = await request.finalize().toBytes();
      bodies.add(
        (jsonDecode(utf8.decode(bytes)) as Map).cast<String, dynamic>(),
      );
      return _sseResponse(_responsesTextEvents('ok'));
    });
    wire(chat: chat);
    final messages = <Map<String, dynamic>>[
      <String, dynamic>{
        'role': 'user',
        'content': 'watch',
        '_native_media': <Map<String, dynamic>>[
          <String, dynamic>{
            'path': mp4.path,
            'name': 'clip.mp4',
            'mime': 'video/mp4',
            'kind': 'video',
          },
        ],
      },
    ];
    for (var round = 0; round < 2; round++) {
      await ChatApiService.sendMessageStream(
        config: _astraConfig(),
        modelId: 'gpt-6.3-astra',
        messages: messages,
        stream: true,
        sessionId: 'conv_cache',
        requestId: 'resp-video-followup-$round',
      ).toList();
    }
    expect(chat.sends, 2);
    expect(uploadClient.requests, hasLength(1));
    for (final body in bodies) {
      final blocks = _userContentBlocks(body, 'input');
      final video = blocks.firstWhere(
        (b) => b['type'] == 'input_video_reference',
      );
      expect(video['file_id'], 'file_video_cached');
    }
  });

  test('responses_output_items filters server-side video products', () async {
    final chat = _ScriptedClient(
      (request) async => _sseResponse(<Map<String, dynamic>>[
        <String, dynamic>{
          'type': 'response.output_item.added',
          'output_index': 0,
          'item': <String, dynamic>{
            'type': 'function_call',
            'call_id': 'call_1',
            'name': 'file_read',
            'arguments': '',
          },
        },
        <String, dynamic>{
          'type': 'response.function_call_arguments.delta',
          'output_index': 0,
          'delta': '{"path":"a.txt"}',
        },
        <String, dynamic>{
          'type': 'response.completed',
          'response': <String, dynamic>{
            'usage': <String, dynamic>{
              'input_tokens': 1,
              'output_tokens': 1,
              'total_tokens': 2,
            },
            'output': <dynamic>[
              <String, dynamic>{
                'type': 'message',
                'role': 'assistant',
                'content': <dynamic>[
                  <String, dynamic>{'type': 'output_text', 'text': 'hi'},
                ],
              },
              <String, dynamic>{'type': 'video_read_call', 'id': 'vr_1'},
              <String, dynamic>{
                'type': 'video_read_call_output',
                'call_id': 'vr_1',
                'output': 'frames',
              },
              <String, dynamic>{'type': 'video_metadata_call'},
              <String, dynamic>{'type': 'video_metadata_call_output'},
              <String, dynamic>{
                'type': 'function_call',
                'call_id': 'call_1',
                'name': 'file_read',
                'arguments': '{"path":"a.txt"}',
              },
            ],
          },
        },
      ]),
    );
    wire(chat: chat);

    final chunks = await ChatApiService.sendMessageStream(
      config: _astraConfig(),
      modelId: 'gpt-6.3-astra',
      messages: const <Map<String, dynamic>>[
        <String, dynamic>{'role': 'user', 'content': 'hi'},
      ],
      stream: true,
      requestId: 'resp-video-filter',
    ).toList();

    final toolChunk = chunks.firstWhere(
      (c) => c.assistantExtras?['responses_output_items'] is List,
    );
    final items = (toolChunk.assistantExtras!['responses_output_items'] as List)
        .cast<Map>();
    expect(items.map((i) => i['type']).toList(), <String>[
      'message',
      'function_call',
    ]);
  });

  test('400 file_expired discards the cached id and retries once', () async {
    final mp4 = await makeFile('clip.mp4', [1, 2, 3, 4]);
    uploadClient = _UploadClient(ids: const ['file_1', 'file_2']);
    final bodies = <Map<String, dynamic>>[];
    var chatCalls = 0;
    final chat = _ScriptedClient((request) async {
      final bytes = await request.finalize().toBytes();
      bodies.add(
        (jsonDecode(utf8.decode(bytes)) as Map).cast<String, dynamic>(),
      );
      chatCalls++;
      if (chatCalls == 1) {
        return _jsonResponse(400, <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'file_expired',
            'message': 'file_1 expired',
          },
        });
      }
      return _sseResponse(_responsesTextEvents('done'));
    });
    wire(chat: chat);

    final chunks = await ChatApiService.sendMessageStream(
      config: _astraConfig(),
      modelId: 'gpt-6.3-astra',
      messages: <Map<String, dynamic>>[
        <String, dynamic>{
          'role': 'user',
          'content': 'watch',
          '_native_media': <Map<String, dynamic>>[
            <String, dynamic>{
              'path': mp4.path,
              'name': 'clip.mp4',
              'mime': 'video/mp4',
              'kind': 'video',
            },
          ],
        },
      ],
      stream: true,
      sessionId: 'conv_retry',
      requestId: 'resp-video-retry',
    ).toList();

    expect(chatCalls, 2);
    expect(uploadClient.requests, hasLength(2));
    expect(_videoReferenceIdFromBody(bodies[0]), 'file_1');
    expect(_videoReferenceIdFromBody(bodies[1]), 'file_2');
    final text = chunks
        .where((c) => c.content.isNotEmpty)
        .map((c) => c.content)
        .join();
    expect(text, 'done');
    expect(chunks.where((c) => c.isDone), hasLength(1));
  });

  test('400 non-file error does not retry the media attempt', () async {
    final mp4 = await makeFile('clip.mp4', [1, 2, 3, 4]);
    uploadClient = _UploadClient(ids: const ['file_1']);
    var chatCalls = 0;
    final chat = _ScriptedClient((request) async {
      await request.finalize().toBytes();
      chatCalls++;
      return _jsonResponse(400, <String, dynamic>{'error': 'invalid_request'});
    });
    wire(chat: chat);

    await expectLater(
      ChatApiService.sendMessageStream(
        config: _astraConfig(),
        modelId: 'gpt-6.3-astra',
        messages: <Map<String, dynamic>>[
          <String, dynamic>{
            'role': 'user',
            'content': 'watch',
            '_native_media': <Map<String, dynamic>>[
              <String, dynamic>{
                'path': mp4.path,
                'name': 'clip.mp4',
                'mime': 'video/mp4',
                'kind': 'video',
              },
            ],
          },
        ],
        stream: true,
        sessionId: 'conv_no_retry',
        requestId: 'resp-video-no-retry',
      ).toList(),
      throwsA(
        isA<ApiHttpException>().having((e) => e.statusCode, 'status', 400),
      ),
    );
    expect(chatCalls, 1);
    expect(uploadClient.requests, hasLength(1));
  });

  test('second file_expired failure throws after the single retry', () async {
    final mp4 = await makeFile('clip.mp4', [1, 2, 3, 4]);
    uploadClient = _UploadClient(ids: const ['file_1', 'file_2']);
    var chatCalls = 0;
    final chat = _ScriptedClient((request) async {
      await request.finalize().toBytes();
      chatCalls++;
      return _jsonResponse(404, <String, dynamic>{
        'error': <String, dynamic>{'code': 'file_not_found'},
      });
    });
    wire(chat: chat);

    await expectLater(
      ChatApiService.sendMessageStream(
        config: _astraConfig(),
        modelId: 'gpt-6.3-astra',
        messages: <Map<String, dynamic>>[
          <String, dynamic>{
            'role': 'user',
            'content': 'watch',
            '_native_media': <Map<String, dynamic>>[
              <String, dynamic>{
                'path': mp4.path,
                'name': 'clip.mp4',
                'mime': 'video/mp4',
                'kind': 'video',
              },
            ],
          },
        ],
        stream: true,
        sessionId: 'conv_retry2',
        requestId: 'resp-video-retry2',
      ).toList(),
      throwsA(
        isA<ApiHttpException>().having((e) => e.statusCode, 'status', 404),
      ),
    );
    expect(chatCalls, 2);
    expect(uploadClient.requests, hasLength(2));
  });

  test(
    'custom input override conflicts with media before any request',
    () async {
      final wav = await makeFile('a.wav', [1, 2, 3, 4]);
      final chat = _ScriptedClient(
        (request) async => _sseResponse(_responsesTextEvents('unexpected')),
      );
      wire(chat: chat);

      await expectLater(
        ChatApiService.sendMessageStream(
          config: _astraConfig(),
          modelId: 'gpt-6.3-astra',
          messages: <Map<String, dynamic>>[
            <String, dynamic>{
              'role': 'user',
              'content': 'listen',
              '_native_media': <Map<String, dynamic>>[
                <String, dynamic>{
                  'path': wav.path,
                  'name': 'a.wav',
                  'mime': 'audio/wav',
                  'kind': 'audio',
                },
              ],
            },
          ],
          extraBody: <String, dynamic>{'input': <dynamic>[]},
          stream: true,
          requestId: 'resp-media-custom-input',
        ).toList(),
        throwsA(
          isA<ResponsesMediaError>().having(
            (e) => e.code,
            'code',
            ResponsesMediaError.customOverrideConflict,
          ),
        ),
      );
      expect(chat.sends, 0);
    },
  );

  test('custom tools override keeps canonical video_read appended', () async {
    final mp4 = await makeFile('clip.mp4', [1, 2, 3, 4]);
    uploadClient = _UploadClient(ids: const ['file_video_1']);
    final bodies = <Map<String, dynamic>>[];
    final chat = _ScriptedClient((request) async {
      final bytes = await request.finalize().toBytes();
      bodies.add(
        (jsonDecode(utf8.decode(bytes)) as Map).cast<String, dynamic>(),
      );
      return _sseResponse(_responsesTextEvents('ok'));
    });
    wire(chat: chat);

    await ChatApiService.sendMessageStream(
      config: _astraConfig(),
      modelId: 'gpt-6.3-astra',
      messages: <Map<String, dynamic>>[
        <String, dynamic>{
          'role': 'user',
          'content': 'watch',
          '_native_media': <Map<String, dynamic>>[
            <String, dynamic>{
              'path': mp4.path,
              'name': 'clip.mp4',
              'mime': 'video/mp4',
              'kind': 'video',
            },
          ],
        },
      ],
      extraBody: <String, dynamic>{
        'tools': <dynamic>[
          <String, dynamic>{'type': 'web_search'},
        ],
      },
      stream: true,
      requestId: 'resp-media-custom-tools',
    ).toList();

    final tools = (bodies.single['tools'] as List).cast<Map>();
    expect(tools.map((t) => t['type']).toList(), ['web_search', 'video_read']);
    expect(tools.last, equals(responsesVideoTool));
    expect(uploadClient.requests, hasLength(1));
  });

  test(
    'ChatGPT OAuth Astra rejects video before any upload or request',
    () async {
      final mp4 = await makeFile('clip.mp4', <int>[1, 2, 3, 4]);
      final chat = _ScriptedClient(
        (request) async => _sseResponse(_responsesTextEvents('unexpected')),
      );
      wire(chat: chat);

      await expectLater(
        ChatApiService.sendMessageStream(
          config: _astraOAuthConfig(),
          modelId: 'gpt-6.3-astra',
          messages: <Map<String, dynamic>>[
            <String, dynamic>{
              'role': 'user',
              'content': 'watch',
              '_native_media': <Map<String, dynamic>>[
                <String, dynamic>{
                  'path': mp4.path,
                  'name': 'clip.mp4',
                  'mime': 'video/mp4',
                  'kind': 'video',
                },
              ],
            },
          ],
          stream: true,
          requestId: 'resp-oauth-video',
        ).toList(),
        throwsA(
          isA<ResponsesMediaError>().having(
            (e) => e.code,
            'code',
            ResponsesMediaError.videoRequiresOpenAiKey,
          ),
        ),
      );
      expect(chat.sends, 0);
      // OAuth support is audio-only, so no ResponsesFiles uploader is even
      // constructed; assert no upload happened anyway.
      expect(uploadClient.requests, isEmpty);
    },
  );

  test(
    'Gemini planner budget exception is not swallowed and sends nothing',
    () async {
      final mp4 = await makeSparse('huge.mp4', 19 * 1024 * 1024);
      final chat = _ScriptedClient(
        (request) async => _jsonResponse(200, {'candidates': <dynamic>[]}),
      );
      wire(chat: chat);

      await expectLater(
        ChatApiService.sendMessageStream(
          config: _geminiConfig(),
          modelId: 'gemini-2.5-flash',
          messages: const <Map<String, dynamic>>[
            <String, dynamic>{'role': 'user', 'content': 'watch'},
          ],
          userImagePaths: <String>[mp4.path],
          stream: false,
          requestId: 'gemini-video-too-large',
        ).toList(),
        throwsA(isA<InlineMediaBudgetExceededException>()),
      );
      expect(chat.sends, 0);
    },
  );

  test('Gemini official sends a small video as inline_data', () async {
    final mp4 = await makeSparse('clip.mp4', 1024 * 1024);
    final bodies = <Map<String, dynamic>>[];
    final chat = _ScriptedClient((request) async {
      final bytes = await request.finalize().toBytes();
      bodies.add(
        (jsonDecode(utf8.decode(bytes)) as Map).cast<String, dynamic>(),
      );
      return _jsonResponse(200, <String, dynamic>{
        'candidates': <dynamic>[
          <String, dynamic>{
            'content': <String, dynamic>{
              'role': 'model',
              'parts': <dynamic>[
                <String, dynamic>{'text': 'ok'},
              ],
            },
            'finishReason': 'STOP',
          },
        ],
      });
    });
    wire(chat: chat);

    await ChatApiService.sendMessageStream(
      config: _geminiConfig(),
      modelId: 'gemini-2.5-flash',
      messages: const <Map<String, dynamic>>[
        <String, dynamic>{'role': 'user', 'content': 'watch'},
      ],
      userImagePaths: <String>[mp4.path],
      stream: false,
      requestId: 'gemini-video-inline',
    ).toList();

    expect(chat.sends, 1);
    final contents = (bodies.single['contents'] as List).cast<Map>();
    final parts = <Map>[];
    for (final content in contents) {
      final rawParts = content['parts'];
      if (rawParts is List) parts.addAll(rawParts.whereType<Map>());
    }
    expect(
      parts.any((p) => (p['inline_data'] as Map?)?['mime_type'] == 'video/mp4'),
      isTrue,
    );
  });

  test('OpenAI chat relay sends allowed video as video_url data URL', () async {
    final mp4 = await makeFile('clip.mp4', [1, 2, 3, 4]);
    final bodies = <Map<String, dynamic>>[];
    final chat = _ScriptedClient((request) async {
      final bytes = await request.finalize().toBytes();
      bodies.add(
        (jsonDecode(utf8.decode(bytes)) as Map).cast<String, dynamic>(),
      );
      const payload =
          'data: {"choices":[{"index":0,"delta":{"content":"ok"},"finish_reason":"stop"}]}\n\n'
          'data: [DONE]\n\n';
      return http.StreamedResponse(
        Stream<List<int>>.value(utf8.encode(payload)),
        200,
        headers: const {'content-type': 'text/event-stream'},
      );
    });
    wire(chat: chat);

    await ChatApiService.sendMessageStream(
      config: _relayChatConfig(),
      modelId: 'qwen-vl-max',
      messages: const <Map<String, dynamic>>[
        <String, dynamic>{'role': 'user', 'content': 'watch'},
      ],
      userImagePaths: <String>[mp4.path],
      stream: true,
      requestId: 'chat-video-relay',
    ).toList();

    expect(chat.sends, 1);
    final messages = (bodies.single['messages'] as List).cast<Map>();
    final user = messages.lastWhere((m) => m['role'] == 'user');
    final content = (user['content'] as List).cast<Map>();
    final video = content.firstWhere((b) => b['type'] == 'video_url');
    final url = ((video['video_url'] as Map)['url'] as String);
    expect(url, 'data:video/mp4;base64,${base64Encode([1, 2, 3, 4])}');
  });
}
