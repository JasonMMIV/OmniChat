import 'package:flutter/foundation.dart';

import 'dart:convert';

import 'package:mcp_client/mcp_client.dart' as mcp;

import '../../providers/mcp_provider.dart';
import '../api/vision_image_codec.dart';
import '../chat/chat_service.dart';
import '../../providers/assistant_provider.dart';
import 'image_search/image_search_server.dart';
import 'mcp_image_limits.dart';

/// P3-1: a base64 image payload returned by an MCP tool (e.g. a Playwright
/// screenshot) — persisted by the tool handler, not inlined into the text.
class McpImagePayload {
  const McpImagePayload({required this.mimeType, required this.base64});
  final String mimeType;
  final String base64;
}

/// Text + image payloads of one MCP tool call.
class McpToolCallText {
  const McpToolCallText(this.text, this.images);
  final String text;
  final List<McpImagePayload> images;
}

/// Phase 1 §2.4: flatten one MCP `CallToolResult` into text + image payloads.
///
/// Shared by [McpToolService] and the Phase 2 `ScopedMcpPool` so both paths
/// treat `isError: true` results and binary resources identically:
/// * `isError` content is preserved as normal text (the connection is alive);
/// * a base64 `image/*` resource becomes an [McpImagePayload];
/// * any other `blob` becomes a readable size summary instead of a giant
///   base64 string or a bare `resource: uri`.
McpToolCallText extractMcpCallOutput(mcp.CallToolResult res) {
  final buf = StringBuffer();
  final images = <McpImagePayload>[];

  for (final c in res.content) {
    try {
      if (c is mcp.TextContent) {
        if (c.text.trim().isNotEmpty) buf.writeln(c.text);
        continue;
      }
      if (c is mcp.ResourceContent) {
        final text = (c.text ?? '').toString();
        final hasText = text.trim().isNotEmpty;
        if (hasText) buf.writeln(text);
        final blob = (c.blob ?? '').toString();
        final mime = (c.mimeType ?? '').toString();
        if (blob.isNotEmpty) {
          if (mime.startsWith('image/')) {
            // Reject oversized payloads BEFORE building a data-URI / decoding
            // bytes: the model gets a bounded size note instead. A text + image
            // resource keeps both the text and the image decision.
            final approx = approxBase64Bytes(blob);
            if (approx <= 0 || approx > VisionImageCodec.defaultMaxRawBytes) {
              buf.writeln(
                '[image omitted: too large '
                '(~${approxMegabyteCeiling(approx)} MB)]',
              );
            } else {
              images.add(McpImagePayload(mimeType: mime, base64: blob));
            }
          } else if (!hasText) {
            buf.writeln(
              '[Binary resource ${c.uri}: ${mime.isEmpty ? 'application/octet-stream' : mime}, '
              '~${approxBase64Bytes(blob)} bytes, not displayable]',
            );
          }
          continue;
        }
        if (!hasText && c.uri.isNotEmpty) buf.writeln('resource: ${c.uri}');
        continue;
      }
      if (c is mcp.ImageContent) {
        final data = (c.data ?? '').toString();
        if (data.isNotEmpty) {
          final approx = approxBase64Bytes(data);
          if (approx <= 0 || approx > VisionImageCodec.defaultMaxRawBytes) {
            buf.writeln(
              '[image omitted: too large '
              '(~${approxMegabyteCeiling(approx)} MB)]',
            );
          } else {
            images.add(McpImagePayload(mimeType: c.mimeType, base64: data));
          }
          continue;
        }
        final url = (c.url ?? '').toString();
        final mime = c.mimeType;
        buf.writeln('[image:${url.isNotEmpty ? url : mime}]');
        continue;
      }
      // Dynamic accessors some adapters expose.
      final dynamic dyn = c;
      try {
        final text = dyn.text as String?;
        if (text != null && text.trim().isNotEmpty) {
          buf.writeln(text);
          continue;
        }
      } catch (_) {}
      try {
        final uri = dyn.uri as String?;
        if (uri != null && uri.isNotEmpty) {
          buf.writeln('resource: $uri');
          continue;
        }
      } catch (_) {}
      try {
        final json = (dyn.toJson as dynamic).call();
        buf.writeln(const JsonEncoder.withIndent('  ').convert(json));
        continue;
      } catch (_) {}
      final fallback = c.toString();
      if (!fallback.startsWith('Instance of')) buf.writeln(fallback);
    } catch (_) {
      // A single unparseable content item must not lose the rest.
    }
  }

  if (res.isError == true && buf.isEmpty) {
    buf.writeln(
      'The MCP server reported an error (isError: true) with no text content.',
    );
  }
  return McpToolCallText(buf.toString().trim(), images);
}

class McpToolService extends ChangeNotifier {
  McpToolService();

  /// Resolve which connected servers should receive [toolName], applying the
  /// scoped legacy alias for the built-in image search server
  /// (`image_search` → `illustrate`). Pure function so the routing rules stay
  /// unit-testable without provider fakes.
  @visibleForTesting
  static ({String name, List<McpServerConfig> servers}) resolveCallTarget({
    required Iterable<McpServerConfig> connectedServers,
    required Set<String> selected,
    required String toolName,
  }) {
    var effectiveName = toolName;
    var candidates = connectedServers
        .where((s) => selected.contains(s.id))
        .where((s) => s.tools.any((t) => t.enabled && t.name == effectiveName))
        .toList();

    // Scoped legacy fallback: only the built-in image search server accepts
    // the pre-rename name `image_search` (→ `illustrate`). Third-party servers
    // that happen to expose a tool with the same name are NOT hijacked.
    if (candidates.isEmpty &&
        toolName == ImageSearchMcpServerEngine.legacyToolName) {
      effectiveName = ImageSearchMcpServerEngine.toolName;
      candidates = connectedServers
          .where((s) => selected.contains(s.id))
          .where(
            (s) =>
                s.id == McpProvider.builtinImageSearchServerId &&
                s.tools.any((t) => t.enabled && t.name == effectiveName),
          )
          .toList();
    }

    return (name: effectiveName, servers: candidates);
  }

  List<McpToolConfig> listAvailableToolsForConversation(
    McpProvider mcpProvider,
    ChatService chat,
    String conversationId,
  ) {
    final selected = chat.getConversationMcpServers(conversationId).toSet();
    return mcpProvider.getEnabledToolsForServers(selected);
  }

  List<McpToolConfig> listAvailableToolsForAssistant(
    McpProvider mcpProvider,
    AssistantProvider assistants,
    String? assistantId,
  ) {
    final a = (assistantId != null)
        ? assistants.getById(assistantId)
        : assistants.currentAssistant;
    final selected = (a?.mcpServerIds ?? const <String>[]).toSet();
    return mcpProvider.getEnabledToolsForServers(selected);
  }

  Future<mcp.CallToolResult?> callToolForConversation(
    McpProvider mcpProvider,
    ChatService chat, {
    required String conversationId,
    required String toolName,
    Map<String, dynamic> arguments = const {},
  }) async {
    final selected = chat.getConversationMcpServers(conversationId).toSet();
    // debugPrint('[MCP/Call/Select] convo=$conversationId tool=$toolName selectedServers=${selected.join(',')}');
    if (selected.isEmpty) return null;

    // Find a server that has this tool enabled
    final connected = mcpProvider.connectedServers
        .where((s) => selected.contains(s.id))
        .toList();
    // debugPrint('[MCP/Call/Select] connectedAndSelected=${connected.map((s)=>s.id).join(',')}');
    for (final s in connected) {
      final has = s.tools.any((t) => t.enabled && t.name == toolName);
      if (has) {
        // debugPrint('[MCP/Call/Select] using server=${s.id} name=${s.name} transport=${s.transport.name}');
        return await mcpProvider.callTool(s.id, toolName, arguments);
      }
    }
    return null;
  }

  // Convenience: call tool and flatten result contents to plain text
  Future<String> callToolTextForConversation(
    McpProvider mcpProvider,
    ChatService chat, {
    required String conversationId,
    required String toolName,
    Map<String, dynamic> arguments = const {},
  }) async {
    // Attempt call via selected server
    final selected = chat.getConversationMcpServers(conversationId).toSet();
    final connected = mcpProvider.connectedServers
        .where((s) => selected.contains(s.id))
        .toList();
    mcp.CallToolResult? res;
    McpServerConfig? usedServer;
    for (final s in connected) {
      final has = s.tools.any((t) => t.enabled && t.name == toolName);
      if (!has) continue;
      usedServer = s;
      res = await mcpProvider.callTool(s.id, toolName, arguments);
      break;
    }
    if (res == null) {
      if (usedServer != null) {
        final errMsg = mcpProvider.errorFor(usedServer.id) ?? 'Unknown error';
        final schema = usedServer.tools
            .firstWhere((t) => t.name == toolName)
            .schema;
        return _renderToolErrorForModel(
          serverName: usedServer.name,
          toolName: toolName,
          arguments: arguments,
          errorMessage: errMsg,
          schema: schema,
        );
      }
      return '';
    }
    // One shared flattening implementation (Phase 1 §2.4); text-only callers
    // still get a marker for base64 screenshots instead of dropping them.
    final out = extractMcpCallOutput(res);
    final buf = StringBuffer(out.text);
    for (final image in out.images) {
      buf.writeln('[image:${image.mimeType}]');
    }
    return buf.toString().trim();
  }

  /// P3-1: detailed MCP call result — flattened text plus any base64 image
  /// payloads (e.g. Playwright screenshots) for the caller to persist.
  Future<McpToolCallText> callToolDetailedForAssistant(
    McpProvider mcpProvider,
    AssistantProvider assistants, {
    required String? assistantId,
    required String toolName,
    Map<String, dynamic> arguments = const {},
  }) async {
    // try servers selected for the assistant
    final a = (assistantId != null)
        ? assistants.getById(assistantId)
        : assistants.currentAssistant;
    final selected = (a?.mcpServerIds ?? const <String>[]).toSet();
    if (selected.isEmpty) return const McpToolCallText('', []);

    final target = resolveCallTarget(
      connectedServers: mcpProvider.connectedServers,
      selected: selected,
      toolName: toolName,
    );
    final effectiveName = target.name;
    final candidates = target.servers;

    for (final server in candidates) {
      final res = await mcpProvider.callTool(
        server.id,
        effectiveName,
        arguments,
      );
      if (res == null) {
        final errMsg = mcpProvider.errorFor(server.id) ?? 'Unknown error';
        // Use effectiveName: after legacy routing the server only lists the
        // new name — firstWhere(oldName) would throw and lose the structured
        // self-correcting tool error.
        final schema = server.tools
            .firstWhere((t) => t.name == effectiveName)
            .schema;
        return McpToolCallText(
          _renderToolErrorForModel(
            serverName: server.name,
            toolName: effectiveName,
            arguments: arguments,
            errorMessage: errMsg,
            schema: schema,
          ),
          const [],
        );
      }
      return extractMcpCallOutput(res);
    }
    return const McpToolCallText('', []);
  }

  /// Convenience: text-only variant of [callToolDetailedForAssistant].
  Future<String> callToolTextForAssistant(
    McpProvider mcpProvider,
    AssistantProvider assistants, {
    required String? assistantId,
    required String toolName,
    Map<String, dynamic> arguments = const {},
  }) async {
    return (await callToolDetailedForAssistant(
      mcpProvider,
      assistants,
      assistantId: assistantId,
      toolName: toolName,
      arguments: arguments,
    )).text;
  }

  String _renderToolErrorForModel({
    required String serverName,
    required String toolName,
    required Map<String, dynamic> arguments,
    required String errorMessage,
    Map<String, dynamic>? schema,
  }) {
    // Provide a concise JSON for the model to self-correct and retry
    final map = <String, dynamic>{
      'type': 'tool_error',
      'error': 'invalid_arguments',
      'message': errorMessage,
      'tool': toolName,
      'server': serverName,
      'lastArguments': arguments,
      if (schema != null && schema.isNotEmpty) 'parametersSchema': schema,
      'instruction': 'Revise arguments to satisfy parametersSchema, then call the same tool again.',
    };
    return const JsonEncoder.withIndent('  ').convert(map);
  }
}
