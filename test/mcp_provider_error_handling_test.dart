import 'package:flutter_test/flutter_test.dart';
import 'package:OmniChat/core/services/api/vision_image_codec.dart';
import 'package:mcp_client/mcp_client.dart' as mcp;

import 'package:OmniChat/core/providers/mcp_provider.dart';
import 'package:OmniChat/core/services/mcp/mcp_tool_service.dart';

void main() {
  group('isMcpTransportFailure (Phase 1 §2.4)', () {
    test('JSON-RPC error responses keep the connection alive', () {
      expect(
        isMcpTransportFailure(
          const mcp.McpError('invalid params', code: -32602),
        ),
        isFalse,
      );
      expect(
        isMcpTransportFailure(
          const mcp.McpError('method not found', code: -32601),
        ),
        isFalse,
      );
      expect(
        isMcpTransportFailure(const mcp.McpError('internal', code: -32603)),
        isFalse,
      );
    });

    test('transport errors reconnect', () {
      expect(
        isMcpTransportFailure(const mcp.McpError('Transport disconnected')),
        isTrue,
      );
      expect(
        isMcpTransportFailure(
          const mcp.McpError('Request timed out: tools/call'),
        ),
        isTrue,
      );
      expect(
        isMcpTransportFailure(
          const mcp.McpError('Failed to send request: closed'),
        ),
        isTrue,
      );
      expect(isMcpTransportFailure(Exception('socket closed')), isTrue);
    });
  });

  group('extractMcpCallOutput (Phase 1 §2.4)', () {
    test(
      'preserves isError text instead of reporting a connection failure',
      () {
        final out = extractMcpCallOutput(
          mcp.CallToolResult(<mcp.Content>[
            mcp.TextContent(text: 'Element uid-3 not found'),
          ], isError: true),
        );
        expect(out.text, 'Element uid-3 not found');
        expect(out.images, isEmpty);
      },
    );

    test('an empty isError result gets a standard message', () {
      final out = extractMcpCallOutput(
        mcp.CallToolResult(const <mcp.Content>[], isError: true),
      );
      expect(out.text, contains('isError: true'));
    });

    test('image blobs become payloads; other blobs become a size summary', () {
      final out = extractMcpCallOutput(
        mcp.CallToolResult(<mcp.Content>[
          mcp.ResourceContent(
            uri: 'shot://1',
            blob: 'aGVsbG8=',
            mimeType: 'image/png',
          ),
          mcp.ResourceContent(
            uri: 'file://report.pdf',
            blob: 'aGVsbG8=',
            mimeType: 'application/pdf',
          ),
        ]),
      );
      expect(out.images, hasLength(1));
      expect(out.images.first.mimeType, 'image/png');
      expect(out.text, contains('[Binary resource file://report.pdf'));
      expect(out.text, contains('application/pdf'));
    });

    test('URL images keep the legacy marker', () {
      final out = extractMcpCallOutput(
        mcp.CallToolResult(<mcp.Content>[
          mcp.ImageContent(
            url: 'https://example.com/a.png',
            mimeType: 'image/png',
          ),
        ]),
      );
      expect(out.text, '[image:https://example.com/a.png]');
      expect(out.images, isEmpty);
    });

    test('a text + image resource keeps both the text and the image', () {
      final out = extractMcpCallOutput(
        mcp.CallToolResult(<mcp.Content>[
          mcp.ResourceContent(
            uri: 'shot://dual',
            text: 'caption for the shot',
            blob: 'aGVsbG8=',
            mimeType: 'image/png',
          ),
        ]),
      );

      expect(out.text, contains('caption for the shot'));
      expect(out.images, hasLength(1));
      expect(out.images.first.mimeType, 'image/png');
    });

    test('a text + oversized image resource keeps text and note', () {
      final charCount =
          ((VisionImageCodec.defaultMaxRawBytes + 1024) * 4 ~/ 3) + 8;

      final out = extractMcpCallOutput(
        mcp.CallToolResult(<mcp.Content>[
          mcp.ResourceContent(
            uri: 'shot://dual-big',
            text: 'caption',
            blob: 'A' * charCount,
            mimeType: 'image/png',
          ),
        ]),
      );

      expect(out.text, contains('caption'));
      expect(out.text, contains('[image omitted: too large'));
      expect(out.images, isEmpty);
    });

    test('oversized image payloads are omitted before reaching the model', () {
      final charCount =
          ((VisionImageCodec.defaultMaxRawBytes + 1024) * 4 ~/ 3) + 8;
      final oversized = 'A' * charCount;

      final out = extractMcpCallOutput(
        mcp.CallToolResult(<mcp.Content>[
          mcp.ResourceContent(
            uri: 'shot://big',
            blob: oversized,
            mimeType: 'image/png',
          ),
          mcp.ImageContent(data: oversized, mimeType: 'image/png'),
        ]),
      );

      expect(out.images, isEmpty);
      expect(out.text, contains('[image omitted: too large'));
      expect(out.text, contains(RegExp(r'~\d+ MB')));
      // The summary must never embed the payload itself.
      expect(out.text, isNot(contains('AAAAAAAAAA')));
    });
  });
}
