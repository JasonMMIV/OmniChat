// Gemini schema cleanup regression tests.
//
// Gemini Developer API (generativelanguage v1beta) `function_declarations`
// rejects JSON Schema keywords outside its strict subset (for example
// `additionalProperties`), returning HTTP 400 INVALID_ARGUMENT. The native
// Gemini transport must strip them at every nesting level, while OpenAI Chat
// Completions must keep them (Phase 1 §2.3).

import 'dart:convert';
import 'dart:io';

import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/api/chat_api_service.dart';
import 'package:OmniChat/core/services/tools/generate_image_tool.dart';
import 'package:flutter_test/flutter_test.dart';

bool _containsKeyDeep(dynamic node, String key) {
  if (node is Map) {
    if (node.containsKey(key)) return true;
    return node.values.any((value) => _containsKeyDeep(value, key));
  }
  if (node is List) {
    return node.any((value) => _containsKeyDeep(value, key));
  }
  return false;
}

Map<String, dynamic> _generateImageParameters() {
  final def = GenerateImageTool.definition();
  final fn = def['function'] as Map<String, dynamic>;
  return fn['parameters'] as Map<String, dynamic>;
}

Map<String, dynamic> _nestedTool() => <String, dynamic>{
  'type': 'function',
  'function': <String, dynamic>{
    'name': 'nested_tool',
    'description': 'Nested array-of-objects schema',
    'parameters': <String, dynamic>{
      'type': 'object',
      'additionalProperties': false,
      'properties': <String, dynamic>{
        'todos': <String, dynamic>{
          'type': 'array',
          'maxItems': 50,
          'default': <dynamic>[],
          'items': <String, dynamic>{
            'type': 'object',
            'additionalProperties': false,
            'properties': <String, dynamic>{
              'content': <String, dynamic>{
                'type': 'string',
                'maxLength': 2000,
                'format': 'uuid',
                'default': '',
              },
            },
            'required': <String>['content', 'status'],
          },
        },
      },
      'required': <String>['todos'],
    },
  },
};

Map<String, dynamic> _geminiTextPayload(String text) => <String, dynamic>{
  'candidates': [
    {
      'content': {
        'role': 'model',
        'parts': [
          {'text': text},
        ],
      },
      'finishReason': 'STOP',
    },
  ],
  'usageMetadata': {
    'promptTokenCount': 1,
    'candidatesTokenCount': 1,
    'totalTokenCount': 2,
  },
};

Map<String, dynamic> _openAiTextPayload(String text) => <String, dynamic>{
  'id': 'chatcmpl-test',
  'object': 'chat.completion',
  'choices': [
    {
      'index': 0,
      'message': {'role': 'assistant', 'content': text},
      'finish_reason': 'stop',
    },
  ],
  'usage': {'prompt_tokens': 1, 'completion_tokens': 1, 'total_tokens': 2},
};

ProviderConfig _config({
  required String baseUrl,
  required ProviderKind kind,
  required String modelId,
}) => ProviderConfig(
  id: 'test-provider',
  enabled: true,
  name: 'test-provider',
  apiKey: 'test-key',
  baseUrl: baseUrl,
  providerType: kind,
  models: [modelId],
);

class _Server {
  _Server({required this.sse, required this.payload});

  final bool sse;
  final Map<String, dynamic> payload;
  final List<Map<String, dynamic>> bodies = [];

  late HttpServer server;
  late String baseUrl;

  Future<void> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUrl = 'http://127.0.0.1:${server.port}';
    server.listen(_handle);
  }

  Future<void> stop() async {
    await server.close(force: true);
  }

  void _handle(HttpRequest req) async {
    final raw = await utf8.decoder.bind(req).join();
    try {
      bodies.add(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      bodies.add(<String, dynamic>{'__raw': raw});
    }
    if (sse) {
      req.response.headers.contentType = ContentType.parse('text/event-stream');
      req.response.write('data: ${jsonEncode(payload)}\n\n');
    } else {
      req.response.headers.contentType = ContentType.parse('application/json');
      req.response.write(jsonEncode(payload));
    }
    await req.response.close();
  }
}

void main() {
  group('Gemini schema cleanup', () {
    test('generate_image keeps constraints and drops additionalProperties', () {
      final original = _generateImageParameters();
      final cleaned = ChatApiService.debugCleanSchemaForGemini(original);

      expect(_containsKeyDeep(cleaned, 'additionalProperties'), isFalse);
      expect(cleaned['type'], 'object');
      expect(cleaned['required'], <String>['prompt']);

      final props = cleaned['properties'] as Map<String, dynamic>;
      expect(
        props.keys,
        containsAll(<String>['prompt', 'images', 'aspect_ratio']),
      );

      final prompt = props['prompt'] as Map<String, dynamic>;
      expect(prompt['minLength'], 1);
      expect(prompt['maxLength'], 4000);

      final images = props['images'] as Map<String, dynamic>;
      expect(images['maxItems'], GenerateImageTool.maxReferenceImages);
      expect(images['items'], <String, dynamic>{'type': 'string'});

      final aspect = props['aspect_ratio'] as Map<String, dynamic>;
      expect(aspect['enum'], GenerateImageTool.aspectRatios);

      expect(
        original['additionalProperties'],
        isFalse,
        reason: 'cleanup must not mutate the input schema',
      );
    });

    test(
      'strips unsupported keywords at every depth (nested + array items)',
      () {
        final schema = <String, dynamic>{
          r'$schema': 'http://json-schema.org/draft-07/schema#',
          'type': 'object',
          'additionalProperties': false,
          'properties': <dynamic, dynamic>{
            'todos': <dynamic, dynamic>{
              'type': 'array',
              'maxItems': 50,
              'default': <dynamic>[],
              'items': <dynamic, dynamic>{
                'type': 'object',
                'additionalProperties': false,
                'properties': <dynamic, dynamic>{
                  'content': <dynamic, dynamic>{
                    'type': 'string',
                    'maxLength': 2000,
                    'format': 'uuid',
                    'pattern': '.*',
                  },
                  'nested': <dynamic, dynamic>{
                    'type': 'object',
                    'additionalProperties': false,
                    'default': <String, dynamic>{},
                    'properties': <dynamic, dynamic>{
                      'deep': <dynamic, dynamic>{
                        'type': 'array',
                        'items': <dynamic, dynamic>{
                          'type': 'object',
                          'additionalProperties': <String, dynamic>{
                            'type': 'string',
                          },
                          'properties': <dynamic, dynamic>{
                            'value': <dynamic, dynamic>{
                              'type': 'string',
                              'enum': <String>['a', 'b'],
                              'nullable': true,
                            },
                          },
                          'required': <String>['value'],
                        },
                      },
                    },
                    'required': <String>['deep', 'missing_required'],
                  },
                },
                'required': <String>['content', 'status'],
              },
            },
          },
          'required': <String>['todos'],
        };

        final cleaned = ChatApiService.debugCleanSchemaForGemini(schema);

        expect(_containsKeyDeep(cleaned, 'additionalProperties'), isFalse);
        expect(_containsKeyDeep(cleaned, 'default'), isFalse);
        expect(_containsKeyDeep(cleaned, 'format'), isFalse);
        expect(_containsKeyDeep(cleaned, 'pattern'), isFalse);
        expect(_containsKeyDeep(cleaned, r'$schema'), isFalse);

        final props = cleaned['properties'] as Map<String, dynamic>;
        final todos = props['todos'] as Map<String, dynamic>;
        expect(todos['maxItems'], 50);

        final item = todos['items'] as Map<String, dynamic>;
        final itemProps = item['properties'] as Map<String, dynamic>;
        expect(
          (itemProps['content'] as Map<String, dynamic>)['maxLength'],
          2000,
        );
        expect(itemProps.containsKey('status'), isTrue);
        expect(itemProps['status'], <String, dynamic>{'type': 'string'});

        final nested = itemProps['nested'] as Map<String, dynamic>;
        final nestedProps = nested['properties'] as Map<String, dynamic>;
        expect(nestedProps.containsKey('missing_required'), isTrue);

        final deep = nestedProps['deep'] as Map<String, dynamic>;
        final deepItem = deep['items'] as Map<String, dynamic>;
        final deepProps = deepItem['properties'] as Map<String, dynamic>;
        final value = deepProps['value'] as Map<String, dynamic>;
        expect(value['enum'], <String>['a', 'b']);
        expect(value['nullable'], isTrue);
        expect(deepItem.containsKey('additionalProperties'), isFalse);
        expect(deepItem.containsKey('default'), isFalse);

        // Original input (including Map<dynamic, dynamic> nodes) is untouched.
        expect(schema['additionalProperties'], isFalse);
        expect(
          ((schema['properties'] as Map)['todos'] as Map)['default'],
          isA<List<dynamic>>(),
        );
      },
    );

    test('adds missing items and properties at every nesting level', () {
      final schema = <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'tags': <String, dynamic>{'type': 'array'},
          'flags': <String, dynamic>{'type': 'array', 'items': true},
          'meta': <String, dynamic>{'type': 'object'},
          'rows': <String, dynamic>{
            'type': 'object',
            'properties': <String, dynamic>{
              'cells': <String, dynamic>{'type': 'array'},
            },
          },
        },
      };

      final cleaned = ChatApiService.debugCleanSchemaForGemini(schema);
      final props = cleaned['properties'] as Map<String, dynamic>;
      expect(
        (props['tags'] as Map<String, dynamic>)['items'],
        <String, dynamic>{'type': 'string'},
      );
      expect(
        (props['flags'] as Map<String, dynamic>)['items'],
        <String, dynamic>{'type': 'string'},
      );
      expect(
        (props['meta'] as Map<String, dynamic>)['properties'],
        <String, dynamic>{},
      );
      final rows = props['rows'] as Map<String, dynamic>;
      final cells =
          (rows['properties'] as Map<String, dynamic>)['cells']
              as Map<String, dynamic>;
      expect(cells['items'], <String, dynamic>{'type': 'string'});
    });

    test('keeps numeric/length bounds but drops default', () {
      final schema = <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'timeout_seconds': <String, dynamic>{
            'type': 'integer',
            'description': 'Optional timeout in seconds.',
            'default': 300,
            'minimum': -1,
            'maximum': 3600,
          },
        },
        'required': <String>['timeout_seconds'],
      };

      final cleaned = ChatApiService.debugCleanSchemaForGemini(schema);
      final timeout =
          (cleaned['properties'] as Map<String, dynamic>)['timeout_seconds']
              as Map<String, dynamic>;
      expect(timeout.containsKey('default'), isFalse);
      expect(timeout['minimum'], -1);
      expect(timeout['maximum'], 3600);
      expect(timeout['description'], 'Optional timeout in seconds.');
    });
  });

  group('OpenAI compatibility cleanup', () {
    test('keeps additionalProperties, bounds, default and format', () {
      final mcpTool = <String, dynamic>{
        'type': 'function',
        'function': <String, dynamic>{
          'name': 'mcp_click',
          'description': 'Chrome DevTools click',
          'parameters': <String, dynamic>{
            r'$schema': 'http://json-schema.org/draft-07/schema#',
            'type': 'object',
            'properties': <String, dynamic>{
              'pageId': <String, dynamic>{
                'type': 'number',
                'minimum': 1,
                'description': 'Targets a specific page by ID.',
              },
              'cursor': <String, dynamic>{'type': 'string', 'format': 'uuid'},
              'timeout': <String, dynamic>{
                'type': 'integer',
                'default': 30,
                'minimum': -1,
                'maximum': 600,
              },
              'target': <String, dynamic>{
                'type': 'object',
                'properties': <String, dynamic>{
                  'x': <String, dynamic>{'type': 'number', 'maximum': 3840},
                },
                'additionalProperties': <String, dynamic>{'type': 'string'},
              },
            },
            'required': <String>['pageId'],
          },
        },
      };

      final cleaned = ChatApiService.debugCleanToolsForCompatibility(
        <Map<String, dynamic>>[
          GenerateImageTool.definition(),
          mcpTool,
          <String, dynamic>{
            'type': 'function',
            'function': <String, dynamic>{
              'name': 'repair_me',
              'description': 'Array without items',
              'parameters': <String, dynamic>{
                'type': 'object',
                'properties': <String, dynamic>{
                  'tags': <String, dynamic>{'type': 'array'},
                },
              },
            },
          },
        ],
      );

      final generateParams =
          (cleaned[0]['function'] as Map<String, dynamic>)['parameters']
              as Map<String, dynamic>;
      expect(generateParams['additionalProperties'], isFalse);

      final mcpParams =
          (cleaned[1]['function'] as Map<String, dynamic>)['parameters']
              as Map<String, dynamic>;
      expect(mcpParams[r'$schema'], isNotNull);
      expect(_containsKeyDeep(mcpParams, 'additionalProperties'), isTrue);
      final mcpProps = mcpParams['properties'] as Map<String, dynamic>;
      expect((mcpProps['pageId'] as Map<String, dynamic>)['minimum'], 1);
      expect((mcpProps['cursor'] as Map<String, dynamic>)['format'], 'uuid');
      final timeout = mcpProps['timeout'] as Map<String, dynamic>;
      expect(timeout['default'], 30);
      expect(timeout['minimum'], -1);
      expect(timeout['maximum'], 600);
      final target = mcpProps['target'] as Map<String, dynamic>;
      expect(target['additionalProperties'], <String, dynamic>{
        'type': 'string',
      });
      expect(
        ((target['properties'] as Map<String, dynamic>)['x']
            as Map<String, dynamic>)['maximum'],
        3840,
      );

      final repairedParams =
          (cleaned[2]['function'] as Map<String, dynamic>)['parameters']
              as Map<String, dynamic>;
      expect(
        ((repairedParams['properties'] as Map<String, dynamic>)['tags']
            as Map<String, dynamic>)['items'],
        <String, dynamic>{'type': 'string'},
      );
    });
  });

  group('Gemini transport request body', () {
    for (final stream in <bool>[false, true]) {
      final mode = stream ? 'stream' : 'non-stream';
      test(
        '$mode strips unsupported keywords from functionDeclarations',
        () async {
          final server = _Server(
            sse: stream,
            payload: _geminiTextPayload('ok'),
          );
          await server.start();
          addTearDown(server.stop);

          final chunks = await ChatApiService.sendMessageStream(
            config: _config(
              baseUrl: server.baseUrl,
              kind: ProviderKind.google,
              modelId: 'gemini-test',
            ),
            modelId: 'gemini-test',
            messages: const <Map<String, dynamic>>[
              {'role': 'user', 'content': 'draw a cat'},
            ],
            tools: <Map<String, dynamic>>[
              GenerateImageTool.definition(),
              _nestedTool(),
            ],
            stream: stream,
            requestId: 'gemini-schema-$mode',
          ).toList();

          expect(chunks, isNotEmpty);
          expect(server.bodies, hasLength(1));
          final body = server.bodies.single;
          final tools = body['tools'] as List<dynamic>;
          expect(tools, hasLength(1));
          final decls =
              ((tools.single as Map)['function_declarations'] as List<dynamic>)
                  .cast<Map<String, dynamic>>();
          final byName = <String, Map<String, dynamic>>{
            for (final decl in decls) decl['name'] as String: decl,
          };
          expect(
            byName.keys,
            containsAll(<String>['generate_image', 'nested_tool']),
          );

          for (final decl in decls) {
            expect(
              _containsKeyDeep(decl['parameters'], 'additionalProperties'),
              isFalse,
              reason: '${decl['name']} still carries additionalProperties',
            );
            expect(
              _containsKeyDeep(decl['parameters'], 'default'),
              isFalse,
              reason: '${decl['name']} still carries default',
            );
            expect(
              _containsKeyDeep(decl['parameters'], 'format'),
              isFalse,
              reason: '${decl['name']} still carries format',
            );
          }

          final genParams =
              byName['generate_image']!['parameters'] as Map<String, dynamic>;
          expect(genParams['required'], <String>['prompt']);
          final genProps = genParams['properties'] as Map<String, dynamic>;
          expect(
            genProps.keys,
            containsAll(<String>['prompt', 'images', 'aspect_ratio']),
          );
          expect(
            (genProps['images'] as Map<String, dynamic>)['items'],
            <String, dynamic>{'type': 'string'},
          );
          expect(
            (genProps['aspect_ratio'] as Map<String, dynamic>)['enum'],
            GenerateImageTool.aspectRatios,
          );
          expect((genProps['prompt'] as Map<String, dynamic>)['minLength'], 1);
          expect(
            (genProps['prompt'] as Map<String, dynamic>)['maxLength'],
            4000,
          );

          final nestedParams =
              byName['nested_tool']!['parameters'] as Map<String, dynamic>;
          final todos =
              (nestedParams['properties'] as Map<String, dynamic>)['todos']
                  as Map<String, dynamic>;
          expect(todos['maxItems'], 50);
          final todoItem = todos['items'] as Map<String, dynamic>;
          final todoItemProps = todoItem['properties'] as Map<String, dynamic>;
          expect(todoItemProps['status'], <String, dynamic>{'type': 'string'});
          expect(
            (todoItemProps['content'] as Map<String, dynamic>)['maxLength'],
            2000,
          );
        },
      );
    }
  });

  group('OpenAI Chat Completions transport', () {
    test(
      'preserves additionalProperties and numeric bounds in request body',
      () async {
        final server = _Server(sse: false, payload: _openAiTextPayload('ok'));
        await server.start();
        addTearDown(server.stop);

        await ChatApiService.sendMessageStream(
          config: _config(
            baseUrl: server.baseUrl,
            kind: ProviderKind.openai,
            modelId: 'gpt-test',
          ),
          modelId: 'gpt-test',
          messages: const <Map<String, dynamic>>[
            {'role': 'user', 'content': 'hi'},
          ],
          tools: <Map<String, dynamic>>[
            GenerateImageTool.definition(),
            _nestedTool(),
            <String, dynamic>{
              'type': 'function',
              'function': <String, dynamic>{
                'name': 'mcp_dict',
                'description': 'Dictionary argument tool',
                'parameters': <String, dynamic>{
                  'type': 'object',
                  'properties': <String, dynamic>{
                    'headers': <String, dynamic>{
                      'type': 'object',
                      'additionalProperties': <String, dynamic>{
                        'type': 'string',
                      },
                    },
                    'pageId': <String, dynamic>{
                      'type': 'number',
                      'minimum': 1,
                      'maximum': 10,
                    },
                  },
                },
              },
            },
          ],
          stream: false,
          requestId: 'openai-schema-preserve',
        ).toList();

        expect(server.bodies, hasLength(1));
        final tools = (server.bodies.single['tools'] as List<dynamic>)
            .cast<Map<String, dynamic>>();
        final byName = <String, Map<String, dynamic>>{};
        for (final tool in tools) {
          final fn = tool['function'];
          if (fn is Map) {
            final map = Map<String, dynamic>.from(fn);
            final name = map['name']?.toString();
            if (name != null) byName[name] = map;
          }
        }

        final genParams =
            byName['generate_image']!['parameters'] as Map<String, dynamic>;
        expect(genParams['additionalProperties'], isFalse);

        final mcpParams =
            byName['mcp_dict']!['parameters'] as Map<String, dynamic>;
        final mcpProps = mcpParams['properties'] as Map<String, dynamic>;
        expect(
          (mcpProps['headers'] as Map<String, dynamic>)['additionalProperties'],
          <String, dynamic>{'type': 'string'},
        );
        final pageId = mcpProps['pageId'] as Map<String, dynamic>;
        expect(pageId['minimum'], 1);
        expect(pageId['maximum'], 10);

        // Structural repair still runs, but Gemini-only stripping does not:
        // defaults and format on the nested tool survive.
        final nestedParams =
            byName['nested_tool']!['parameters'] as Map<String, dynamic>;
        expect(_containsKeyDeep(nestedParams, 'additionalProperties'), isTrue);
        expect(_containsKeyDeep(nestedParams, 'default'), isTrue);
        expect(_containsKeyDeep(nestedParams, 'format'), isTrue);
      },
    );
  });

  group('Gemini schema nullable/anyOf normalization', () {
    test('flattens nullable anyOf and type lists into nullable schema', () {
      final cleaned = ChatApiService.debugCleanSchemaForGemini(
        <String, dynamic>{
          'type': 'object',
          'properties': <String, dynamic>{
            'note': <String, dynamic>{
              'description': 'Optional note',
              'anyOf': <Map<String, dynamic>>[
                <String, dynamic>{'type': 'string', 'maxLength': 50},
                <String, dynamic>{'type': 'null'},
              ],
            },
            'count': <String, dynamic>{
              'type': <String>['integer', 'null'],
              'minimum': 1,
            },
            'choice': <String, dynamic>{
              'anyOf': <Map<String, dynamic>>[
                <String, dynamic>{'type': 'string'},
                <String, dynamic>{'type': 'integer'},
              ],
            },
          },
        },
      );

      final props = cleaned['properties'] as Map<String, dynamic>;
      final note = props['note'] as Map<String, dynamic>;
      expect(note['type'], 'string');
      expect(note['nullable'], isTrue);
      expect(note['maxLength'], 50);
      expect(note['description'], 'Optional note');
      expect(note.containsKey('anyOf'), isFalse);

      final count = props['count'] as Map<String, dynamic>;
      expect(count['type'], 'integer');
      expect(count['nullable'], isTrue);
      expect(count['minimum'], 1);

      final choice = props['choice'] as Map<String, dynamic>;
      expect(choice.containsKey('anyOf'), isFalse);
    });

    test('vertexAI flag accepts pattern stripping and string enum rules', () {
      final cleaned = ChatApiService.debugCleanSchemaForGemini(
        <String, dynamic>{
          'type': 'object',
          'properties': <String, dynamic>{
            'id': <String, dynamic>{'type': 'string', 'pattern': r'^[a-z]+$'},
            'flag': <String, dynamic>{
              'type': 'string',
              'enum': <dynamic>['a', true],
            },
            'level': <String, dynamic>{
              'type': 'integer',
              'enum': <dynamic>[1, 2],
            },
          },
        },
        vertexAI: true,
      );
      final props = cleaned['properties'] as Map<String, dynamic>;
      expect(
        (props['id'] as Map<String, dynamic>).containsKey('pattern'),
        isFalse,
      );
      expect((props['flag'] as Map<String, dynamic>)['enum'], <String>[
        'a',
        'true',
      ]);
      final level = props['level'] as Map<String, dynamic>;
      expect(level['type'], 'integer');
      expect(level.containsKey('enum'), isFalse);
    });
  });
}
