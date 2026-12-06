import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/services/mcp/mcp_arg_repair.dart';

void main() {
  group('repairMcpToolArguments (Phase 1 §2.2)', () {
    test('never invents a value for an absent optional field', () {
      final schema = <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'url': <String, dynamic>{'type': 'string'},
          'timeout': <String, dynamic>{
            'type': 'integer',
            'default': 30000,
          },
          'format': <String, dynamic>{
            'type': 'string',
            'enum': <String>['markdown', 'html'],
          },
        },
      };
      final repaired = repairMcpToolArguments(<String, dynamic>{
        'url': 'https://example.com',
      }, schema);
      expect(repaired, <String, dynamic>{'url': 'https://example.com'});
    });

    test('a string-typed field is never coerced', () {
      final schema = <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'count': <String, dynamic>{'type': 'string'},
          'flag': <String, dynamic>{'type': 'string'},
          'opts': <String, dynamic>{'type': 'string'},
          'maybe': <String, dynamic>{
            'type': <String>['string', 'null'],
          },
        },
      };
      final args = <String, dynamic>{
        'count': '123',
        'flag': 'true',
        'opts': '{}',
        'maybe': '123',
      };
      expect(repairMcpToolArguments(args, schema), args);
    });

    test('integer and number strings convert, maximum clamps', () {
      final schema = <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'pageId': <String, dynamic>{'type': 'integer', 'maximum': 3},
          'ratio': <String, dynamic>{'type': 'number'},
        },
      };
      final repaired = repairMcpToolArguments(<String, dynamic>{
        'pageId': '9',
        'ratio': '1.5',
      }, schema);
      expect(repaired['pageId'], 3);
      expect(repaired['ratio'], 1.5);
    });

    test('boolean strings convert (case-insensitive)', () {
      final schema = <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'includeSnapshot': <String, dynamic>{'type': 'boolean'},
          'dblClick': <String, dynamic>{'type': 'boolean'},
        },
      };
      final repaired = repairMcpToolArguments(<String, dynamic>{
        'includeSnapshot': 'TRUE',
        'dblClick': 'false',
      }, schema);
      expect(repaired['includeSnapshot'], isTrue);
      expect(repaired['dblClick'], isFalse);
    });

    test('JSON-encoded array/object strings are restored', () {
      final schema = <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'text': <String, dynamic>{
            'type': 'array',
            'items': <String, dynamic>{'type': 'string'},
          },
          'elements': <String, dynamic>{
            'type': 'array',
            'items': <String, dynamic>{
              'type': 'object',
              'properties': <String, dynamic>{
                'uid': <String, dynamic>{'type': 'string'},
              },
            },
          },
          'filter': <String, dynamic>{'type': 'object'},
        },
      };
      final repaired = repairMcpToolArguments(<String, dynamic>{
        'text': '["a","b"]',
        'elements': '[{"uid":"1"}]',
        'filter': '{"x":1}',
      }, schema);
      expect(repaired['text'], <String>['a', 'b']);
      expect(repaired['elements'], <dynamic>[
        <String, dynamic>{'uid': '1'},
      ]);
      expect(repaired['filter'], <String, dynamic>{'x': 1});
    });

    test('decoded JSON structures are repaired recursively', () {
      final schema = <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'elements': <String, dynamic>{
            'type': 'array',
            'items': <String, dynamic>{
              'type': 'object',
              'properties': <String, dynamic>{
                'pageId': <String, dynamic>{'type': 'integer'},
              },
            },
          },
          'filter': <String, dynamic>{
            'type': 'object',
            'properties': <String, dynamic>{
              'timeout': <String, dynamic>{'type': 'integer'},
            },
          },
        },
      };
      final repaired = repairMcpToolArguments(<String, dynamic>{
        'elements': '[{"pageId":"7"}]',
        'filter': '{"timeout":"5"}',
      }, schema);
      final element =
          (repaired['elements'] as List).first as Map<String, dynamic>;
      expect(element['pageId'], 7);
      expect((repaired['filter'] as Map<String, dynamic>)['timeout'], 5);
    });

    test('invalid JSON strings are left alone for the server to reject', () {
      final schema = <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'text': <String, dynamic>{'type': 'array'},
        },
      };
      expect(
        repairMcpToolArguments(<String, dynamic>{'text': '[oops'}, schema),
        <String, dynamic>{'text': '[oops'},
      );
    });

    test('nullable unions are resolved to the non-null branch', () {
      final schema = <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'pageId': <String, dynamic>{
            'anyOf': <dynamic>[
              <String, dynamic>{'type': 'null'},
              <String, dynamic>{'type': 'integer'},
            ],
          },
        },
      };
      final repaired = repairMcpToolArguments(<String, dynamic>{
        'pageId': '2',
      }, schema);
      expect(repaired['pageId'], 2);
    });

    test('a union that accepts string disables numeric coercion', () {
      final schema = <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'value': <String, dynamic>{
            'oneOf': <dynamic>[
              <String, dynamic>{'type': 'string'},
              <String, dynamic>{'type': 'integer'},
            ],
          },
        },
      };
      final repaired = repairMcpToolArguments(<String, dynamic>{
        'value': '123',
      }, schema);
      expect(repaired['value'], '123');
    });

    test('nested objects are repaired without touching unknown keys', () {
      final schema = <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'elements': <String, dynamic>{
            'type': 'array',
            'items': <String, dynamic>{
              'type': 'object',
              'properties': <String, dynamic>{
                'pageId': <String, dynamic>{'type': 'integer'},
              },
            },
          },
        },
      };
      final repaired = repairMcpToolArguments(<String, dynamic>{
        'unknown': 'kept',
        'elements': <dynamic>[
          <String, dynamic>{'pageId': '7', 'extra': true},
        ],
      }, schema);
      expect(repaired['unknown'], 'kept');
      expect((repaired['elements'] as List).first, <String, dynamic>{
        'pageId': 7,
        'extra': true,
      });
    });

    test('maxDepth stops recursion before a too-deep scalar is coerced', () {
      Map<String, dynamic> chain(int depth) => <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'child': depth == 0
              ? <String, dynamic>{'type': 'integer'}
              : chain(depth - 1),
        },
      };

      Map<String, dynamic> value(int depth) => depth == 0
          ? <String, dynamic>{'child': '5'}
          : <String, dynamic>{'child': value(depth - 1)};

      // Depth 5 reaches the scalar exactly at the limit.
      final repaired = repairMcpToolArguments(
        value(5),
        chain(5),
        maxDepth: 5,
      );
      dynamic cursor = repaired;
      for (var i = 0; i < 5; i++) {
        cursor = (cursor as Map<String, dynamic>)['child'];
      }
      // Depth >= maxDepth returns the value untouched.
      expect((cursor as Map<String, dynamic>)['child'], '5');
    });

    test('a self-referencing schema terminates', () {
      final schema = <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{},
      };
      final props = schema['properties'] as Map<String, dynamic>;
      props['self'] = schema;
      final args = <String, dynamic>{
        'self': <String, dynamic>{'self': <String, dynamic>{}},
      };
      final repaired = repairMcpToolArguments(args, schema);
      expect(repaired, isA<Map<String, dynamic>>());
    });
  });
}
