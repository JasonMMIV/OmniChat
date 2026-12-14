import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/features/home/services/tool_handler_service.dart';

/// A representative slice of the `chrome-devtools-mcp@1.15.0` schema: required
/// `pageId` (number), optional nullable fields, and a nested form element.
Map<String, dynamic> _chromeDevToolsClickSchema() => <String, dynamic>{
  r'$schema': 'http://json-schema.org/draft-07/schema#',
  'type': 'object',
  'properties': <String, dynamic>{
    'pageId': <String, dynamic>{
      'type': <String>['number', 'null'],
      'minimum': 1,
      'description': 'Targets a specific page by ID.',
    },
    'uid': <String, dynamic>{'type': 'string'},
    'dblClick': <String, dynamic>{'type': 'boolean', 'default': false},
    'includeSnapshot': <String, dynamic>{
      'anyOf': <dynamic>[
        <String, dynamic>{'type': 'null'},
        <String, dynamic>{'type': 'boolean'},
      ],
    },
    'target': <String, dynamic>{
      'oneOf': <dynamic>[
        <String, dynamic>{'type': 'null'},
        <String, dynamic>{
          'type': 'object',
          'properties': <String, dynamic>{
            'x': <String, dynamic>{'type': 'number', 'maximum': 3840},
          },
          'additionalProperties': <String, dynamic>{'type': 'string'},
        },
      ],
    },
  },
  'required': <String>['pageId', 'uid'],
};

/// A realistic multi-tool slice of the pinned `chrome-devtools-mcp@1.15.0`
/// schemas (page-scoped tools, nullable optionals, nested form elements).
Map<String, Map<String, dynamic>> _chromeDevToolsSnapshot() =>
    <String, Map<String, dynamic>>{
      'click': _chromeDevToolsClickSchema(),
      'new_page': <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'url': <String, dynamic>{'type': 'string'},
          'background': <String, dynamic>{
            'anyOf': <dynamic>[
              <String, dynamic>{'type': 'null'},
              <String, dynamic>{'type': 'boolean'},
            ],
          },
          'isolatedContext': <String, dynamic>{'type': 'string'},
          'timeout': <String, dynamic>{
            'type': <String>['integer', 'null'],
          },
        },
        'required': <String>['url'],
      },
      'fill_form': <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'pageId': <String, dynamic>{
            'type': <String>['number', 'null'],
          },
          'includeSnapshot': <String, dynamic>{
            'oneOf': <dynamic>[
              <String, dynamic>{'type': 'null'},
              <String, dynamic>{'type': 'boolean'},
            ],
          },
          'elements': <String, dynamic>{
            'type': 'array',
            'items': <String, dynamic>{
              'type': 'object',
              'properties': <String, dynamic>{
                'uid': <String, dynamic>{'type': 'string'},
                'value': <String, dynamic>{'type': 'string'},
              },
              'required': <String>['uid', 'value'],
            },
          },
        },
        'required': <String>['pageId', 'elements'],
      },
      'take_screenshot': <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'pageId': <String, dynamic>{
            'type': <String>['number', 'null'],
          },
          'format': <String, dynamic>{
            'enum': <String>['png', 'jpeg', 'webp'],
          },
          'fullPage': <String, dynamic>{
            'anyOf': <dynamic>[
              <String, dynamic>{'type': 'null'},
              <String, dynamic>{'type': 'boolean'},
            ],
          },
        },
        'required': <String>['pageId'],
      },
    };

void _expectNoNullTypes(dynamic node, ProviderKind kind) {
  if (node is List) {
    for (final item in node) {
      _expectNoNullTypes(item, kind);
    }
    return;
  }
  if (node is! Map) return;
  final map = node.cast<String, dynamic>();
  if (map.containsKey('type')) {
    expect(map['type'], isNot('null'), reason: '$kind left a null type');
  }
  expect(map.containsKey('anyOf'), isFalse, reason: '$kind kept anyOf');
  expect(map.containsKey('oneOf'), isFalse, reason: '$kind kept oneOf');
  for (final value in map.values) {
    _expectNoNullTypes(value, kind);
  }
}

void main() {
  group('sanitizeToolParametersForProvider (Phase 1 §2.3)', () {
    test('a real chrome-devtools multi-tool snapshot sanitizes for all 3 protocols', () {
      for (final kind in <ProviderKind>[
        ProviderKind.openai,
        ProviderKind.claude,
        ProviderKind.google,
      ]) {
        for (final entry in _chromeDevToolsSnapshot().entries) {
          final sanitized =
              ToolHandlerService.sanitizeToolParametersForProvider(
                entry.value,
                kind,
              );
          expect(
            sanitized['type'],
            'object',
            reason: '${kind.name}/${entry.key}',
          );
          _expectNoNullTypes(sanitized, kind);
        }
      }
    });

    test('nullable type arrays resolve to the non-null type', () {
      final sanitized = ToolHandlerService.sanitizeToolParametersForProvider(
        _chromeDevToolsClickSchema(),
        ProviderKind.openai,
      );
      final props = sanitized['properties'] as Map<String, dynamic>;
      expect((props['pageId'] as Map)['type'], 'number');
    });

    test('union branches skip the null variant', () {
      final sanitized = ToolHandlerService.sanitizeToolParametersForProvider(
        _chromeDevToolsClickSchema(),
        ProviderKind.claude,
      );
      final props = sanitized['properties'] as Map<String, dynamic>;
      expect((props['includeSnapshot'] as Map)['type'], 'boolean');
      expect((props['target'] as Map)['type'], 'object');
    });

    test('OpenAI/Claude keep numeric bounds and additionalProperties', () {
      for (final kind in <ProviderKind>[
        ProviderKind.openai,
        ProviderKind.claude,
        ProviderKind.neuralwatt,
      ]) {
        final sanitized = ToolHandlerService.sanitizeToolParametersForProvider(
          _chromeDevToolsClickSchema(),
          kind,
        );
        final props = sanitized['properties'] as Map<String, dynamic>;
        final pageId = props['pageId'] as Map;
        expect(pageId['minimum'], 1, reason: '$kind dropped minimum');
        final target = props['target'] as Map<String, dynamic>;
        expect(
          target.containsKey('additionalProperties'),
          isTrue,
          reason: '$kind dropped additionalProperties',
        );
      }
    });

    test('Google keeps its strict subset (no minimum/maximum/additional)', () {
      final sanitized = ToolHandlerService.sanitizeToolParametersForProvider(
        _chromeDevToolsClickSchema(),
        ProviderKind.google,
      );
      final props = sanitized['properties'] as Map<String, dynamic>;
      final pageId = props['pageId'] as Map;
      expect(pageId.containsKey('minimum'), isFalse);
      final target = props['target'] as Map<String, dynamic>;
      expect(target.containsKey('additionalProperties'), isFalse);
      // The schema still has a usable type and nested properties.
      expect(pageId['type'], 'number');
      expect(target['type'], 'object');
    });

    test('const becomes enum and schema metadata is dropped', () {
      final sanitized = ToolHandlerService.sanitizeToolParametersForProvider(
        <String, dynamic>{
          r'$schema': 'http://json-schema.org/draft-07/schema#',
          'type': 'object',
          'properties': <String, dynamic>{
            'action': <String, dynamic>{'const': 'accept'},
          },
        },
        ProviderKind.openai,
      );
      expect(sanitized.containsKey(r'$schema'), isFalse);
      final action =
          (sanitized['properties'] as Map<String, dynamic>)['action'] as Map;
      expect(action['enum'], <String>['accept']);
      expect(action.containsKey('const'), isFalse);
    });
  });
}
