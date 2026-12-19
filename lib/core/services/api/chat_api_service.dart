import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:http_parser/http_parser.dart';

import '../../providers/settings_provider.dart';
import '../../providers/model_provider.dart';
import '../../models/message_usage.dart';
import '../../models/token_usage.dart';
import '../pricing/provider_usage_parser.dart';
import '../../../utils/sandbox_path_resolver.dart';
import '../../../utils/app_directories.dart';
import '../logging/flutter_logger.dart';
import '../network/dio_http_client.dart';
import 'google_service_account_auth.dart';
import '../../services/api_key_manager.dart';

import 'package:OmniChat/secrets/fallback.dart';

import '../../../utils/markdown_media_sanitizer.dart';
import '../../../utils/unicode_sanitizer.dart';
import '../../utils/reasoning_capabilities.dart';
import '../../utils/reasoning_overrides.dart';
import '../../utils/provider_url.dart';
import 'reasoning_wire.dart';
import 'reasoning_details_replay.dart';
import 'gemini_signature_scope.dart';
import 'builtin_tools.dart';
import 'opencode.dart';
import 'provider_request_headers.dart';
import 'provider_session_client.dart';
import 'stream_interruption.dart';
import 'stream_retry_policy.dart';
import 'transient_stream_error.dart';
import 'chat_stream_chunk.dart';
import 'tool_arguments_codec.dart';
import 'api_request_encoding.dart';
import 'image_generation_result.dart';
import 'image_generation_wire.dart';
import 'image_result_fetcher.dart';
import 'gemini_image_generation.dart';
import 'inline_media_budget.dart';
import 'model_override_values.dart';
import 'attachment_kind.dart';
import 'native_input_parts.dart';
import 'native_input_policy.dart';
import 'responses_media.dart';
import 'responses_media_support.dart';
import '../file/generated_image_store.dart';
import 'claude_max_tokens.dart';
import 'context_overflow.dart';
import 'openai_prompt_cache.dart';
import 'learned_context_windows.dart';
import 'learned_max_output_caps.dart';
import '../auth/codex_request.dart' show CodexMediaRequest;
import '../auth/oauth_http_client.dart';
import '../auth/oauth_pkce.dart';
import '../auth/provider_oauth_service.dart';
import '../auth/claude_oauth_request.dart';
import '../../models/provider_oauth.dart';
import '../agent/compaction/context_trim.dart';
import '../file/session_outputs.dart';
import '../file/tool_image_access_ledger.dart';
import '../mcp/mcp_screenshot_store.dart';
import '../model_catalog/model_catalog.dart';
import '../tools/tool_result_caps.dart';
import 'tool_result_images.dart';
import 'vision_image_codec.dart';
import 'vision_request_image_planner.dart';
export 'chat_stream_chunk.dart'
    show ChatStreamChunk, ToolCallInfo, ToolResultInfo, ToolCallHandler;

class ChatApiService {
  static const String _aihubmixAppCode = 'ZKRT3588';

  /// Test seam: when non-null, `_clientFor` returns this client instead of
  /// building the real Dio / OAuth stack. Tests only.
  @visibleForTesting
  static http.Client Function(ProviderConfig config)? debugClientFactory;

  /// Test seam: when non-null, upload clients (`ResponsesFiles` streaming
  /// upload) come from this factory. Tests only.
  @visibleForTesting
  static http.Client Function()? debugMediaUploadClientFactory;

  /// Per-requestId tracking of "has the parser yielded any visible chunk
  /// yet?" The L1 retry loop no longer gates retries on this flag (the
  /// zero-output gate was removed — see the retry loop in
  /// [sendMessageStream]); the map is kept as a test hook
  /// ([debugHasYielded]) and for observability.
  ///
  /// Entries are cleared in the `finally` of [sendMessageStream] so the
  /// map cannot grow unbounded across requests.
  static final Map<String, bool> _requestYieldedAnything = <String, bool>{};

  /// Mark a request as having yielded at least one visible chunk. Safe
  /// to call from any parser with the current request id; a missing /
  /// empty id is a no-op.
  static void _markYielded(String rid) {
    if (rid.isEmpty) return;
    _requestYieldedAnything[rid] = true;
  }

  /// Wraps a parser stream so that any visible chunk (content / reasoning
  /// / tool call / tool result) marks the request as "yielded" before
  /// being forwarded to the caller. The yielded markers feed
  /// [classifyStreamEndRecovery] (via [StreamAttemptFlags]) so the L1
  /// retry loop can distinguish a "clean finish after visible output"
  /// (e.g. `length` stop — normal completion) from a silent interruption.
  ///
  /// Status / retry chunks (those with [ChatStreamChunk.errorKind] set)
  /// do NOT flip the yielded flag — they are emitted by the retry loop
  /// itself and do not represent provider progress.
  static Stream<ChatStreamChunk> _trackYielded(
    Stream<ChatStreamChunk> source,
    String rid,
    StreamAttemptFlags flags,
  ) async* {
    await for (final chunk in source) {
      if (chunk.errorKind == null) {
        if (chunk.content.isNotEmpty) {
          _markYielded(rid);
          flags.yieldedText = true;
        }
        if ((chunk.reasoning ?? '').isNotEmpty) {
          _markYielded(rid);
          flags.receivedReasoning = true;
        }
        if ((chunk.toolCalls ?? const []).isNotEmpty ||
            (chunk.toolResults ?? const []).isNotEmpty) {
          _markYielded(rid);
          flags.yieldedToolCall = true;
        }
      }
      yield chunk;
    }
  }

  /// Test hook — read whether the given request has yielded anything.
  @visibleForTesting
  static bool debugHasYielded(String rid) =>
      _requestYieldedAnything[rid] ?? false;
  static final Map<String, CancelToken> _activeCancelTokens =
      <String, CancelToken>{};

  static void cancelRequest(String requestId) {
    final key = requestId.trim();
    if (key.isEmpty) return;
    final token = _activeCancelTokens.remove(key);
    if (token == null) return;
    try {
      if (!token.isCancelled) token.cancel('cancelled');
    } catch (_) {}
  }

  /// Truncate a tool result text to [ToolResultCaps.maxCapThresholdChars]
  /// characters, keeping head and tail. Delegates to the shared in-memory
  /// capper (workspace zero-residue plan Phase 1.4) so the transport backstop
  /// cannot clip a handler-level per-tool cap.
  static String _truncateToolResultText(String content) {
    return ToolResultCaps.capBare(
      content,
      threshold: ToolResultCaps.maxCapThresholdChars,
    );
  }

  /// Test seam — expose the pairing heal so the orphaned-tool-message
  /// regression (DeepSeek v4 HTTP 400, wire-capture 2026-09-13) stays fixed.
  @visibleForTesting
  /// Test hook for the chat-completions wire-shape guard. Native blocks must
  /// survive (multimodal plan §7 F4) while unknown blocks stay dropped.
  @visibleForTesting
  static List<Map<String, dynamic>> debugNormalizeOpenAiCompatContent(
    List<Map<String, dynamic>> messages,
  ) => _normalizeOpenAiCompatMessageContent(messages);

  static List<Map<String, dynamic>> debugRepairOrphanToolMessages(
    List<Map<String, dynamic>> messages,
  ) {
    return _repairOrphanToolMessages(messages);
  }

  /// Test seam — verifies the provider provenance survives the signature
  /// comment round-trip (G2).
  @visibleForTesting
  static String debugBuildGeminiThoughtSigComment({
    String? textKey,
    dynamic textValue,
    String? providerScope,
  }) {
    return _buildGeminiThoughtSigComment(
      textKey: textKey,
      textValue: textValue,
      providerScope: providerScope,
    );
  }

  @visibleForTesting
  static String? debugGeminiThoughtSigScope(String content) {
    return _extractGeminiThoughtMeta(content).providerScope;
  }

  /// Shared artifact/wire carrier helpers. Artifacts store the bare JSON
  /// payload; the neutral wire path still wraps it in the legacy comment so
  /// every transport converter keeps its existing input contract.
  static ({String cleaned, String? payload}) stripGeminiThoughtSignature(
    String raw,
  ) => stripGeminiThoughtSignatureComment(raw);

  static String appendGeminiThoughtSignature(
    String content,
    String rawSignature,
  ) => appendGeminiThoughtSignatureComment(content, rawSignature);

  static String normalizeGeminiThoughtSignature(String rawSignature) =>
      normalizeGeminiThoughtSignaturePayload(rawSignature);

  /// Truncate tool result contents in a message list for all API formats.
  /// - OpenAI: `role == 'tool'` → truncate `content`
  /// - Claude: `role == 'user'` with `content is List` → find `type == 'tool_result'` → truncate `content`
  /// - Google: `role == 'user'` with `parts is List` → find `functionResponse` → truncate `response['result']`
  static List<Map<String, dynamic>> _truncateToolResultsInMessages(
    List<Map<String, dynamic>> messages,
  ) {
    return messages.map((m) {
      final role = m['role'];
      // OpenAI format
      if (role == 'tool') {
        final content = m['content'];
        if (content is String && content.isNotEmpty) {
          return <String, dynamic>{
            ...m,
            'content': _truncateToolResultText(content),
          };
        }
        if (content is List) {
          final modified = <dynamic>[];
          var changed = false;
          for (final block in content) {
            if (block is Map &&
                block['type'] == 'text' &&
                block['text'] is String) {
              final text = block['text'] as String;
              if (text.length > ToolResultCaps.maxCapThresholdChars) {
                modified.add(<String, dynamic>{
                  ...block,
                  'text': _truncateToolResultText(text),
                });
                changed = true;
                continue;
              }
            }
            modified.add(block);
          }
          if (changed) {
            return <String, dynamic>{...m, 'content': modified};
          }
        }
        return m;
      }
      // Claude format: user message with content as List of blocks
      if (role == 'user' && m['content'] is List) {
        final contentList = m['content'] as List;
        final modified = <dynamic>[];
        var changed = false;
        for (final item in contentList) {
          if (item is Map && item['type'] == 'tool_result') {
            final tc = item['content'];
            if (tc is String && tc.isNotEmpty) {
              modified.add(<String, dynamic>{
                ...item,
                'content': _truncateToolResultText(tc),
              });
              changed = true;
              continue;
            }
            if (tc is List) {
              final innerModified = <dynamic>[];
              var innerChanged = false;
              for (final block in tc) {
                if (block is Map &&
                    block['type'] == 'text' &&
                    block['text'] is String) {
                  final text = block['text'] as String;
                  if (text.length > ToolResultCaps.maxCapThresholdChars) {
                    innerModified.add(<String, dynamic>{
                      ...block,
                      'text': _truncateToolResultText(text),
                    });
                    innerChanged = true;
                    continue;
                  }
                }
                innerModified.add(block);
              }
              if (innerChanged) {
                modified.add(<String, dynamic>{
                  ...item,
                  'content': innerModified,
                });
                changed = true;
                continue;
              }
            }
          }
          modified.add(item);
        }
        if (changed) {
          return <String, dynamic>{...m, 'content': modified};
        }
        return m;
      }
      // Google format: user message with parts containing functionResponse
      if (role == 'user' && m['parts'] is List) {
        final parts = m['parts'] as List;
        final modified = <dynamic>[];
        var changed = false;
        for (final part in parts) {
          if (part is Map && part['functionResponse'] is Map) {
            final fr = part['functionResponse'] as Map;
            final resp = fr['response'];
            if (resp is Map) {
              if (resp['result'] is String) {
                final resultStr = resp['result'] as String;
                if (resultStr.isNotEmpty &&
                    resultStr.length > ToolResultCaps.maxCapThresholdChars) {
                  modified.add(<String, dynamic>{
                    ...part,
                    'functionResponse': <String, dynamic>{
                      ...fr,
                      'response': <String, dynamic>{
                        ...resp,
                        'result': _truncateToolResultText(resultStr),
                      },
                    },
                  });
                  changed = true;
                  continue;
                }
              }
              if (resp['result'] is Map) {
                final resultMap = resp['result'] as Map;
                if (resultMap['output'] is String) {
                  final output = resultMap['output'] as String;
                  if (output.length > ToolResultCaps.maxCapThresholdChars) {
                    modified.add(<String, dynamic>{
                      ...part,
                      'functionResponse': <String, dynamic>{
                        ...fr,
                        'response': <String, dynamic>{
                          ...resp,
                          'result': <String, dynamic>{
                            ...resultMap,
                            'output': _truncateToolResultText(output),
                          },
                        },
                      },
                    });
                    changed = true;
                    continue;
                  }
                }
              }
            }
          }
          modified.add(part);
        }
        if (changed) {
          return <String, dynamic>{...m, 'parts': modified};
        }
        return m;
      }
      return m;
    }).toList();
  }

  /// Normalize OpenAI Chat Completions message `content` into a shape every
  /// OpenAI-compatible endpoint accepts (DeepSeek / Zhipu / Kimi / Mimo / …).
  ///
  /// Wire-capture 2026-09-12 (Android, DeepSeek v4.1 Flash, HTTP 400
  /// `param: messages.20.content`): the multimodal parts builder produced a
  /// `content` array whose ONLY blocks were `image_url` / `video_url` — the
  /// text part is added only when `parsed.text.isNotEmpty`, and the same
  /// message can legitimately carry an empty string text. OpenAI tolerates
  /// image-only arrays; strict validators reject them outright.
  ///
  /// Contract (chat-completions path only; Claude / Gemini / Responses are
  /// intentionally untouched):
  ///   - assistant messages and role:'tool' messages always carry plain-string
  ///     `content` (arrays are flattened to their text, non-text blocks are
  ///     appended as Markdown `![image](url)`);
  ///   - user `content` arrays keep their `text` blocks (inserted first, as
  ///     most validators require text before/after images to stay in original
  ///     order otherwise) and gain a leading empty `text` block when every
  ///     block is non-text, so an image/video-only array never reaches the
  ///     wire;
  ///   - unknown / non-map blocks are dropped rather than forwarded as an
  ///     invalid block shape;
  ///   - every `role:'tool'` message is guaranteed to follow the assistant
  /// message that carries the matching `tool_calls` entry (pairing heal,
  /// see [_repairOrphanToolMessages]).
  static List<Map<String, dynamic>> _normalizeOpenAiCompatMessageContent(
    List<Map<String, dynamic>> messages,
  ) {
    final normalized = [for (final m in messages) _normalizeOne(m)];
    return _repairOrphanToolMessages(normalized);
  }

  /// Drop orphaned `role:'tool'` messages — tool results whose assistant
  /// `tool_calls` carrier is not present AHEAD of them, or whose call id has
  /// already been answered (each call id is consumed exactly once).
  ///
  /// Defense-in-depth for strict OpenAI-compatible validators (DeepSeek v4
  /// wire-capture 2026-09-13, HTTP 400 "Messages with role 'tool' must be a
  /// response to a preceding message with 'tool_calls'"): any upstream
  /// projection that cuts a replayed assistant/tool block mid-pair (e.g. the
  /// count-based context-limit trim) used to poison the whole request. The
  /// root-cause pairing guard lives at the cut site
  /// (`MessageBuilderService.applyContextLimit` via the shared
  /// `tool_pairing.dart` counter); this transport guard only heals the
  /// shapes that slip past it, and the request proceeds minus the orphaned
  /// results instead of failing outright.
  static List<Map<String, dynamic>> _repairOrphanToolMessages(
    List<Map<String, dynamic>> messages,
  ) {
    final out = <Map<String, dynamic>>[];
    var dropped = false;
    final pendingCallIds = <String>{};
    for (final m in messages) {
      final role = m['role'];
      if (role == 'assistant') {
        out.add(m);
        final calls = m['tool_calls'];
        if (calls is List) {
          for (final c in calls) {
            if (c is Map) {
              final id = c['id']?.toString() ?? '';
              if (id.isNotEmpty) pendingCallIds.add(id);
            }
          }
        }
        continue;
      }
      if (role == 'tool') {
        final id = m['tool_call_id']?.toString() ?? '';
        if (id.isEmpty || !pendingCallIds.remove(id)) {
          // Orphaned (its carrier was trimmed away or never announced the
          // id) or a duplicate response for an already-answered call:
          // dropping keeps the request sendable on strict validators.
          dropped = true;
          continue;
        }
        out.add(m);
        continue;
      }
      out.add(m);
    }
    if (!dropped) return messages;

    FlutterLogger.log(
      'Dropped orphaned role:tool message(s) whose assistant tool_calls '
      'carrier was missing from the request (pairing heal).',
      tag: 'chat-api',
    );
    return out;
  }

  static Map<String, dynamic> _normalizeOne(Map<String, dynamic> m) {
    final role = (m['role'] ?? 'user').toString();
    final content = m['content'];

    // EVERY assistant message must carry plain-string content on the
    // chat-completions wire — a replayed assistant message without tool_calls
    // and with an array content is still rejected by DeepSeek's validator
    // (HTTP 400 messages.N.content), because OpenAI's leniency for arrays is
    // an OpenAI-only extension.
    if (role == 'tool' || role == 'assistant') {
      if (content is List) {
        return <String, dynamic>{
          ...m,
          'content': flattenContentBlocksToText(content),
        };
      }
      if (content is! String) {
        return <String, dynamic>{...m, 'content': (content ?? '').toString()};
      }
      return m;
    }

    if (content is! List) {
      if (content is! String) {
        return <String, dynamic>{...m, 'content': (content ?? '').toString()};
      }
      return m;
    }

    // User / system content array: keep text blocks, guarantee at least one.
    final out = <Map<String, dynamic>>[];
    var sawText = false;
    for (final part in content) {
      if (part is String) {
        // Some producers put bare strings inside content arrays; keep their
        // text instead of silently dropping it.
        if (part.isNotEmpty) {
          sawText = true;
          out.add(<String, dynamic>{'type': 'text', 'text': part});
        }
        continue;
      }
      if (part is! Map) continue;
      final type = (part['type'] ?? '').toString();
      if (type == 'text' || type == 'input_text') {
        // input_text is Responses-API dialect; emit the canonical
        // chat-completions text block (extra vendor keys are dropped).
        final text = (part['text'] ?? '').toString();
        sawText = true;
        out.add(<String, dynamic>{'type': 'text', 'text': text});
      } else if (type == 'image_url' ||
          type == 'video_url' ||
          type == 'input_audio' ||
          type == 'file') {
        // input_audio / file are the native audio + PDF blocks built at
        // assembly time. Without this allowlist the guard silently dropped
        // them (multimodal plan §7 F4).
        out.add(Map<String, dynamic>.from(part));
      } else if (type == 'input_image') {
        // Responses-API-style input_image: convert to the chat-completions
        // image_url shape instead of dropping the image.
        dynamic v = part['input_image'] ?? part['image_url'];
        String? url;
        if (v is Map) {
          url = (v['url'] ?? '').toString();
          if (url.isEmpty) {
            final data = v['data'];
            final mime = (v['media_type'] ?? 'image/png').toString();
            if (data is List && data.isNotEmpty) {
              try {
                url = 'data:$mime;base64,${base64Encode(List<int>.from(data))}';
              } catch (_) {}
            } else if (data is String && data.isNotEmpty) {
              url = data.startsWith('data:') ? data : 'data:$mime;base64,$data';
            }
          }
        } else if (v is String && v.isNotEmpty) {
          url = v;
        }
        if (url != null && url.isNotEmpty) {
          out.add(<String, dynamic>{
            'type': 'image_url',
            'image_url': {'url': url},
          });
        }
      }
      // Unknown block types are dropped: forwarding them is what produced
      // the provider 400 in the first place.
    }
    if (!sawText) {
      out.insert(0, <String, dynamic>{'type': 'text', 'text': ''});
    }
    return <String, dynamic>{...m, 'content': out};
  }

  /// Flatten a multimodal block list into a single text string. `text`-type
  /// blocks contribute their text; image/video blocks contribute a Markdown
  /// `![image](url)` line. Used to repair assistant / role:'tool' messages
  /// whose content must be a plain string on the chat-completions wire.
  static String flattenContentBlocksToText(dynamic content) {
    if (content is! List) return (content ?? '').toString();
    final buf = StringBuffer();
    for (final part in content) {
      if (part is String) {
        // Bare strings inside content arrays contribute their text verbatim.
        buf.write(part);
        continue;
      }
      if (part is! Map) continue;
      final type = (part['type'] ?? '').toString();
      if (type == 'text' || type == 'input_text' || type == 'output_text') {
        buf.write((part['text'] ?? '').toString());
      } else if (type == 'image_url' || type == 'video_url') {
        final v = part[type];
        final url = v is Map
            ? (v['url'] ?? '').toString()
            : (v?.toString() ?? '');
        if (url.isNotEmpty) buf.write('\n\n![image]($url)');
      }
    }
    return buf.toString();
  }

  /// Rebuild a message list for an OpenAI follow-up request while preserving
  /// replayed tool structure (role:'tool' messages and assistant tool_calls).
  ///
  /// The generic `{role, content}` shape is kept for plain messages; tool
  /// DeepSeek v4 thinking mode treats an empty `reasoning_content` as
  /// missing and still answers HTTP 400 "must be passed back" — wire-capture
  /// 2026-09-12 02:00 (req:cf0a7cf0) showed every assistant message carrying
  /// `reasoning_content:""` and the request was still rejected. The echo
  /// value must therefore be non-empty: echo sites substitute this sentinel
  /// when no reasoning text was captured for the turn.
  static const String _reasoningEchoPlaceholder = '(no reasoning content)';

  /// Normalizes an echo value: null/empty → sentinel placeholder.
  static String _reasoningEchoValue(Object? v) {
    final s = v?.toString() ?? '';
    return s.isEmpty ? _reasoningEchoPlaceholder : s;
  }

  /// Applies the single-representation reasoning echo to a chat-completions
  /// wire body. No-op for Responses/Claude/Google bodies (no `messages`).
  static void _normalizeReasoningEchoBody(
    Map<String, dynamic> body, {
    required bool preserveDetails,
    required bool needsText,
  }) {
    final raw = body['messages'];
    if (raw is! List) return;
    final messages = <Map<String, dynamic>>[];
    for (final item in raw) {
      if (item is Map) messages.add(item.cast<String, dynamic>());
    }
    normalizeReasoningEchoMessages(
      messages,
      preserveDetails: preserveDetails,
      needsText: needsText,
    );
  }

  /// Prebuilt native-input parts for a neutral message, when the stored
  /// protocol matches this transport.
  static List<Map<String, dynamic>> _nativeInputPartsFor(
    Map<String, dynamic> message,
    NativeInputProtocol protocol,
  ) {
    final raw = message['_native_input'];
    if (raw is! Map) return const <Map<String, dynamic>>[];
    if ((raw['protocol'] ?? '').toString() != protocol.name) {
      return const <Map<String, dynamic>>[];
    }
    final parts = raw['parts'];
    if (parts is! List) return const <Map<String, dynamic>>[];
    return <Map<String, dynamic>>[
      for (final part in parts)
        if (part is Map) Map<String, dynamic>.from(part),
    ];
  }

  /// Anthropic rejects empty text in tool_result content, so substitute a
  /// placeholder when a replayed tool result is empty.
  static String claudeToolResultContent(String result) =>
      result.trim().isEmpty ? '(no output)' : result;

  /// Convert a replayed OpenAI-format tool call entry to an Anthropic
  /// `tool_use` block.
  static Map<String, dynamic>? _claudeToolUseBlockFromToolCall(Map? tc) {
    if (tc == null) return null;
    final id = (tc['id'] ?? '').toString();
    final fn = tc['function'];
    if (id.isEmpty || fn is! Map) return null;
    final input = _decodeToolArguments(
      fn['arguments'],
      (fn['name'] ?? '').toString(),
    ).arguments;
    return {
      'type': 'tool_use',
      'id': id,
      'name': (fn['name'] ?? '').toString(),
      'input': input,
    };
  }

  /// Convert a replayed OpenAI-format tool call entry to a Gemini
  /// `functionCall` part.
  static Map<String, dynamic>? _googleFunctionCallPartFromToolCall(Map? tc) {
    if (tc == null) return null;
    final id = (tc['id'] ?? '').toString();
    final fn = tc['function'];
    if (id.isEmpty || fn is! Map) return null;
    final name = (fn['name'] ?? '').toString();
    if (name.isEmpty) return null;
    final args = _decodeToolArguments(
      fn['arguments'],
      (fn['name'] ?? '').toString(),
    ).arguments;
    return {
      'functionCall': {
        'name': name,
        'args': args,
        // Keep the call id inside functionCall so Gemini can match the
        // follow-up functionResponse to this function call.
        if (id.isNotEmpty) 'id': id,
      },
    };
  }

  /// Gemini 3 validates that the first functionCall part of a replayed model
  /// turn carries a thought signature; a missing one fails the whole request
  /// with "Function call is missing a thought_signature in functionCall parts".
  /// The replayed events do not carry the original signature, so fall back to
  /// the documented placeholder (same value used for inline-data fallback).
  static void _ensureGeminiFunctionCallThoughtSig(
    List<Map<String, dynamic>> parts,
  ) {
    for (final part in parts) {
      if (part['functionCall'] is! Map) continue;
      final hasSig =
          part.containsKey('thoughtSignature') ||
          part.containsKey('thought_signature');
      if (!hasSig) {
        part['thoughtSignature'] = 'context_engineering_is_the_way_to_go';
      }
      return; // Only the first functionCall part is validated.
    }
  }

  /// Treat Neuralwatt as OpenAI-compatible for chat API request format.
  static ProviderKind _apiKind(ProviderConfig config) {
    final kind = ProviderConfig.classify(
      config.id,
      explicitType: config.providerType,
    );
    return kind == ProviderKind.neuralwatt ? ProviderKind.openai : kind;
  }

  /// Resolve the upstream/vendor model id for a given logical model key.
  /// When per-instance overrides specify `apiModelId`, that value is used for
  /// outbound HTTP requests and vendor-specific heuristics. Otherwise the
  /// logical `modelId` key is treated as the upstream id (backwards compatible).
  static String _apiModelId(ProviderConfig cfg, String modelId) =>
      resolveApiModelId(cfg, modelId);

  static TokenUsage? _parseUsage({
    required ProviderConfig config,
    required String modelId,
    required Map? rawUsage,
    required UsageWire wire,
    String? upstreamModelId,
    bool allowPricing = true,
  }) {
    if (rawUsage == null) return null;
    try {
      return ProviderUsageParser.parseTokenUsage(
        rawUsage: rawUsage,
        wire: wire,
        config: config,
        logicalModelId: modelId,
        upstreamModelId: upstreamModelId ?? _apiModelId(config, modelId),
        allowPricing: allowPricing,
      );
    } catch (_) {
      // Fail closed: keep a cost-unknown usage snapshot rather than dropping
      // the response's usage telemetry entirely.
      return TokenUsage(
        messageUsage: MessageUsage.unknown(
          reason: CostUnavailableReason.incompleteUsage,
        ),
      );
    }
  }

  static String _apiKeyForRequest(ProviderConfig cfg, String modelId) {
    final orig = _effectiveApiKey(cfg).trim();
    if (orig.isNotEmpty) return orig;
    if ((cfg.id) == 'SiliconFlow') {
      final host = Uri.tryParse(cfg.baseUrl)?.host.toLowerCase() ?? '';
      if (!host.contains('siliconflow')) return orig;
      final m = _apiModelId(cfg, modelId).toLowerCase();
      final allowed = m == 'thudm/glm-4-9b-0414' || m == 'qwen/qwen3-8b';
      final fallback = siliconflowFallbackKey.trim();
      if (allowed && fallback.isNotEmpty) {
        return fallback;
      }
    }
    return orig;
  }

  static String _effectiveApiKey(ProviderConfig cfg) {
    try {
      if (cfg.multiKeyEnabled == true && (cfg.apiKeys?.isNotEmpty == true)) {
        final sel = ApiKeyManager().selectForProvider(cfg);
        if (sel.key != null) return sel.key!.key;
      }
    } catch (_) {}
    return cfg.apiKey;
  }

  /// Resolves the bearer for a same-origin result download. OAuth providers
  /// keep their token in oauthCredentials (apiKey is empty), so only resolve
  /// an access token when the result URL is on the provider origin; cross-origin
  /// CDN downloads must never receive it.
  static Future<String?> _sameOriginDownloadBearer(
    ProviderConfig config,
    String modelId,
    String url, {
    ProviderOAuthService? oauthService,
  }) async {
    if (!ImageResultFetcher.isSameOriginUrl(url, config.baseUrl)) return null;
    if (config.oauthProvider != null) {
      try {
        final access = await (oauthService ?? ProviderOAuthService.instance)
            .resolve(config);
        final token = access.token.trim();
        return token.isEmpty ? null : token;
      } catch (_) {
        return null;
      }
    }
    return _apiKeyForRequest(config, modelId);
  }

  @visibleForTesting
  static Future<String?> debugSameOriginDownloadBearer(
    ProviderConfig config,
    String modelId,
    String url, {
    ProviderOAuthService? oauthService,
  }) => _sameOriginDownloadBearer(
    config,
    modelId,
    url,
    oauthService: oauthService,
  );

  // Read built-in tools configured per model (e.g., ['search', 'url_context']).
  // Stored under ProviderConfig.modelOverrides[modelId].builtInTools.
  static Set<String> _builtInTools(ProviderConfig cfg, String modelId) {
    try {
      final ov = cfg.modelOverrides[modelId];
      if (ov is Map<String, dynamic>) {
        final raw = ov['builtInTools'];
        if (raw is List) {
          return BuiltInToolNames.parseAndNormalize(raw);
        }
      }
    } catch (_) {}
    return const <String>{};
  }

  static int? _geminiMajorVersion(String modelId) {
    final match = RegExp(
      r'gemini-(\d+)',
      caseSensitive: false,
    ).firstMatch(modelId);
    if (match == null) return null;
    return int.tryParse(match.group(1)!);
  }

  static bool _geminiSupportsMixedBuiltInAndFunctionTools(String modelId) {
    final major = _geminiMajorVersion(modelId);
    return major != null && major >= 3;
  }

  static const Set<String> _geminiBlockedFinishReasons = <String>{
    'SAFETY',
    'RECITATION',
    'BLOCKLIST',
    'PROHIBITED_CONTENT',
    'SPII',
    'IMAGE_SAFETY',
  };

  static void _throwIfGeminiPromptBlocked(Map<String, dynamic> obj) {
    final candidates = obj['candidates'];
    if (candidates is List && candidates.isNotEmpty) return;
    final feedback = obj['promptFeedback'] ?? obj['prompt_feedback'];
    if (feedback is! Map) return;
    final reason = (feedback['blockReason'] ?? feedback['block_reason'] ?? '')
        .toString()
        .trim();
    if (reason.isEmpty || reason == 'BLOCK_REASON_UNSPECIFIED') return;
    final message =
        (feedback['blockReasonMessage'] ??
                feedback['block_reason_message'] ??
                '')
            .toString()
            .trim();
    throw HttpException(
      message.isEmpty
          ? 'Prompt blocked ($reason)'
          : 'Prompt blocked ($reason): $message',
    );
  }

  /// Surfaces candidate-level filtering and malformed function calls as errors
  /// instead of persisting an empty or truncated reply as a normal finish.
  static void _throwIfGeminiCandidateFailed(dynamic candidate) {
    if (candidate is! Map) return;
    final reason =
        (candidate['finishReason'] ?? candidate['finish_reason'] ?? '')
            .toString()
            .trim();
    final String summary;
    if (reason == 'MALFORMED_FUNCTION_CALL') {
      summary = 'Gemini function call failed ($reason)';
    } else if (_geminiBlockedFinishReasons.contains(reason)) {
      summary = 'Response blocked ($reason)';
    } else {
      return;
    }
    final message =
        (candidate['finishMessage'] ?? candidate['finish_message'] ?? '')
            .toString()
            .trim();
    throw HttpException(message.isEmpty ? summary : '$summary: $message');
  }

  /// Shared Gemini tools/toolConfig builder for request-body assembly.
  ///
  /// Gemini 3+ can mix built-in tools with MCP `function_declarations`;
  /// Gemini 2.x keeps the historical exclusivity rules. Tool names are passed
  /// through unchanged so response functionCall names map back verbatim.
  static ({List<Map<String, dynamic>> tools, Map<String, dynamic>? toolConfig})
  _buildGeminiToolsRequest({
    required String modelId,
    required Set<String> builtIns,
    required bool webFetchEnabled,
    required List<Map<String, dynamic>>? geminiTools,
    required bool vertexAI,
  }) {
    final hasCodeExecution = builtIns.contains(BuiltInToolNames.codeExecution);
    final hasSearch = builtIns.contains(BuiltInToolNames.search);
    final hasUrlContext =
        webFetchEnabled && builtIns.contains(BuiltInToolNames.urlContext);
    final mixed = _geminiSupportsMixedBuiltInAndFunctionTools(modelId);
    final hasFunctionDeclarations =
        geminiTools != null &&
        geminiTools.any((t) {
          final decls = t['function_declarations'];
          return decls is List && decls.isNotEmpty;
        });

    final tools = <Map<String, dynamic>>[];
    if (mixed) {
      if (hasCodeExecution) tools.add({'code_execution': {}});
      if (hasSearch) tools.add({'google_search': {}});
      if (hasUrlContext) tools.add({'url_context': {}});
      if (geminiTools != null) tools.addAll(geminiTools);
    } else if (hasCodeExecution) {
      // Gemini 2.x: code_execution cannot coexist with anything else.
      tools.add({'code_execution': {}});
    } else if (hasSearch || hasUrlContext) {
      // Gemini 2.x: built-in search/url_context exclude MCP declarations.
      if (hasSearch) tools.add({'google_search': {}});
      if (hasUrlContext) tools.add({'url_context': {}});
    } else if (geminiTools != null) {
      tools.addAll(geminiTools);
    }

    Map<String, dynamic>? toolConfig;
    if (hasFunctionDeclarations &&
        tools.any((t) => t.containsKey('function_declarations'))) {
      final mixedBuiltInsAndFunctions =
          mixed && (hasCodeExecution || hasSearch || hasUrlContext);
      if (mixedBuiltInsAndFunctions && vertexAI != true) {
        toolConfig = {
          'function_calling_config': {'mode': 'VALIDATED'},
          'include_server_side_tool_invocations': true,
        };
      } else {
        toolConfig = {
          'function_calling_config': {'mode': 'AUTO'},
        };
      }
    }
    return (tools: tools, toolConfig: toolConfig);
  }

  // Helpers to read per-model overrides (headers/body) from ProviderConfig
  static Map<String, dynamic> _modelOverride(
    ProviderConfig cfg,
    String modelId,
  ) {
    final ov = cfg.modelOverrides[modelId];
    if (ov is Map<String, dynamic>) return ov;
    return const <String, dynamic>{};
  }

  static Map<String, String> _customHeaders(
    ProviderConfig cfg,
    String modelId,
  ) => resolveCustomHeaders(
    cfg,
    modelId,
    // AIhubmix promo header (opt-in per-provider)
    aihubmixAppCode: _isAihubmix(cfg) && cfg.aihubmixAppCodeEnabled == true
        ? _aihubmixAppCode
        : null,
  );

  static dynamic _parseOverrideValue(String v) => parseModelOverrideValue(v);

  static Map<String, dynamic> _customBody(ProviderConfig cfg, String modelId) =>
      resolveCustomBody(cfg, modelId);

  static bool _isAihubmix(ProviderConfig cfg) {
    final base = cfg.baseUrl.toLowerCase();
    return base.contains('aihubmix.com');
  }

  // Resolve effective model info by respecting per-model overrides; fallback to inference
  static ModelInfo _effectiveModelInfo(ProviderConfig cfg, String modelId) =>
      // Shared resolver: upstream `apiModelId` + OpenCode normalization +
      // override, kept in ModelRegistry so capability checks agree with the
      // transport.
      ModelRegistry.effectiveForModel(cfg, modelId);

  /// Public view of the effective (catalog + override) model info. Used by the
  /// attachment modality gate and the native-input policy resolver so they
  /// agree with the transport without duplicating the parser.
  static ModelInfo effectiveModelInfo(ProviderConfig cfg, String modelId) =>
      _effectiveModelInfo(cfg, modelId);

  /// Public upstream-id resolver shared by capability checks, the tool layer
  /// and the Gemini image service.
  static String apiModelId(ProviderConfig cfg, String modelId) =>
      _apiModelId(cfg, modelId);

  /// Builds the Gemini image `generationConfig` entries (modalities, image
  /// config, response format) for a verified Nano Banana family.
  ///
  /// Returns null for ordinary chat models. Explicit unsupported overrides are
  /// a hard, non-transient error.
  static Map<String, dynamic>? _geminiImageGenOptions(
    ProviderConfig config,
    String modelId,
    String upstreamModelId, {
    required bool wantsImageOutput,
    required bool isVertex,
    String? imageAspectRatio,
  }) {
    if (!wantsImageOutput) return null;
    final family = GeminiImageGeneration.familyOf(upstreamModelId);
    if (family == GeminiImageFamily.unknown) return null;
    final caps = GeminiImageGeneration.capabilitiesOf(family);
    final ov = _modelOverride(config, modelId);
    String? overrideText(String key) {
      final value = ov[key];
      if (value == null) return null;
      final text = value.toString().trim();
      return text.isEmpty ? null : text;
    }

    final size = overrideText('imageSize');
    final background = overrideText('imageBackground');
    final format = overrideText('imageFormat');
    try {
      GeminiImageGeneration.validateOptions(
        caps,
        aspectRatio: imageAspectRatio,
        imageSize: size,
        background: background,
        outputFormat: format,
      );
    } on ImageToolException catch (e) {
      throw HttpException(
        'Gemini image options: ${e.detail.isEmpty ? e.code : e.detail}',
      );
    }
    final bg = (background ?? '').toLowerCase();
    final effectiveFormat = bg == 'transparent'
        ? 'png'
        : (format ?? '').toLowerCase();
    final imageConfig = <String, dynamic>{
      if ((imageAspectRatio ?? '').trim().isNotEmpty &&
          imageAspectRatio != 'auto')
        'aspectRatio': imageAspectRatio!.trim(),
      if ((size ?? '').isNotEmpty) 'imageSize': size!.toUpperCase(),
      if (bg.isNotEmpty && bg != 'auto') 'background': bg.toUpperCase(),
      if (isVertex && effectiveFormat.isNotEmpty)
        'imageOutputOptions': <String, dynamic>{
          'mimeType': effectiveFormat == 'jpeg' ? 'image/jpeg' : 'image/png',
        },
    };
    return <String, dynamic>{
      'responseModalities': caps.defaultResponseModalities,
      if (imageConfig.isNotEmpty) 'imageConfig': imageConfig,
      if (!isVertex && effectiveFormat.isNotEmpty)
        'responseFormat': <String, dynamic>{
          'image': <String, dynamic>{
            'mimeType': effectiveFormat == 'jpeg' ? 'IMAGE_JPEG' : 'IMAGE_PNG',
          },
        },
    };
  }

  /// Wraps the last-send image statuses in a standalone chunk. The transport
  /// never persists this chunk; the UI writes it onto the matching tool-event
  /// extras so a restored card can still explain an omitted image.
  static ChatStreamChunk _toolImageStatusChunk(
    Iterable<ToolImageSendStatus> statuses,
    String modelId,
  ) {
    final now = DateTime.now();
    return ChatStreamChunk(
      content: '',
      isDone: false,
      totalTokens: 0,
      toolImageStatuses: <ToolImageSendStatus>[
        for (final status in statuses)
          status.copyWith(modelId: modelId, at: now),
      ],
    );
  }

  /// Decode one model tool-call `arguments` value with the shared codec.
  ///
  /// v1.31: the old `jsonDecode(...) catch { args = {} }` pattern silently
  /// turned an unparseable payload into an empty call, which surfaced as a
  /// misleading MCP schema error. The codec repairs raw control characters
  /// inside string values (the multi-line-script failure mode) and otherwise
  /// reports an error so the driver can fail loud. Logs the tool name and the
  /// payload length only — never the payload (it may carry secrets).
  static ToolArgumentsParseResult _decodeToolArguments(
    Object? raw,
    String toolName,
  ) {
    final parsed = parseToolCallArguments(raw);
    if (parsed.error != null) {
      FlutterLogger.log(
        'tool_arguments_invalid tool=$toolName chars=${parsed.rawLength}',
        tag: 'tool-args',
      );
    } else if (parsed.repaired) {
      FlutterLogger.log(
        'tool_arguments_repaired tool=$toolName chars=${parsed.rawLength}',
        tag: 'tool-args',
      );
    }
    return parsed;
  }

  static String _visionBasename(String path) {
    final cleaned = path.trim().replaceAll('\\', '/');
    final idx = cleaned.lastIndexOf('/');
    return idx >= 0 ? cleaned.substring(idx + 1) : cleaned;
  }

  static NativeInputProtocol? _nativeProtocolForTarget(
    VisionImageTarget? target,
  ) {
    switch (target) {
      case VisionImageTarget.claude:
        return NativeInputProtocol.claude;
      case VisionImageTarget.responses:
        return NativeInputProtocol.responses;
      case VisionImageTarget.gemini:
        return NativeInputProtocol.gemini;
      case VisionImageTarget.openAiChat:
        return NativeInputProtocol.openAiChat;
      case null:
        return null;
    }
  }

  /// Gemini's MIME spelling for inline video (Kelivo parity): some OS MIME
  /// names are not accepted verbatim by `generateContent`.
  static String _normalizeGeminiVideoMime(String mime) {
    switch (mime.trim().toLowerCase()) {
      case 'video/quicktime':
        return 'video/mov';
      case 'video/x-msvideo':
        return 'video/avi';
      case 'video/x-ms-wmv':
        return 'video/wmv';
      default:
        return mime;
    }
  }

  static String _mimeFromPath(String path) {
    final lower = path.toLowerCase();
    // Images
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    if (lower.endsWith('.heic')) return 'image/heic';
    if (lower.endsWith('.heif')) return 'image/heif';
    if (lower.endsWith('.bmp')) return 'image/bmp';
    // Video
    if (lower.endsWith('.mp4')) return 'video/mp4';
    if (lower.endsWith('.mpeg') || lower.endsWith('.mpg')) return 'video/mpeg';
    if (lower.endsWith('.mov')) return 'video/quicktime';
    if (lower.endsWith('.avi')) return 'video/x-msvideo';
    if (lower.endsWith('.mkv')) return 'video/x-matroska';
    if (lower.endsWith('.flv')) return 'video/x-flv';
    if (lower.endsWith('.wmv')) return 'video/x-ms-wmv';
    if (lower.endsWith('.webm')) return 'video/webm';
    if (lower.endsWith('.3gp') || lower.endsWith('.3gpp')) return 'video/3gpp';
    // Audio / document types: returning image/png here used to mislabel PDF
    // and audio data URIs (multimodal plan §7 F12).
    if (lower.endsWith('.mp3')) return 'audio/mpeg';
    if (lower.endsWith('.m4a')) return 'audio/mp4';
    if (lower.endsWith('.wav')) return 'audio/wav';
    if (lower.endsWith('.aac')) return 'audio/aac';
    if (lower.endsWith('.ogg') || lower.endsWith('.oga')) return 'audio/ogg';
    if (lower.endsWith('.opus')) return 'audio/opus';
    if (lower.endsWith('.flac')) return 'audio/flac';
    if (lower.endsWith('.aiff') || lower.endsWith('.aif')) return 'audio/aiff';
    if (lower.endsWith('.amr')) return 'audio/amr';
    if (lower.endsWith('.pcm')) return 'audio/pcm';
    if (lower.endsWith('.pdf')) return 'application/pdf';
    return 'image/png';
  }

  static String _mimeFromDataUrl(String dataUrl) {
    try {
      final start = dataUrl.indexOf(':');
      final semi = dataUrl.indexOf(';');
      if (start >= 0 && semi > start) {
        return dataUrl.substring(start + 1, semi);
      }
    } catch (_) {}
    return 'image/png';
  }

  static const String _geminiThoughtSigTag = 'gemini_thought_signatures';
  static final RegExp _geminiThoughtSigComment = RegExp(
    r'<!--\s*gemini_thought_signatures:(.*?)-->',
    dotAll: true,
  );

  /// Keep a structured JSON tool payload structured when an image is attached;
  /// fall back to a plain `result` string for ordinary text results.
  static Map<String, dynamic> _geminiResponseWithImages(String text) {
    final cleaned = text.trim();
    if (cleaned.isNotEmpty) {
      try {
        final decoded = jsonDecode(cleaned);
        if (decoded is Map) return decoded.cast<String, dynamic>();
      } catch (_) {}
    }
    return <String, dynamic>{
      'result': cleaned.isEmpty ? '(no output)' : cleaned,
    };
  }

  /// GIF is a legitimate chat image even though the generated-image store
  /// only accepts the three output formats. Detecting it here keeps the
  /// generic chat path from regressing while still requiring a real header.
  static String? _detectGifMime(Uint8List bytes) {
    if (bytes.length >= 6 &&
        bytes[0] == 0x47 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x38 &&
        (bytes[4] == 0x37 || bytes[4] == 0x39) &&
        bytes[5] == 0x61) {
      return 'image/gif';
    }
    return null;
  }

  // Get file extension from MIME type
  static String _extFromMime(String mime) {
    switch (mime.toLowerCase()) {
      case 'image/jpeg':
      case 'image/jpg':
        return 'jpg';
      case 'image/webp':
        return 'webp';
      case 'image/gif':
        return 'gif';
      case 'image/png':
      default:
        return 'png';
    }
  }

  // Save base64 image data to file and return the path
  static Future<String?> _saveInlineImageToFile(
    String mime,
    String data,
  ) async {
    try {
      final cleaned = data.replaceAll(RegExp(r'\s'), '');
      List<int> bytes;
      try {
        bytes = base64Decode(cleaned);
      } catch (_) {
        bytes = base64Url.decode(cleaned);
      }
      if (bytes.isEmpty) return null;
      return await _saveInlineImageBytes(Uint8List.fromList(bytes));
    } catch (_) {
      return null;
    }
  }

  /// Writes already-decoded image bytes to
  /// `<appData>/images/img_<micros>.<ext>`.
  ///
  /// Shared by the base64 path and the downloaded-URL path. Chat-path images
  /// bypass `GeneratedImageStore.save`; the same output caps are applied here
  /// so an 8K / 48 MB payload cannot silently land on disk. GIF stays accepted
  /// because it is a legitimate chat image even though the generated-image
  /// store only persists PNG / JPEG / WebP.
  static Future<String?> _saveInlineImageBytes(Uint8List payload) async {
    try {
      final dir = await AppDirectories.getImagesDirectory();
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      if (payload.length > GeneratedImageStore.maxOutputBytes) {
        FlutterLogger.log(
          'inline image rejected: ${payload.length} bytes',
          tag: 'chat-api',
        );
        return null;
      }
      final detectedMime = detectImageMime(payload) ?? _detectGifMime(payload);
      if (detectedMime == null) {
        FlutterLogger.log(
          'inline image rejected: unknown mime',
          tag: 'chat-api',
        );
        return null;
      }
      final dims = GeneratedImageStore.outputDimensionsOf(payload);
      if (dims == null ||
          !GeneratedImageStore.withinOutputLimits(
            payload.length,
            dims.$1,
            dims.$2,
          )) {
        FlutterLogger.log(
          'inline image rejected: dimensions ${dims?.$1}x${dims?.$2}',
          tag: 'chat-api',
        );
        return null;
      }
      // The bytes are the source of truth for the extension; a declared
      // output_format must not label PNG bytes as `.webp`.
      final ext = _extFromMime(detectedMime);
      final path =
          '${dir.path}/img_${DateTime.now().microsecondsSinceEpoch}.$ext';
      final f = File(path);
      await f.writeAsBytes(payload, flush: true);
      return path;
    } catch (_) {
      return null;
    }
  }

  /// Resolves one returned image URL into markdown, downloading it to a local
  /// file first.
  ///
  /// Used by the chat-completions image fallback and by the Images API
  /// markdown builder. Never throws: a failed download must not kill an
  /// answer that has already been streamed.
  static Future<String> _chatImageMarkdown(
    ProviderConfig config,
    String modelId,
    String url, {
    CancelToken? cancelToken,
    Map<String, String>? cache,
  }) async {
    if (cancelToken?.isCancelled == true) {
      throw const StreamCancelledException();
    }
    final cached = cache?[url];
    if (cached != null) return cached;
    String markdown;
    try {
      final bearer = modelId.isEmpty
          ? null
          : await _sameOriginDownloadBearer(config, modelId, url);
      final fetched = await ImageResultFetcher.fetch(
        url,
        cfg: config,
        sameOriginBearer: bearer,
        cancelToken: cancelToken,
      );
      if (cancelToken?.isCancelled == true) {
        throw const StreamCancelledException();
      }
      final path = await _saveInlineImageBytes(fetched.bytes);
      if (cancelToken?.isCancelled == true) {
        if (path != null && path.isNotEmpty) {
          try {
            await File(path).delete();
          } catch (_) {}
        }
        throw const StreamCancelledException();
      }
      markdown = path == null || path.isEmpty
          ? '[image omitted: could not be saved]'
          : '![image]($path)';
    } on StreamCancelledException {
      rethrow;
    } on ImageToolException catch (e) {
      markdown = '[image omitted: ${e.code}]';
    } catch (_) {
      markdown = '[image omitted: download failed]';
    }
    cache?[url] = markdown;
    return markdown;
  }

  // YouTube URL regex: watch, shorts, embed, youtu.be (with optional timestamps)
  static final RegExp _youtubeUrlRegex = RegExp(
    r'(https?://(?:www\.)?(?:youtube\.com/(?:watch\?v=|shorts/|embed/)|youtu\.be/)[a-zA-Z0-9_-]+(?:[?&][^\s<>()]*)?)',
    caseSensitive: false,
  );

  static List<String> _extractYouTubeUrls(String text) {
    final out = <String>[];
    final seen = <String>{};
    for (final m in _youtubeUrlRegex.allMatches(text)) {
      var url = (m.group(1) ?? '').trim();
      if (url.isEmpty) continue;
      // Trim common trailing punctuation from markdown/parentheses
      while (url.isNotEmpty && '.,;:!?)"]}'.contains(url[url.length - 1])) {
        url = url.substring(0, url.length - 1);
      }
      if (url.isEmpty) continue;
      if (seen.add(url)) out.add(url);
    }
    return out;
  }

  /// Builds the `file_data` parts for YouTube URLs found on the last user
  /// message. Vertex AI requires an explicit `mime_type`; the Gemini
  /// Developer API rejects the extra field, so it stays Vertex-only.
  static List<Map<String, dynamic>> _geminiYouTubeFileDataParts(
    List<String> urls, {
    required bool vertexAI,
  }) => <Map<String, dynamic>>[
    for (final url in urls)
      <String, dynamic>{
        'file_data': <String, dynamic>{
          'file_uri': url,
          if (vertexAI) 'mime_type': 'video/*',
        },
      },
  ];

  @visibleForTesting
  static List<Map<String, dynamic>> debugGeminiYouTubeFileDataParts(
    List<String> urls, {
    required bool vertexAI,
  }) => _geminiYouTubeFileDataParts(urls, vertexAI: vertexAI);

  static _GeminiSignatureMeta _extractGeminiThoughtMeta(String raw) {
    try {
      final m = _geminiThoughtSigComment.firstMatch(raw);
      if (m == null) return _GeminiSignatureMeta(cleanedText: raw);
      final payloadRaw = (m.group(1) ?? '').trim();
      Map<String, dynamic> data = const <String, dynamic>{};
      try {
        data = (jsonDecode(payloadRaw) as Map).cast<String, dynamic>();
      } catch (_) {}
      String? textKey;
      dynamic textVal;
      final scopeRaw = (data['scope'] ?? '').toString().trim();
      final text = data['text'];
      if (text is Map) {
        textKey = (text['k'] ?? text['key'])?.toString();
        textVal = text['v'] ?? text['val'];
        if (textKey != null && textKey.trim().isEmpty) {
          textKey = null;
        }
      }
      final images = <Map<String, dynamic>>[];
      final imgList = data['images'];
      if (imgList is List) {
        for (final e in imgList) {
          if (e is! Map) continue;
          final k = (e['k'] ?? e['key'])?.toString() ?? '';
          final v = e['v'] ?? e['val'];
          if (k.isEmpty || v == null) continue;
          images.add({'k': k, 'v': v});
        }
      }
      final cleaned = raw.replaceRange(m.start, m.end, '').trimRight();
      return _GeminiSignatureMeta(
        cleanedText: cleaned,
        textKey: textKey,
        textValue: textVal,
        images: images,
        providerScope: scopeRaw.isEmpty ? null : scopeRaw,
      );
    } catch (_) {
      return _GeminiSignatureMeta(cleanedText: raw);
    }
  }

  /// Endpoint + model identity of the currently targeted Gemini provider.
  /// Signatures are only replayed to the exact endpoint/model that produced
  /// them; a model switch within the same provider also starts unsigned.
  static String _geminiProviderScope(ProviderConfig config, {String? modelId}) {
    return geminiProviderScope(
      providerId: config.id,
      baseUrl: config.baseUrl,
      vertexAI: config.vertexAI == true,
      projectId: config.projectId,
      location: config.location,
      // `_sendGoogleStream` puts this exact id on the wire, so the scope must
      // use the same token (not an apiModelId override).
      modelId: modelId,
    );
  }

  /// Drops a replayed signature when the assistant message came from another
  /// Gemini endpoint. The visible text is always kept; only the signature
  /// metadata is removed so a fresh replay can attach the documented
  /// placeholder instead of failing with `400 Corrupted thought signature`.
  static _GeminiSignatureMeta _signatureMetaForProvider(
    _GeminiSignatureMeta meta, {
    required ProviderConfig config,
    required String targetScope,
    required Map<String, dynamic> message,
  }) {
    if (!meta.hasAny) return meta;
    final matches = geminiSignatureMatchesProvider(
      signatureScope: meta.providerScope,
      messageProviderId: (message['_provider_id'] ?? '').toString(),
      targetScope: targetScope,
      targetProviderId: config.id,
    );
    if (matches) return meta;
    return _GeminiSignatureMeta(cleanedText: meta.cleanedText);
  }

  static String _buildGeminiThoughtSigComment({
    String? textKey,
    dynamic textValue,
    List<Map<String, dynamic>> imageSigs = const <Map<String, dynamic>>[],
    String? providerScope,
  }) {
    final imgs = imageSigs
        .where(
          (e) => (e['k'] ?? '').toString().isNotEmpty && e.containsKey('v'),
        )
        .toList();
    final hasText = (textKey ?? '').isNotEmpty && textValue != null;
    if (!hasText && imgs.isEmpty) return '';
    final payload = <String, dynamic>{};
    if (hasText) payload['text'] = {'k': textKey, 'v': textValue};
    if (imgs.isNotEmpty) payload['images'] = imgs;
    final scope = (providerScope ?? '').trim();
    if (scope.isNotEmpty) payload['scope'] = scope;
    return '\n<!-- $_geminiThoughtSigTag:${jsonEncode(payload)} -->';
  }

  static void _applyGeminiThoughtSignatures(
    _GeminiSignatureMeta meta,
    List<Map<String, dynamic>> parts, {
    bool attachDummyWhenMissing = false,
  }) {
    if (meta.hasAny) {
      if (meta.hasText) {
        for (final part in parts) {
          if (part.containsKey('text')) {
            part[meta.textKey!] = meta.textValue;
            break;
          }
        }
      }
      if (meta.hasImages) {
        int idx = 0;
        for (final part in parts) {
          if (idx >= meta.images.length) break;
          if (part.containsKey('inline_data') ||
              part.containsKey('inlineData')) {
            final sig = meta.images[idx];
            final k = (sig['k'] ?? '').toString();
            final v = sig['v'];
            if (k.isNotEmpty && v != null) {
              part[k] = v;
            }
            idx++;
          }
        }
      }
    } else if (attachDummyWhenMissing) {
      const dummy = 'context_engineering_is_the_way_to_go';
      bool inlineFound = false;
      bool textTagged = false;
      for (final part in parts) {
        final hasText = part.containsKey('text');
        final hasInline =
            part.containsKey('inline_data') || part.containsKey('inlineData');
        if (hasInline) {
          inlineFound = true;
          part.putIfAbsent('thoughtSignature', () => dummy);
        }
        if (hasText && hasInline && !textTagged) {
          part.putIfAbsent('thoughtSignature', () => dummy);
          textTagged = true;
        }
      }
      if (inlineFound && !textTagged) {
        for (final part in parts) {
          if (part.containsKey('text')) {
            part.putIfAbsent('thoughtSignature', () => dummy);
            break;
          }
        }
      }
    }
  }

  static String _collectThoughtSigCommentFromParts(
    List<dynamic> parts, {
    String? providerScope,
  }) {
    String? textKey;
    dynamic textVal;
    final images = <Map<String, dynamic>>[];
    for (final p in parts) {
      if (p is! Map) continue;
      String? sigKey;
      dynamic sigVal;
      if (p.containsKey('thoughtSignature')) {
        sigKey = 'thoughtSignature';
        sigVal = p['thoughtSignature'];
      } else if (p.containsKey('thought_signature')) {
        sigKey = 'thought_signature';
        sigVal = p['thought_signature'];
      }
      final hasText = ((p['text'] ?? '') as String? ?? '').isNotEmpty;
      final hasInline =
          p['inlineData'] is Map ||
          p['inline_data'] is Map ||
          p['fileData'] is Map ||
          p['file_data'] is Map;
      if (hasText && sigKey != null && textKey == null) {
        textKey = sigKey;
        textVal = sigVal;
      }
      if (hasInline && sigKey != null && sigVal != null) {
        images.add({'k': sigKey, 'v': sigVal});
      }
    }
    return _buildGeminiThoughtSigComment(
      textKey: textKey,
      textValue: textVal,
      imageSigs: images,
      providerScope: providerScope,
    );
  }

  // Simple container for parsed text + image refs
  static Future<bool> _isValidRemoteImageUrl(String url) async {
    try {
      final uri = Uri.tryParse(url);
      if (uri == null || !(uri.isScheme('http') || uri.isScheme('https'))) {
        return false;
      }
      final client = http.Client();
      try {
        final resp = await client.head(uri).timeout(const Duration(seconds: 5));
        // Treat standard success / redirect as valid; 4xx/5xx (e.g. 404) as invalid.
        final code = resp.statusCode;
        if (code >= 200 && code < 400) return true;
        // Some servers do not support HEAD and may return 405/501; treat them as indeterminate but valid.
        if (code == 405 || code == 501) return true;
        return false;
      } finally {
        client.close();
      }
    } catch (_) {
      // Network errors / timeouts → treat as invalid so we fall back to plain text.
      return false;
    }
  }

  // Simple container for parsed text + image refs
  static Future<_ParsedTextAndImages> _parseTextAndImages(
    String raw, {
    required bool allowRemoteImages,
    required bool allowLocalImages,
    bool keepRemoteMarkdownText = true,
  }) async {
    if (raw.isEmpty) return const _ParsedTextAndImages('', <_ImageRef>[]);
    final mdImg = RegExp(r'!\[[^\]]*\]\(([^)]+)\)');
    // Match custom inline image markers like: [image:/absolute/path.png]
    // Use a single backslash in a raw string to escape '[' and ']' in regex.
    final customImg = RegExp(r"\[image:(.+?)\]");
    final images = <_ImageRef>[];
    final buf = StringBuffer();
    int i = 0;
    while (i < raw.length) {
      final m1 = mdImg.matchAsPrefix(raw, i);
      final m2 = customImg.matchAsPrefix(raw, i);
      if (m1 != null) {
        final full = raw.substring(m1.start, m1.end);
        final url = (m1.group(1) ?? '').trim();
        if (url.isEmpty) {
          // Empty URL: treat as plain text, do not try to interpret as image.
          buf.write(full);
          i = m1.end;
          continue;
        }
        // Inline base64 / data URLs: always treat as image but keep them out of text.
        if (url.startsWith('data:')) {
          images.add(_ImageRef('data', url));
          i = m1.end;
          continue;
        }
        // Remote http(s) URLs
        if (url.startsWith('http://') || url.startsWith('https://')) {
          if (!allowRemoteImages) {
            // Model does not accept image input (or we intentionally skip http images):
            // keep original markdown so the model can see the template.
            buf.write(full);
            i = m1.end;
            continue;
          }
          final ok = await _isValidRemoteImageUrl(url);
          if (!ok) {
            // Invalid / unreachable image URL (e.g. 404) → keep as plain text.
            buf.write(full);
            i = m1.end;
            continue;
          }
          images.add(_ImageRef('url', url));
          if (keepRemoteMarkdownText) {
            // Keep markdown so the model can see template syntax and URL.
            buf.write(full);
          }
          i = m1.end;
          continue;
        }
        // Local / relative path: only treat as image when the file exists.
        if (!allowLocalImages) {
          buf.write(full);
          i = m1.end;
          continue;
        }
        // Protocol-relative / UNC paths resolve to SMB shares on Windows;
        // probing them blocks until the SMB timeout. Keep them as text and
        // never touch the filesystem.
        if (MarkdownMediaSanitizer.isNetworkShapedPath(url)) {
          buf.write(full);
          i = m1.end;
          continue;
        }
        try {
          final fixed = SandboxPathResolver.fix(url);
          // Async existence check: even a misclassified network path must
          // never block the UI isolate.
          if (!await File(fixed).exists()) {
            // Missing local file: do NOT treat as image; keep original markdown.
            buf.write(full);
            i = m1.end;
            continue;
          }
        } catch (_) {
          // Any error probing the file → fall back to plain text.
          buf.write(full);
          i = m1.end;
          continue;
        }
        images.add(_ImageRef('path', url));
        // For real local files we keep previous behavior: only attach as image, omit markdown from text.
        i = m1.end;
        continue;
      }
      if (m2 != null) {
        final full = raw.substring(m2.start, m2.end);
        final p = (m2.group(1) ?? '').trim();
        if (p.isEmpty) {
          // Empty marker: keep it as plain text.
          buf.write(full);
          i = m2.end;
          continue;
        }
        // Inline data URLs: always treat as an image, but never touch the
        // filesystem — the payload is the image itself.
        if (p.startsWith('data:')) {
          images.add(_ImageRef('data', p));
          i = m2.end;
          continue;
        }
        // Remote http(s) URLs: attach only when the target accepts remote
        // images. Do not probe here: this parser re-runs on every replayed
        // message, and a HEAD request per marker would add request latency
        // (imported chats can carry many [image:https://...] markers).
        if (p.startsWith('http://') || p.startsWith('https://')) {
          if (!allowRemoteImages) {
            buf.write(full);
            i = m2.end;
            continue;
          }
          images.add(_ImageRef('url', p));
          i = m2.end;
          continue;
        }
        // Local / relative path: only treat as an image when local images
        // are allowed and the file actually exists. A malformed or missing
        // path (including the literal `<absolute-path>` placeholder) must
        // fall back to plain text instead of reaching File.readAsBytes().
        if (!allowLocalImages) {
          buf.write(full);
          i = m2.end;
          continue;
        }
        // Protocol-relative / UNC paths are network locations: a filesystem
        // probe on Windows blocks until the SMB timeout, so keep the marker
        // as text instead of resolving it as a local file.
        if (MarkdownMediaSanitizer.isNetworkShapedPath(p)) {
          buf.write(full);
          i = m2.end;
          continue;
        }
        try {
          final fixed = SandboxPathResolver.fix(p);
          // Async existence check: never block the UI isolate, even if a
          // network-shaped path slips through the classifier.
          if (!await File(fixed).exists()) {
            buf.write(full);
            i = m2.end;
            continue;
          }
        } catch (_) {
          buf.write(full);
          i = m2.end;
          continue;
        }
        images.add(_ImageRef('path', p));
        i = m2.end;
        continue;
      }
      buf.write(raw[i]);
      i++;
    }
    return _ParsedTextAndImages(buf.toString().trim(), images);
  }

  /// Test seam for [_parseTextAndImages]. Keeps the private `_ImageRef` type
  /// out of tests while exercising the exact production parser.
  @visibleForTesting
  static Future<Map<String, dynamic>> parseTextAndImagesForTest(
    String raw, {
    required bool allowRemoteImages,
    required bool allowLocalImages,
    bool keepRemoteMarkdownText = true,
  }) async {
    final parsed = await _parseTextAndImages(
      raw,
      allowRemoteImages: allowRemoteImages,
      allowLocalImages: allowLocalImages,
      keepRemoteMarkdownText: keepRemoteMarkdownText,
    );
    return <String, dynamic>{
      'text': parsed.text,
      'images': <Map<String, String>>[
        for (final ref in parsed.images)
          <String, String>{'kind': ref.kind, 'src': ref.src},
      ],
    };
  }

  /// Test seam for the streaming base64 encoder (parity + `withPrefix`).
  @visibleForTesting
  static Future<String> debugEncodeBase64File(
    String path, {
    bool withPrefix = false,
  }) => _encodeBase64File(path, withPrefix: withPrefix);

  static Future<String> _encodeBase64File(
    String path, {
    bool withPrefix = false,
  }) async {
    final fixed = SandboxPathResolver.fix(path);
    final file = File(fixed);
    // Streaming base64 encode avoids one raw-bytes copy for large inline
    // media (JSON encoding still allocates the final string). Read to EOF
    // rather than trusting a prior length() snapshot (no TOCTOU truncation).
    final buffer = StringBuffer();
    await for (final chunk in file.openRead().transform(base64.encoder)) {
      buffer.write(chunk);
    }
    final b64 = buffer.toString();
    if (withPrefix) {
      final mime = _mimeFromPath(fixed);
      return 'data:$mime;base64,$b64';
    }
    return b64;
  }

  /// Streaming HTTP client for OpenAI Files API uploads.
  ///
  /// Never uses [DioHttpClient] (it buffers `finalize().toBytes()` — a 512 MiB
  /// video cannot go through it). Mirrors the provider proxy configuration and
  /// closes the client when the user cancels.
  static http.Client _mediaUploadClientFor(
    ProviderConfig cfg,
    CancelToken? cancelToken,
  ) {
    final override = debugMediaUploadClientFactory;
    if (override != null) return override();
    final io = HttpClient();
    io.connectionTimeout = null;
    io.idleTimeout = const Duration(days: 3650);
    if (cfg.proxyEnabled == true) {
      final host = (cfg.proxyHost ?? '').trim();
      final port = int.tryParse((cfg.proxyPort ?? '').trim()) ?? 8080;
      if (host.isNotEmpty) {
        io.findProxy = (_) => 'PROXY $host:$port';
        final user = (cfg.proxyUsername ?? '').trim();
        if (user.isNotEmpty) {
          io.addProxyCredentials(
            host,
            port,
            '',
            HttpClientBasicCredentials(user, (cfg.proxyPassword ?? '').trim()),
          );
        }
      }
    }
    final client = IOClient(io);
    if (cancelToken != null) {
      cancelToken.whenCancel.then<void>((_) {
        try {
          client.close();
        } catch (_) {}
      }, onError: (Object _, StackTrace __) {});
    }
    return client;
  }

  /// Headers forwarded to the Files API: only Authorization plus the optional
  /// OpenAI-Project / OpenAI-Organization custom headers.
  static Map<String, String> _mediaUploadHeaders(
    ProviderConfig cfg,
    String modelId,
    String apiKey,
  ) {
    final custom = _customHeaders(cfg, modelId);
    String? pick(String name) {
      final lower = name.toLowerCase();
      for (final entry in custom.entries) {
        if (entry.key.toLowerCase() == lower) return entry.value;
      }
      return null;
    }

    final project = pick('OpenAI-Project');
    final organization = pick('OpenAI-Organization');
    return <String, String>{
      'Authorization': 'Bearer $apiKey',
      if (project != null && project.isNotEmpty) 'OpenAI-Project': project,
      if (organization != null && organization.isNotEmpty)
        'OpenAI-Organization': organization,
    };
  }

  static http.Client _clientFor(
    ProviderConfig cfg,
    CancelToken cancelToken, {
    String? sessionId,
    String? requestId,
  }) {
    final override = debugClientFactory;
    if (override != null) return override(cfg);
    final enabled = cfg.proxyEnabled == true;
    final host = (cfg.proxyHost ?? '').trim();
    final portStr = (cfg.proxyPort ?? '').trim();
    final user = (cfg.proxyUsername ?? '').trim();
    final pass = (cfg.proxyPassword ?? '').trim();
    final isOAuth = cfg.oauthProvider != null;
    http.Client inner;
    if (enabled && host.isNotEmpty && portStr.isNotEmpty) {
      final port = int.tryParse(portStr) ?? 8080;
      inner = DioHttpClient(
        proxy: NetworkProxyConfig(
          enabled: true,
          host: host,
          port: port,
          username: user.isEmpty ? null : user,
          password: pass.isEmpty ? null : pass,
        ),
        cancelToken: cancelToken,
        redactSensitiveBody: isOAuth,
      );
    } else {
      inner = DioHttpClient(
        cancelToken: cancelToken,
        redactSensitiveBody: isOAuth,
      );
    }
    if (!isOAuth) {
      final headers = providerSessionHeaders(
        cfg,
        sessionId: sessionId,
        conversationId: sessionId,
        requestId: requestId,
      );
      if (headers.isEmpty) return inner;
      return ProviderSessionClient(inner: inner, headers: headers);
    }
    // Single interception point for every chat/utility request (plan C1).
    return OAuthHttpClient(
      inner: inner,
      config: cfg,
      sessionId: sessionId,
      conversationId: sessionId,
      requestId: requestId,
    );
  }

  /// Provider-aware HTTP client for the built-in `generate_image` tool.
  ///
  /// The tool must honour the **image model's** provider (proxy settings and,
  /// for OAuth providers, the injected bearer token), which is commonly a
  /// different provider than the chat turn. The returned wrapper cancels its
  /// `CancelToken` before closing, so `cancelActiveImageGenerations()` really
  /// aborts an in-flight generation: `DioHttpClient.close()` is deliberately
  /// graceful and does not cancel anything by itself.
  static http.Client clientForTool(ProviderConfig cfg) {
    final cancelToken = CancelToken();
    return _CancelOnCloseClient(_clientFor(cfg, cancelToken), cancelToken);
  }

  static String _claudeResponseToolName(ProviderConfig config, String name) =>
      config.oauthProvider == OAuthProvider.claude
      ? restoreClaudeOAuthToolName(name)
      : name;

  /// Official Anthropic endpoints reject replayed `thinking` blocks that do
  /// not carry a non-empty signature. Claude OAuth, the public Anthropic API,
  /// and Vertex service-account requests are covered; custom gateways keep
  /// accepting legacy unsigned thinking blocks.
  static bool _claudeRequiresThinkingSignature(ProviderConfig config) {
    if (config.oauthProvider == OAuthProvider.claude) return true;
    if (BuiltInToolsHelper.isOfficialAnthropicEndpoint(config)) return true;
    if (config.vertexAI == true &&
        (config.serviceAccountJson ?? '').trim().isNotEmpty) {
      return true;
    }
    return false;
  }

  @visibleForTesting
  static bool debugClaudeRequiresThinkingSignature(ProviderConfig config) =>
      _claudeRequiresThinkingSignature(config);

  static bool _keepClaudeThinkingBlock(
    Map block, {
    required bool requiresSignature,
  }) {
    final type = (block['type'] ?? '').toString();
    if (type == 'redacted_thinking') return true;
    if (type != 'thinking') return false;
    if (!requiresSignature) return true;
    final signature = block['signature'];
    return signature is String && signature.trim().isNotEmpty;
  }

  static List<Map<String, dynamic>> _filterClaudeThinkingBlocks(
    Iterable<dynamic> blocks, {
    required bool requiresSignature,
  }) {
    final out = <Map<String, dynamic>>[];
    for (final raw in blocks) {
      if (raw is! Map) continue;
      if (!_keepClaudeThinkingBlock(
        raw,
        requiresSignature: requiresSignature,
      )) {
        continue;
      }
      out.add(Map<String, dynamic>.from(raw));
    }
    return out;
  }

  /// Send exactly **one** request and stream its response.
  ///
  /// P0-3 contract: the transport never executes tools and never issues a
  /// follow-up of its own. Any collected tool calls are surfaced as a
  /// `toolCalls` chunk (with the provider's reasoning-echo extras) and the
  /// stream then ends; the agent-loop kernel (`AgentOrchestrator`) executes
  /// them and composes the next round. Provider-internal continuations that
  /// are part of a single turn (Claude `pause_turn` / server tools, Gemini
  /// built-in tools) stay inside the transport.
  static Stream<ChatStreamChunk> sendMessageStream({
    required ProviderConfig config,
    required String modelId,
    required List<Map<String, dynamic>> messages,
    List<String>? userImagePaths,
    int? thinkingBudget,
    double? temperature,
    double? topP,
    int? maxTokens,
    List<Map<String, dynamic>>? tools,
    Map<String, String>? extraHeaders,
    Map<String, dynamic>? extraBody,
    bool stream = true,
    // Global Web Fetch master switch. When false, provider-side web fetch
    // (Claude / OpenRouter / Gemini url_context) is not injected either.
    bool webFetchEnabled = true,
    String? requestId,
    String? imageAspectRatio,
    // Wire-capture diagnostics (2026-09-11): tag used by the on-error wire
    // logger so a failing request's exact JSON body can be correlated with
    // the conversation that produced it (e.g. a DeepSeek thinking-mode 400
    // on the ask_user resume path).
    String? debugRequestId,
    // Stable conversation session id for provider attribution / prompt-cache
    // prefixes (plan C15). Callers pass the conversation id; never random.
    String? sessionId,
    ToolImagePolicy? toolImagePolicy,
    // Vision usage profile (user attachments by default; OCR passes `ocr` for
    // its high-fidelity spec). The profile only affects image normalization.
    VisionImageProfile visionImageProfile = VisionImageProfile.user,
    // L1 retry settings. `standard` is the historical behaviour (main chat,
    // Answer Review, AI Team, voice); subagents pass a policy that honours
    // `Retry-After` and charges every 429 sleep to a per-run budget
    // (docs/子代理並行實作計畫.md PR 1).
    StreamRetryPolicy retryPolicy = StreamRetryPolicy.standard,
    // Compression lets CompressionRunner own context-overflow recovery;
    // normal callers keep the R0 trim-retry backstop.
    bool allowContextTrim = true,
  }) async* {
    // Kimi advertises a per-model wire protocol; resolve it before choosing the
    // transport (plan M6). Other providers return the config unchanged.
    config = config.forModelProtocol(modelId);
    final kind = _apiKind(config);
    // Codex subscription endpoints are stream-only. Aggregating callers (OCR,
    // translation) accumulate chunks anyway, so this is transparent (C8).
    if (config.oauthProvider == OAuthProvider.chatgpt) {
      stream = true;
    }
    final cancelToken = CancelToken();
    // Provider requests use a child token so an internal timeout can abort the
    // HTTP request without poisoning the user-facing Stop token.
    final transportCancelToken = CancelToken();
    void relayCancel() {
      if (!transportCancelToken.isCancelled) {
        transportCancelToken.cancel('cancelled');
      }
    }

    cancelToken.whenCancel.then<void>(
      (_) => relayCancel(),
      onError: (Object _, StackTrace __) => relayCancel(),
    );
    final rid = (requestId ?? '').trim();
    if (rid.isNotEmpty) {
      final prev = _activeCancelTokens.remove(rid);
      try {
        prev?.cancel('replaced');
      } catch (_) {}
      _activeCancelTokens[rid] = cancelToken;
    }
    final safeMessages = _sanitizeMessages(messages);
    // NOTE: the chat-completions wire-shape guard
    // (_normalizeOpenAiCompatMessageContent) is applied inside
    // _sendOpenAIStream only — NOT here. The OpenAI Images API path consumes
    // structured `input_image` blocks from the same message list and must
    // keep seeing them (routing /images/edits depends on their presence).
    // Non-final: the R0 context-overflow trim-retry (below) may replace the
    // list with a mechanically trimmed one before retrying exactly once.
    var truncatedMessages = _truncateToolResultsInMessages(safeMessages);
    final effectiveModelInfo = _effectiveModelInfo(config, modelId);
    final bool canImageInput = effectiveModelInfo.input.contains(
      Modality.image,
    );
    // Second-line video gate: only Gemini / OpenAI-compatible chat may hand a
    // video path to the planner, and only when the resolved policy allows
    // native video. Responses hosted video travels through `_native_media`
    // and must never occupy the planner's inline media budget.
    final NativeInputPolicy nativeInputPolicy =
        resolveNativeInputPolicyForConfig(config, modelId);
    final bool allowPlannerVideo =
        nativeInputPolicy.nativeVideo &&
        nativeInputPolicy.protocol != NativeInputProtocol.responses;
    final List<String>? plannerUserImagePaths = userImagePaths == null
        ? null
        : (allowPlannerVideo
              ? userImagePaths
              : userImagePaths
                    .where((p) => !isVideoAttachmentPath(p))
                    .toList());
    final bool usingOpenAiImagesApi =
        kind == ProviderKind.openai &&
        shouldUseOpenAIImagesApi(config, modelId);
    // Unified vision target for user/assistant/OCR images. Gemini 2.x is
    // covered for user images; tool-result images keep the Gemini 3+ gate
    // below. The OpenAI Images API path is explicitly excluded.
    VisionImageTarget? visionTarget;
    if (kind == ProviderKind.claude) {
      visionTarget = VisionImageTarget.claude;
    } else if (kind == ProviderKind.google) {
      visionTarget = VisionImageTarget.gemini;
    } else if (kind == ProviderKind.openai && !usingOpenAiImagesApi) {
      visionTarget = config.useResponseApi == true
          ? VisionImageTarget.responses
          : VisionImageTarget.openAiChat;
    }
    VisionImageTarget? toolImageTarget;
    if (toolImagePolicy != null) {
      if (kind == ProviderKind.claude) {
        toolImageTarget = VisionImageTarget.claude;
      } else if (kind == ProviderKind.google) {
        if (isGemini3OrNewer(_apiModelId(config, modelId))) {
          toolImageTarget = VisionImageTarget.gemini;
        }
      } else if (kind == ProviderKind.openai && !usingOpenAiImagesApi) {
        toolImageTarget = config.useResponseApi == true
            ? VisionImageTarget.responses
            : VisionImageTarget.openAiChat;
      }
    }
    ResolvedToolImagePolicy? resolvedToolImagePolicy;
    if (toolImageTarget != null) {
      if (toolImagePolicy!.enabled && canImageInput) {
        final systemRoots = <String>[];
        try {
          systemRoots.add((await SessionOutputs.rootDirectoryForRead()).path);
        } catch (_) {}
        try {
          systemRoots.add((await McpScreenshotStore.directory()).path);
        } catch (_) {}
        resolvedToolImagePolicy = toolImagePolicy.resolve(
          systemRoots: systemRoots,
          trustedPaths: ToolImageAccessLedger.snapshot(),
        );
      } else {
        // Disabled / non-vision models only need marker scanning; skip the
        // filesystem root probes.
        resolvedToolImagePolicy = toolImagePolicy.resolve();
      }
    }
    final client = _clientFor(
      config,
      transportCancelToken,
      sessionId: sessionId ?? (rid.isEmpty ? null : rid),
      requestId: rid.isEmpty ? null : rid,
    );

    // === L1 retry loop =====================================================
    // Wraps a single LLM HTTP request. Up to [StreamRetryConfig.maxRetriesPerMessage]
    // retries are issued after a backoff sleep when:
    //   - the request throws a transient network / 408 / 429 / 5xx error
    //   - the SSE body closed prematurely without a finish marker (silent
    //     interruption, see `stream_interruption.dart`)
    // After the budget is spent, the last error is wrapped in a
    // [TransientStreamError] and propagated to the chat-action layer,
    // which preserves the partial content and surfaces the error to the
    // UI (appending a "Connection interrupted after N retries" note).
    int attempt = 0;
    // R0 (P1-2): guard so the overflow trim-retry fires at most once per
    // request. No settings toggle — this is failure-path-only.
    var contextTrimTried = false;
    // Stage 3: one-shot degraded retry after a provider rejects the optional
    // tool-result images (HTTP 400). Never consumes the transient budget.
    var imageFallbackTried = false;
    var toolImagesSuppressed = false;
    try {
      while (true) {
        final flags = StreamAttemptFlags();
        var imagePlan = ToolImagePlan.empty;
        var visionPlan = VisionRequestImagePlan.empty;
        if (visionTarget != null) {
          try {
            ToolImagePlan? toolPlanOverride;
            ResolvedToolImagePolicy? toolBuildPolicy;
            if (toolImagePolicy != null) {
              if (toolImagesSuppressed) {
                toolPlanOverride = ToolImagePlan.empty;
              } else if (toolImagePolicy.providerRejectedThisRun) {
                toolPlanOverride = ToolImagePlan.skipped(
                  messages: truncatedMessages,
                  state: ToolImageSendState.providerRejected,
                  detail:
                      'The provider rejected tool images earlier in this run.',
                  // Chat Completions only ever sends the final tool group;
                  // older groups were never attempted as images, so do not
                  // label them rejected.
                  tailOnly: toolImageTarget == VisionImageTarget.openAiChat,
                );
              } else if (!toolImagePolicy.enabled) {
                toolPlanOverride = ToolImagePlan.skipped(
                  messages: truncatedMessages,
                  state: ToolImageSendState.settingOff,
                );
              } else if (resolvedToolImagePolicy != null &&
                  toolImageTarget != null) {
                toolBuildPolicy = resolvedToolImagePolicy;
              } else {
                toolPlanOverride = ToolImagePlan.skipped(
                  messages: truncatedMessages,
                  state: ToolImageSendState.transportUnsupported,
                );
              }
            }
            visionPlan = await VisionRequestImagePlanner.build(
              messages: truncatedMessages,
              target: visionTarget,
              profile: visionImageProfile,
              modelId: _apiModelId(config, modelId),
              userImagePaths: plannerUserImagePaths,
              canImageInput: canImageInput,
              toolImageTarget: toolImageTarget,
              toolImagePolicy: toolBuildPolicy,
              toolPlanOverride: toolPlanOverride,
              nativeProtocol: _nativeProtocolForTarget(visionTarget),
              allowNativeVideo: allowPlannerVideo,
              fixPath: SandboxPathResolver.fix,
            );
            imagePlan = visionPlan.toolImagePlan;
            for (final error in imagePlan.errors) {
              FlutterLogger.log(
                'tool-image skipped ${error.code}: ${error.detail}',
                tag: 'chat-api',
              );
            }
            if (visionPlan.messageImageCount > 0 ||
                visionPlan.toolImagePlan.totalImages > 0 ||
                visionPlan.issues.isNotEmpty ||
                visionPlan.omittedCount > 0) {
              final issueCodes = visionPlan.issues
                  .map((e) => '${e.code}:${e.name}')
                  .take(6)
                  .join(',');
              FlutterLogger.log(
                'vision-image target=${visionTarget.name} '
                'profile=${visionImageProfile.name} '
                'images=${visionPlan.messageImageCount} '
                'passThrough=${visionPlan.passThroughCount} '
                'omitted=${visionPlan.omittedCount} '
                'bytes=${visionPlan.totalInputBytes}->'
                '${visionPlan.totalOutputBytes}'
                '${issueCodes.isEmpty ? '' : ' issues=$issueCodes'}',
                tag: 'chat-api',
              );
            }
          } on InlineMediaBudgetExceededException {
            // Never swallow: the request must not be sent without its video.
            rethrow;
          } on InlineMediaUnreadableException {
            rethrow;
          } catch (e) {
            FlutterLogger.log('vision-image plan failed: $e', tag: 'chat-api');
          }
          if (imagePlan.statusesByToolCallId.isNotEmpty) {
            yield _toolImageStatusChunk(
              imagePlan.statusesByToolCallId.values,
              modelId,
            );
          }
        } else if (!toolImagesSuppressed && toolImagePolicy != null) {
          // OpenAI Images API path: no vision planner / no codec compression.
          try {
            if (toolImagePolicy.providerRejectedThisRun) {
              imagePlan = ToolImagePlan.skipped(
                messages: truncatedMessages,
                state: ToolImageSendState.providerRejected,
                detail:
                    'The provider rejected tool images earlier in this run.',
              );
            } else if (!toolImagePolicy.enabled) {
              imagePlan = ToolImagePlan.skipped(
                messages: truncatedMessages,
                state: ToolImageSendState.settingOff,
              );
            } else {
              imagePlan = ToolImagePlan.skipped(
                messages: truncatedMessages,
                state: ToolImageSendState.transportUnsupported,
              );
            }
            for (final error in imagePlan.errors) {
              FlutterLogger.log(
                'tool-image skipped ${error.code}: ${error.detail}',
                tag: 'chat-api',
              );
            }
          } catch (e) {
            FlutterLogger.log('tool-image plan failed: $e', tag: 'chat-api');
          }
          if (imagePlan.statusesByToolCallId.isNotEmpty) {
            yield _toolImageStatusChunk(
              imagePlan.statusesByToolCallId.values,
              modelId,
            );
          }
        }
        try {
          if (kind == ProviderKind.openai &&
              shouldUseOpenAIImagesApi(config, modelId)) {
            await for (final chunk in _trackYielded(
              _sendOpenAIImagesStream(
                client,
                config,
                modelId,
                truncatedMessages,
                userImagePaths: plannerUserImagePaths,
                extraHeaders: extraHeaders,
                extraBody: extraBody,
                imageAspectRatio: imageAspectRatio,
                flags: flags,
                downloadCancelToken: cancelToken,
                requestCancelToken: transportCancelToken,
              ),
              rid,
              flags,
            )) {
              yield chunk;
            }
          } else if (kind == ProviderKind.openai) {
            await for (final chunk in _trackYielded(
              _sendOpenAIStream(
                client,
                config,
                modelId,
                truncatedMessages,
                userImagePaths: plannerUserImagePaths,
                cancelToken: cancelToken,
                thinkingBudget: thinkingBudget,
                temperature: temperature,
                topP: topP,
                maxTokens: maxTokens,
                tools: tools,
                extraHeaders: extraHeaders,
                extraBody: extraBody,
                stream: stream,
                webFetchEnabled: webFetchEnabled,
                imageAspectRatio: imageAspectRatio,
                imagePlan: imagePlan,
                visionPlan: visionPlan,
                visionTarget: visionTarget,
                visionImageProfile: visionImageProfile,
                flags: flags,
                debugRequestId: debugRequestId ?? rid,
                sessionId: sessionId,
                downloadCancelToken: cancelToken,
              ),
              rid,
              flags,
            )) {
              yield chunk;
            }
          } else if (kind == ProviderKind.claude) {
            await for (final chunk in _trackYielded(
              _sendClaudeStream(
                client,
                config,
                modelId,
                truncatedMessages,
                userImagePaths: plannerUserImagePaths,
                thinkingBudget: thinkingBudget,
                temperature: temperature,
                topP: topP,
                maxTokens: maxTokens,
                tools: tools,
                extraHeaders: extraHeaders,
                extraBody: extraBody,
                stream: stream,
                webFetchEnabled: webFetchEnabled,
                imagePlan: imagePlan,
                visionPlan: visionPlan,
                visionTarget: visionTarget,
                visionImageProfile: visionImageProfile,
                debugRequestId: debugRequestId ?? rid,
                flags: flags,
              ),
              rid,
              flags,
            )) {
              yield chunk;
            }
          } else if (kind == ProviderKind.google) {
            await for (final chunk in _trackYielded(
              _sendGoogleStream(
                client,
                config,
                modelId,
                truncatedMessages,
                userImagePaths: plannerUserImagePaths,
                thinkingBudget: thinkingBudget,
                temperature: temperature,
                topP: topP,
                maxTokens: maxTokens,
                tools: tools,
                extraHeaders: extraHeaders,
                extraBody: extraBody,
                stream: stream,
                webFetchEnabled: webFetchEnabled,
                imageAspectRatio: imageAspectRatio,
                imagePlan: imagePlan,
                visionPlan: visionPlan,
                visionTarget: visionTarget,
                visionImageProfile: visionImageProfile,
                debugRequestId: debugRequestId ?? rid,
                flags: flags,
              ),
              rid,
              flags,
            )) {
              yield chunk;
            }
          }

          // Parser returned normally. Check for silent interruption before
          // declaring success — a graceful-looking return that is missing
          // the finish marker should be retried just like a thrown
          // transient error.
          final recovery = classifyStreamEndRecovery(
            aborted: cancelToken.isCancelled,
            finishReason: flags.finishReason,
            hasUsage: flags.hasUsage,
            receivedReasoning: flags.receivedReasoning,
            yieldedText: flags.yieldedText,
            yieldedToolCall: flags.yieldedToolCall,
          );
          if (recovery != null && recovery.source == 'stream-interrupted') {
            // A silent interruption is treated as a transient error
            // for the purpose of the retry budget. The recovery hint
            // is preserved on the wrapper so the chat-action layer can
            // disambiguate the UI copy.
            throw TransientStreamError(
              errorKind: 'silent_interrupt',
              attempts: attempt + 1,
              originalMessage:
                  'SSE closed without finish marker; recovery: ${recovery.source}',
              finishReason: flags.finishReason,
            );
          }
          // Any other recovery (`output-limit` / `reasoning-only`) is a
          // COMPLETE, billed response — the model spent its budget (e.g.
          // on reasoning) and finished. Retrying would duplicate the
          // billed output, so treat it as a normal completion. The
          // recovery hint itself is intentionally not surfaced here;
          // the partial (possibly empty) content is kept as-is.
          return;
        } catch (e) {
          // User cancelled — always rethrow immediately. Don't sleep,
          // don't count against the retry budget.
          if (cancelToken.isCancelled) {
            rethrow;
          }

          // NOTE: the original zero-output gate (rethrow on
          // `_requestYieldedAnything` to avoid duplicate billing)
          // has been removed. The earlier `if (!isTransient && !eIsSilentInterrupt)`
          // check already filters out terminal errors (4xx, parse
          // failures). Every remaining exception in this branch is
          // either a [TransientStreamError] (silently interrupted
          // before the provider charged) or a 5xx / socket error
          // (provider may or may not have charged). Retrying is the
          // better UX trade-off — see §3.10 of the project handbook
          // for the full rationale. The 30-second "卡住" problem
          // for in-flight connections is fixed. The yielded flags on
          // [StreamAttemptFlags] still track what was emitted so
          // [classifyStreamEndRecovery] can distinguish a "clean
          // finish after visible output" from a silent interruption.
          final eIsSilentInterrupt =
              e is TransientStreamError && e.isSilentInterrupt;

          final isTransient = classify(e) == RetryDecision.retryableTransient;

          if (!isTransient && !eIsSilentInterrupt) {
            // R0 reactive layer (P1-2): a context-overflow 400 is terminal
            // as-is, but gets one mechanical trim-retry when nothing has
            // been yielded yet (overflow fires at request start) and the
            // provider's real window can be resolved. A second failure
            // falls through to the terminal path below.
            final yieldedAnything =
                flags.yieldedText ||
                flags.yieldedToolCall ||
                (rid.isNotEmpty && _requestYieldedAnything[rid] == true);
            final statusCode = extractStatusCode(e);
            final isOverflow =
                statusCode == 400 &&
                isContextOverflowMessage(overflowErrorText(e));
            if (allowContextTrim && !contextTrimTried && !yieldedAnything) {
              if (isOverflow) {
                final declared = resolveContextWindowTokens(
                  modelId,
                  // Explicit user configuration wins over learned/catalog
                  // (compaction plan §5).
                  userOverride: ModelRegistry.parseIntOverride(
                    config.modelOverrides[modelId]?['contextWindow'],
                  ),
                  learned: await LearnedContextWindows.lookup(
                    config.id,
                    modelId,
                  ),
                  providerId: config.catalogProviderId,
                  host: config.catalogHost,
                );
                final plan = planContextOverflowTrim(
                  error: e,
                  messages: truncatedMessages,
                  alreadyTrimmed: false,
                  statusCode: statusCode,
                  estimateTokens: estimateApiMessagesTokens,
                  declaredWindowTokens: declared,
                );
                final learnedWindow = plan?.learnedWindowTokens;
                if (learnedWindow != null) {
                  await LearnedContextWindows.record(
                    config.id,
                    modelId,
                    learnedWindow,
                  );
                }
                if (plan != null) {
                  contextTrimTried = true;
                  truncatedMessages = plan.messages;
                  // Retry immediately — same model, trimmed request. No
                  // backoff (the failure is deterministic, not transient)
                  // and no consumption of the L1 transient retry budget.
                  continue;
                }
              }
            }
            if (shouldRetryToolImagesWithoutImages(
              statusCode: statusCode,
              isContextOverflow: isOverflow,
              alreadyTried: imageFallbackTried,
              yieldedAnything: yieldedAnything,
              receivedReasoning: flags.receivedReasoning,
              attachedImageCount: imagePlan.totalImages,
            )) {
              imageFallbackTried = true;
              toolImagesSuppressed = true;
              toolImagePolicy?.markProviderRejected();
              final rejected = <ToolImageSendStatus>[
                for (final status in imagePlan.statusesByToolCallId.values)
                  if (status.state == ToolImageSendState.attached)
                    status.copyWith(
                      state: ToolImageSendState.providerRejected,
                      detail: 'HTTP 400',
                    ),
              ];
              if (rejected.isNotEmpty) {
                yield _toolImageStatusChunk(rejected, modelId);
              }
              FlutterLogger.log(
                'tool-image fallback: provider rejected image content; '
                'retrying without images',
                tag: 'chat-api',
              );
              continue;
            }
            rethrow; // terminal — 4xx other than 408/429, auth, parse…
          }

          // === 429 handling (PR 1) ======================================
          // A hard quota 429 (billing / daily limit / an absurd `Retry-After`)
          // is terminal: sleeping would only burn the run.
          final is429 = extractStatusCode(e) == 429;
          final retryAfterMs = is429 ? extractRetryAfterMs(e) : null;
          // A long `Retry-After` only counts as a hard quota when the policy
          // opted into honouring the header (subagents). The standard policy
          // ignores `Retry-After` entirely, so it must keep retrying with the
          // historical backoff instead of going terminal.
          final quotaRetryAfterMs = retryPolicy.respectRetryAfter
              ? retryAfterMs
              : null;
          if (is429 &&
              isHardQuota429(
                e,
                retryAfterMs: quotaRetryAfterMs,
                maxRetryAfterMs: retryPolicy.maxRetryAfterMs,
              )) {
            rethrow;
          }
          // Degrade the provider for the NEXT subagent; the current run keeps
          // its own retry budget (`reportRateLimit` never interrupts siblings).
          if (is429) retryPolicy.onRateLimited?.call(retryAfterMs);

          final maxRetries = retryPolicy.retriesFor(rateLimited: is429);
          if (attempt >= maxRetries) {
            // Budget spent. Wrap the original error so the chat-action
            // layer can decide what to do (preserve partial content,
            // show a "connection interrupted after N retries" note).
            throw TransientStreamError(
              errorKind: 'retries_exhausted',
              attempts: attempt + 1,
              originalMessage: e is TransientStreamError
                  ? e.originalMessage
                  : e.toString(),
            );
          }

          attempt++;
          final delayMs = retryPolicy.backoffDelayMs(
            attempt - 1,
            rateLimited: is429,
            retryAfterMs: retryAfterMs,
          );
          // Run-wide 429 budget (subagents: 120 s). Only 429 sleeps count:
          // a 5xx / socket failure must keep its normal transient retries.
          // A refusal rethrows the original error immediately — the delay is
          // never shortened, so the provider is not hammered with a request
          // it just refused.
          final waitBudget = retryPolicy.waitBudget;
          if (is429 && waitBudget != null && !waitBudget.tryConsume(delayMs)) {
            rethrow;
          }

          // Tell the caller we are about to retry. Downstream code in
          // [chat_actions] and [chat_turn_service] surfaces this as a
          // snackbar; the chunk is otherwise a no-op for content.
          yield ChatStreamChunk(
            content: '',
            isDone: false,
            totalTokens: 0,
            errorKind: eIsSilentInterrupt
                ? 'silent_interrupt_retry'
                : 'transient_retry',
            attempt: attempt,
            maxAttempts: maxRetries,
            nextRetryInMs: delayMs,
          );

          // Cancellable backoff: the stop button must not wait out a 16 s (or
          // 60 s `Retry-After`) sleep. `whenCancel` is raced with the timer and
          // carries an `onError` handler so dio's rejection cannot surface as
          // an uncaught async error. Waking by cancel throws the ONE dedicated
          // cancellation signal — never a silent `return` (which would look
          // like a stream interruption) and never the stale 429.
          final cancelledWhileSleeping = await Future.any<bool>(<Future<bool>>[
            Future<void>.delayed(Duration(milliseconds: delayMs))
                .then<bool>((_) => false),
            cancelToken.whenCancel.then<bool>(
              (_) => true,
              onError: (_) => true,
            ),
          ]);
          if (cancelledWhileSleeping || cancelToken.isCancelled) {
            throw const StreamCancelledException();
          }
          continue;
        }
      }
    } finally {
      client.close();
      if (!transportCancelToken.isCancelled) {
        transportCancelToken.cancel('closed');
      }
      if (rid.isNotEmpty) {
        final cur = _activeCancelTokens[rid];
        if (identical(cur, cancelToken)) {
          _activeCancelTokens.remove(rid);
        }
        // Clear the yielded tracker so the map cannot grow unbounded.
        _requestYieldedAnything.remove(rid);
      }
    }
  }

  // Non-streaming text generation for utilities like title summarization
  static Future<String> generateText({
    required ProviderConfig config,
    required String modelId,
    required String prompt,
    Map<String, String>? extraHeaders,
    Map<String, dynamic>? extraBody,
    int? thinkingBudget,
    String? sessionId,
    // Optional output cap for utility calls (digest / summary). Providers
    // that need a hard cap (Claude) previously hardcoded 512; a reasoning
    // model that spends it all on thinking would otherwise return an empty
    // summary. Omitted = the provider's existing default/uncapped behaviour.
    int? maxTokens,
  }) async {
    config = config.forModelProtocol(modelId);
    final kind = _apiKind(config);
    // Codex has no non-streaming parse path: its subscription endpoint always
    // streams. Utility calls (title / summary / compression / greeting) route
    // through the streaming aggregator instead (plan C1/C8).
    if (config.oauthProvider == OAuthProvider.chatgpt) {
      return _generateTextViaStream(
        config: config,
        modelId: modelId,
        prompt: prompt,
        extraHeaders: extraHeaders,
        extraBody: extraBody,
        thinkingBudget: thinkingBudget,
        sessionId: sessionId,
        maxTokens: maxTokens,
      );
    }
    final client = _clientFor(
      config,
      CancelToken(),
      sessionId:
          sessionId ??
          oauthStableUuid('${config.id}:${config.baseUrl}:$modelId'),
    );
    final upstreamModelId = _apiModelId(config, modelId);
    final safePrompt = UnicodeSanitizer.sanitize(prompt);
    try {
      if (kind == ProviderKind.openai) {
        if (isOpenAIImageOutputModel(config, modelId)) return '';
        final url = Uri.parse(
          resolveProviderRequestUrl(
            baseUrl: config.baseUrl,
            providerType: 'openai',
            modelId: upstreamModelId,
            chatPath: config.chatPath,
            useResponses: config.useResponseApi == true,
          ).url,
        );
        Map<String, dynamic> body;
        final effectiveInfo = _effectiveModelInfo(config, modelId);
        final isReasoning = effectiveInfo.abilities.contains(
          ModelAbility.reasoning,
        );
        final effort = _openAIEffortForBudget(
          thinkingBudget,
          upstreamModelId,
          config: config,
        );
        final host = Uri.tryParse(config.baseUrl)?.host.toLowerCase() ?? '';
        final providerId = config.id.toLowerCase();
        final modelLower = upstreamModelId.toLowerCase();
        final bool isMimo =
            host.contains('xiaomimimo') ||
            modelLower.startsWith('mimo-') ||
            modelLower.contains('/mimo-');
        final bool isAzureOpenAI = host.contains('openai.azure.com');
        // Azure and MiMo reject `max_tokens` and require the newer key.
        final String completionTokensKey = (isAzureOpenAI || isMimo)
            ? 'max_completion_tokens'
            : 'max_tokens';
        final bool isZhipu = _isZhipuLikeProvider(
          providerId: providerId,
          host: host,
          upstreamModelId: upstreamModelId,
        );
        // Explicit reasoning dialect (plan batch 2 §14), scoped to this
        // utility path: only a wire saved for THIS transport replaces the
        // legacy inline chain. `auto` — and a wire saved for another
        // transport — must stay byte-identical to the pre-dialect behaviour.
        final String? savedWire = reasoningWireForCall(config, modelId);
        final String? chatWire =
            ReasoningWire.optionsFor(ReasoningWireTransport.chat)
                .contains(savedWire)
            ? savedWire
            : null;
        final String? responsesWire =
            ReasoningWire.optionsFor(ReasoningWireTransport.responses)
                .contains(savedWire)
            ? savedWire
            : null;
        if (config.useResponseApi == true) {
          // Inject built-in web_search tool when enabled and supported
          final toolsList = <Map<String, dynamic>>[];
          bool _isResponsesWebSearchSupported(String id) {
            final m = id.toLowerCase();
            if (m.startsWith('gpt-4o')) return true;
            if (m == 'gpt-4.1' || m == 'gpt-4.1-mini') return true;
            if (m.startsWith('o4-mini')) return true;
            if (m == 'o3' || m.startsWith('o3-')) return true;
            if (m.startsWith('gpt-5')) return true;
            return false;
          }

          if (_isResponsesWebSearchSupported(upstreamModelId)) {
            final builtIns = _builtInTools(config, modelId);
            if (builtIns.contains(BuiltInToolNames.search)) {
              Map<String, dynamic> ws = const <String, dynamic>{};
              try {
                final ov = config.modelOverrides[modelId];
                if (ov is Map && ov['webSearch'] is Map) {
                  ws = (ov['webSearch'] as Map).cast<String, dynamic>();
                }
              } catch (_) {}
              final usePreview =
                  (ws['preview'] == true) ||
                  ((ws['tool'] ?? '').toString() == 'preview');
              final entry = <String, dynamic>{
                'type': usePreview ? 'web_search_preview' : 'web_search',
              };
              if (ws['allowed_domains'] is List &&
                  (ws['allowed_domains'] as List).isNotEmpty) {
                entry['filters'] = {
                  'allowed_domains': List<String>.from(
                    (ws['allowed_domains'] as List).map((e) => e.toString()),
                  ),
                };
              }
              if (ws['user_location'] is Map) {
                entry['user_location'] = (ws['user_location'] as Map)
                    .cast<String, dynamic>();
              }
              if (usePreview && ws['search_context_size'] is String) {
                entry['search_context_size'] = ws['search_context_size'];
              }
              toolsList.add(entry);
            }
          }
          body = {
            'model': upstreamModelId,
            'input': [
              {'role': 'user', 'content': safePrompt},
            ],
            if (toolsList.isNotEmpty)
              'tools': _toResponsesToolsFormat(toolsList),
            if (toolsList.isNotEmpty) 'tool_choice': 'auto',
            if (maxTokens != null) 'max_output_tokens': maxTokens,
            if (isReasoning && effort != 'off')
              'reasoning': {
                'summary': 'auto',
                if (effort != 'auto') 'effort': effort,
              },
          };
        } else {
          body = {
            'model': upstreamModelId,
            'messages': [
              {'role': 'user', 'content': safePrompt},
            ],
            'temperature': 0.3,
            if (maxTokens != null) completionTokensKey: maxTokens,
            if (isReasoning && effort != 'off' && effort != 'auto')
              'reasoning_effort': effort,
          };
        }
        // Apply an explicit dialect before the custom-body merge so a custom
        // body still wins (same precedence as the main chat path). The auto
        // branches above remain untouched — this is the B scope.
        if (config.useResponseApi == true) {
          if (responsesWire != null) {
            applyResponsesReasoningWire(
              body,
              wire: responsesWire,
              isReasoning: isReasoning,
              thinkingBudget: thinkingBudget,
              caps: reasoningCapabilitiesForCall(
                ReasoningTransport.openAi,
                upstreamModelId,
                config,
              ),
              effort: effort,
            );
          }
        } else if (chatWire != null) {
          applyChatReasoningWire(
            body,
            wire: chatWire,
            host: host,
            upstreamModelId: upstreamModelId,
            isReasoning: isReasoning,
            thinkingBudget: thinkingBudget,
            caps: reasoningCapabilitiesForCall(
              ReasoningTransport.openAi,
              upstreamModelId,
              config,
            ),
            isZhipu: isZhipu,
            isMimo: isMimo,
            effort: effort,
          );
        }
        final headers = <String, String>{
          'Authorization': 'Bearer ${_apiKeyForRequest(config, modelId)}',
          'Content-Type': 'application/json',
        };
        headers.addAll(_customHeaders(config, modelId));
        if (extraHeaders != null && extraHeaders.isNotEmpty) {
          headers.addAll(extraHeaders);
        }
        final extra = _customBody(config, modelId);
        if (extra.isNotEmpty) (body as Map<String, dynamic>).addAll(extra);
        if (extraBody != null && extraBody.isNotEmpty) {
          (extraBody).forEach((k, v) {
            (body as Map<String, dynamic>)[k] = (v is String)
                ? _parseOverrideValue(v)
                : v;
          });
        }
        _removeKimiK3SamplingParams(
          body as Map<String, dynamic>,
          upstreamModelId,
        );
        _applyGpt55SamplingParams(
          body as Map<String, dynamic>,
          upstreamModelId: upstreamModelId,
          isReasoning: isReasoning,
          thinkingBudget: thinkingBudget,
          config: config,
        );
        _applyOpenRouterClaudePromptCaching(
          body,
          config: config,
          upstreamModelId: upstreamModelId,
        );
        _normalizeMoonshotKimiChatBody(
          body as Map<String, dynamic>,
          upstreamModelId: upstreamModelId,
          isReasoning: isReasoning,
          thinkingBudget: thinkingBudget,
          // The normalizer only shapes chat bodies; a wire saved for another
          // transport must not alter the legacy Responses behaviour.
          wire: config.useResponseApi == true ? null : chatWire,
        );
        // Vendor-specific reasoning knobs for chat-completions compatible hosts (non-streaming)
        if (config.useResponseApi != true && chatWire == null) {
          final off = _isOff(thinkingBudget);
          if (isZhipu || isMimo) {
            // Zhipu BigModel / Xiaomi MiMo: thinking: { type: enabled|disabled }
            if (isReasoning) {
              (body as Map<String, dynamic>)['thinking'] = {
                'type': off ? 'disabled' : 'enabled',
              };
            } else {
              (body as Map<String, dynamic>).remove('thinking');
            }
            (body as Map<String, dynamic>).remove('reasoning_effort');
          }
        }
        if (config.useResponseApi != true && chatWire == null) {
          _applyDeepSeekThinkingKnob(
            body as Map<String, dynamic>,
            host: host,
            modelId: upstreamModelId,
            isReasoning: isReasoning,
            thinkingBudget: thinkingBudget,
          );
        }
        // Ensure Responses tools use the flattened schema even if supplied via overrides
        try {
          if (config.useResponseApi == true &&
              (body as Map<String, dynamic>)['tools'] is List) {
            final raw = ((body as Map<String, dynamic>)['tools'] as List)
                .cast<dynamic>();
            (body as Map<String, dynamic>)['tools'] = _toResponsesToolsFormat(
              raw.map((e) => (e as Map).cast<String, dynamic>()).toList(),
            );
          }
        } catch (_) {}
        final resp = await client.post(
          url,
          headers: headers,
          body: ApiRequestEncoding.encodeJsonBody(body),
        );
        if (resp.statusCode < 200 || resp.statusCode >= 300) {
          throw ApiHttpException(
            resp.statusCode,
            resp.body,
            headers: resp.headers,
          );
        }
        final data = jsonDecode(resp.body);
        if (config.useResponseApi == true) {
          // Prefer SDK-style convenience when present
          final ot = data['output_text'];
          if (ot is String && ot.isNotEmpty) return ot;
          // Aggregate text from `output` list of message blocks
          final out = data['output'];
          if (out is List) {
            final buf = StringBuffer();
            for (final item in out) {
              if (item is! Map) continue;
              final content = item['content'];
              if (content is List) {
                for (final c in content) {
                  if (c is Map &&
                      (c['type'] == 'output_text') &&
                      (c['text'] is String)) {
                    buf.write(c['text']);
                  }
                }
              }
            }
            final s = buf.toString();
            if (s.isNotEmpty) return s;
          }
          return '';
        } else {
          final choices = data['choices'] as List?;
          if (choices != null && choices.isNotEmpty) {
            final msg = choices.first['message'];
            return (msg?['content'] ?? '').toString();
          }
          return '';
        }
      } else if (kind == ProviderKind.claude) {
        final url = Uri.parse(
          resolveProviderRequestUrl(
            baseUrl: config.baseUrl,
            providerType: 'claude',
            modelId: upstreamModelId,
          ).url,
        );
        final isReasoning = _effectiveModelInfo(
          config,
          modelId,
        ).abilities.contains(ModelAbility.reasoning);
        final claudeCaps = reasoningCapabilitiesForCall(
          ReasoningTransport.claude,
          upstreamModelId,
          config,
        );
        // Anthropic requires `max_tokens` to stay strictly above
        // `thinking.budget_tokens`; an always-thinking model also needs room
        // for the answer after its reasoning. Utility calls used to pin 512
        // unconditionally, which turned a reasoning model into a 400 (budget
        // did not fit) or an empty answer (the cap was all thinking).
        var effectiveMaxTokens = maxTokens ?? 512;
        var effectiveThinkingBudget = thinkingBudget;
        if (isReasoning) {
          final alwaysThinking =
              claudeCaps.thinkingAlwaysOn ||
              claudeCaps.supportsAdaptiveThinking;
          if (alwaysThinking && effectiveMaxTokens < 1500) {
            effectiveMaxTokens = 1500;
          }
          if (effectiveThinkingBudget != null && effectiveThinkingBudget > 0) {
            final minimum = effectiveThinkingBudget + 256;
            if (effectiveMaxTokens < minimum) effectiveMaxTokens = minimum;
            effectiveThinkingBudget = claudeThinkingBudgetForMaxTokens(
              effectiveThinkingBudget,
              effectiveMaxTokens,
            );
          }
        }
        final thinking = isReasoning
            ? _claudeThinkingConfig(
                upstreamModelId,
                effectiveThinkingBudget,
                config: config,
              )
            : null;
        // An explicit reasoning wire can inject `budget_tokens` even when the
        // caller left the budget null (for example `claude.budget`). Re-check
        // the actual wire value so Anthropic's `max_tokens > budget_tokens`
        // invariant cannot be bypassed by the pre-check above.
        final wireThinkingBudget = thinking?['budget_tokens'];
        if (wireThinkingBudget is num && wireThinkingBudget > 0) {
          final minimum = wireThinkingBudget.toInt() + 256;
          if (effectiveMaxTokens < minimum) effectiveMaxTokens = minimum;
        }
        final outputConfig = isReasoning
            ? _claudeOutputConfig(
                upstreamModelId,
                effectiveThinkingBudget,
                config: config,
              )
            : null;
        final usesAdaptive =
            isReasoning &&
            _claudeUsesAdaptiveThinking(
              upstreamModelId,
              effectiveThinkingBudget,
              config: config,
            );
        final body = {
          'model': upstreamModelId,
          'max_tokens': effectiveMaxTokens,
          if (!usesAdaptive && !claudeCaps.samplingRequiresNone)
            'temperature': 0.3,
          'messages': [
            {'role': 'user', 'content': safePrompt},
          ],
          if (config.claudePromptCachingEnabled == true)
            'cache_control': ProviderConfig.claudePromptCacheControl(
              config.claudePromptCachingTtl,
            ),
          if (thinking != null) 'thinking': thinking,
          if (outputConfig != null) 'output_config': outputConfig,
        };
        final headers = <String, String>{
          'x-api-key': _apiKeyForRequest(config, modelId),
          'anthropic-version': '2023-06-01',
          'Content-Type': 'application/json',
        };
        headers.addAll(_customHeaders(config, modelId));
        if (extraHeaders != null && extraHeaders.isNotEmpty) {
          headers.addAll(extraHeaders);
        }
        final extra = _customBody(config, modelId);
        if (extra.isNotEmpty) (body as Map<String, dynamic>).addAll(extra);
        if (extraBody != null && extraBody.isNotEmpty) {
          (extraBody).forEach((k, v) {
            (body as Map<String, dynamic>)[k] = (v is String)
                ? _parseOverrideValue(v)
                : v;
          });
        }
        final resp = await client.post(
          url,
          headers: headers,
          body: ApiRequestEncoding.encodeJsonBody(body),
        );
        if (resp.statusCode < 200 || resp.statusCode >= 300) {
          throw ApiHttpException(
            resp.statusCode,
            resp.body,
            headers: resp.headers,
          );
        }
        final data = jsonDecode(resp.body);
        final content = data['content'] as List?;
        if (content != null && content.isNotEmpty) {
          // A thinking block may precede the answer, and the answer may be
          // split across several blocks. Mirror the streaming path: skip
          // `thinking` / `redacted_thinking` and join every real text block.
          final text = StringBuffer();
          for (final block in content) {
            if (block is! Map) continue;
            final type = (block['type'] ?? '').toString();
            if (type == 'thinking' || type == 'redacted_thinking') continue;
            final chunk = block['text'];
            if (chunk is String && chunk.isNotEmpty) text.write(chunk);
          }
          return text.toString();
        }
        return '';
      } else {
        // Google
        final url = resolveProviderRequestUrl(
          baseUrl: config.baseUrl,
          providerType: 'google',
          modelId: upstreamModelId,
          vertexAI: config.vertexAI == true,
          location: config.location,
          projectId: config.projectId,
        ).url;
        final body = {
          'contents': [
            {
              'role': 'user',
              'parts': [
                {'text': safePrompt},
              ],
            },
          ],
          'generationConfig': <String, dynamic>{
            'temperature': 0.3,
            if (maxTokens != null) 'maxOutputTokens': maxTokens,
          },
        };

        // Inject Gemini built-in tools (official API and Vertex).
        final builtIns = _builtInTools(config, modelId);
        if (builtIns.isNotEmpty) {
          final toolsRequest = _buildGeminiToolsRequest(
            modelId: upstreamModelId,
            builtIns: builtIns,
            webFetchEnabled: true,
            geminiTools: null,
            vertexAI: config.vertexAI == true,
          );
          if (toolsRequest.tools.isNotEmpty) {
            (body as Map<String, dynamic>)['tools'] = toolsRequest.tools;
          }
        }
        final headers = <String, String>{'Content-Type': 'application/json'};
        // Add API Key header for non-Vertex
        if (!(config.vertexAI == true)) {
          final apiKey = _apiKeyForRequest(config, modelId);
          if (apiKey.isNotEmpty) {
            headers['x-goog-api-key'] = apiKey;
          }
        }
        // Add Bearer for Vertex via service account JSON
        if (config.vertexAI == true) {
          final token = await _maybeVertexAccessToken(config);
          if (token != null && token.isNotEmpty) {
            headers['Authorization'] = 'Bearer $token';
          }
          final proj = (config.projectId ?? '').trim();
          if (proj.isNotEmpty) headers['X-Goog-User-Project'] = proj;
        }
        headers.addAll(_customHeaders(config, modelId));
        if (extraHeaders != null && extraHeaders.isNotEmpty) {
          headers.addAll(extraHeaders);
        }
        final extra = _customBody(config, modelId);
        if (extra.isNotEmpty) (body as Map<String, dynamic>).addAll(extra);
        if (extraBody != null && extraBody.isNotEmpty) {
          (extraBody).forEach((k, v) {
            (body as Map<String, dynamic>)[k] = (v is String)
                ? _parseOverrideValue(v)
                : v;
          });
        }
        final resp = await client.post(
          Uri.parse(url),
          headers: headers,
          body: ApiRequestEncoding.encodeJsonBody(body),
        );
        if (resp.statusCode < 200 || resp.statusCode >= 300) {
          throw ApiHttpException(
            resp.statusCode,
            resp.body,
            headers: resp.headers,
          );
        }
        final data = (jsonDecode(resp.body) as Map).cast<String, dynamic>();
        _throwIfGeminiPromptBlocked(data);
        final candidates = data['candidates'] as List?;
        if (candidates != null && candidates.isNotEmpty) {
          final cand = candidates.first;
          _throwIfGeminiCandidateFailed(cand);
          final parts = cand['content']?['parts'] as List?;
          if (parts != null && parts.isNotEmpty) {
            // A thought summary may precede the answer, and an answer may be
            // split across several parts. Mirror the streaming path: skip
            // `thought: true` parts and join every real text part.
            final text = StringBuffer();
            for (final part in parts) {
              if (part is! Map) continue;
              if (part['thought'] == true) continue;
              final chunk = part['text'];
              if (chunk is String && chunk.isNotEmpty) text.write(chunk);
            }
            if (text.isNotEmpty) return text.toString();
          }
        }
        return '';
      }
    } finally {
      client.close();
    }
  }

  /// `generateText` fork for Codex: one streaming request, aggregate the text,
  /// no tools, no tool loop. Extra headers/body and the thinking budget keep
  /// their usual meaning.
  static Future<String> _generateTextViaStream({
    required ProviderConfig config,
    required String modelId,
    required String prompt,
    Map<String, String>? extraHeaders,
    Map<String, dynamic>? extraBody,
    int? thinkingBudget,
    String? sessionId,
    int? maxTokens,
  }) async {
    final buffer = StringBuffer();
    await for (final chunk in sendMessageStream(
      config: config,
      modelId: modelId,
      messages: <Map<String, dynamic>>[
        <String, dynamic>{
          'role': 'user',
          'content': UnicodeSanitizer.sanitize(prompt),
        },
      ],
      thinkingBudget: thinkingBudget,
      maxTokens: maxTokens,
      tools: null,
      extraHeaders: extraHeaders,
      extraBody: extraBody,
      stream: true,
      sessionId:
          sessionId ??
          oauthStableUuid('${config.id}:${config.baseUrl}:$modelId'),
    )) {
      if (chunk.content.isNotEmpty) buffer.write(chunk.content);
    }
    return buffer.toString();
  }

  static List<Map<String, dynamic>> _sanitizeMessages(
    List<Map<String, dynamic>> messages,
  ) {
    List<Map<String, dynamic>>? out;
    for (int i = 0; i < messages.length; i++) {
      final m = messages[i];
      final content = m['content'];
      if (content is String) {
        final cleaned = UnicodeSanitizer.sanitize(content);
        if (cleaned != content) {
          out ??= <Map<String, dynamic>>[
            for (int j = 0; j < i; j++) Map<String, dynamic>.from(messages[j]),
          ];
          final copy = Map<String, dynamic>.from(m);
          copy['content'] = cleaned;
          out.add(copy);
          continue;
        }
      }
      if (out != null) out.add(Map<String, dynamic>.from(m));
    }
    return out ?? messages;
  }

  static bool _isOff(int? budget) => ReasoningBudget.isOff(budget);

  static bool _isKimiK3Model(String modelId) => RegExp(
    r'(?:^|[/_:@])kimi-k3(?:$|[-.])',
    caseSensitive: false,
  ).hasMatch(modelId);

  static void _removeKimiK3SamplingParams(
    Map<String, dynamic> body,
    String modelId,
  ) {
    if (!_isKimiK3Model(modelId)) return;
    body.remove('temperature');
    body.remove('top_p');
  }

  static bool _isClaudeModelId(String modelId) {
    final normalized = modelId.trim().toLowerCase();
    return normalized.contains('claude') || normalized.contains('anthropic/');
  }

  static bool _shouldCacheClaudeSystemPrompt(
    ProviderConfig config,
    String upstreamModelId,
  ) {
    return config.claudePromptCachingEnabled == true &&
        BuiltInToolsHelper.isOpenRouterProvider(config) &&
        _isClaudeModelId(upstreamModelId);
  }

  static void _applyOpenRouterClaudePromptCaching(
    Map<String, dynamic> body, {
    required ProviderConfig config,
    required String upstreamModelId,
  }) {
    if (!_shouldCacheClaudeSystemPrompt(config, upstreamModelId)) return;
    body['cache_control'] = ProviderConfig.claudePromptCacheControl(
      config.claudePromptCachingTtl,
    );
  }

  /// Server-side video product items that must never be persisted / replayed
  /// as `responses_output_items` (the video reference is rebuilt each round
  /// from the attachment; frames / PCM / expiring file ids stay out of DB).
  static const Set<String> _responsesVideoServerItemTypes = <String>{
    'video_metadata_call',
    'video_metadata_call_output',
    'video_read_call',
    'video_read_call_output',
  };

  static List<Map<String, dynamic>> _stripResponsesVideoServerItems(
    List<Map<String, dynamic>> items,
  ) => <Map<String, dynamic>>[
    for (final item in items)
      if (!_responsesVideoServerItemTypes.contains(
        (item['type'] ?? '').toString(),
      ))
        item,
  ];

  static List<Map<String, dynamic>> _withResponsesFunctionCallItems(
    List<Map<String, dynamic>> outputItems,
    Iterable<ToolCallInfo> calls,
  ) {
    final replayItems = <Map<String, dynamic>>[
      for (final item in outputItems)
        if (!_responsesVideoServerItemTypes.contains(
          (item['type'] ?? '').toString(),
        ))
          Map<String, dynamic>.from(item),
    ];
    final presentCallIds = replayItems
        .where((item) => item['type'] == 'function_call')
        .map((item) => (item['call_id'] ?? '').toString())
        .where((callId) => callId.isNotEmpty)
        .toSet();

    for (final call in calls) {
      if (call.id.isEmpty || presentCallIds.contains(call.id)) continue;
      var argumentsJson = '{}';
      try {
        argumentsJson = jsonEncode(call.arguments);
      } catch (_) {}
      replayItems.add({
        'type': 'function_call',
        'call_id': call.id,
        'name': call.name,
        'arguments': argumentsJson,
      });
      presentCallIds.add(call.id);
    }

    return replayItems;
  }

  static void _applyGpt55SamplingParams(
    Map<String, dynamic> body, {
    required String upstreamModelId,
    required bool isReasoning,
    int? thinkingBudget,
    ProviderConfig? config,
  }) {
    final caps = reasoningCapabilitiesForCall(
      ReasoningTransport.openAi,
      upstreamModelId,
      config,
    );
    // Catalog `temperature: false` models reject sampling parameters even
    // when reasoning is off; this is a protocol fact, not a reasoning rule.
    if (caps.samplingUnsupported) {
      body.remove('temperature');
      body.remove('top_p');
      return;
    }
    if (!isReasoning || _isOff(thinkingBudget)) return;
    if (caps.samplingRequiresNone) {
      body.remove('temperature');
      body.remove('top_p');
    }
  }

  static bool _isKimiK25Model(String modelId) =>
      modelId.toLowerCase().contains('kimi-k2.5');

  static bool _isKimiOmitsSamplingParamsModel(String upstreamModelId) {
    final lower = upstreamModelId.toLowerCase();
    return lower.contains('kimi-k2.5') || lower.contains('kimi-k2.7');
  }

  static bool _isKimiThinkingModel(String modelId) {
    final lower = modelId.toLowerCase();
    return lower.contains('kimi-k2-thinking') ||
        lower.contains('kimi-k2.5') ||
        lower.contains('kimi-k2.6') ||
        lower.contains('kimi-k2.7');
  }

  static void _removeMoonshotKimiUnsupportedSamplingParams(
    Map<String, dynamic> body,
  ) {
    body.remove('temperature');
    body.remove('top_p');
    body.remove('n');
    body.remove('presence_penalty');
    body.remove('frequency_penalty');
  }

  static bool _isZhipuLikeProvider({
    required String providerId,
    required String host,
    required String upstreamModelId,
  }) {
    final pid = providerId.toLowerCase();
    final h = host.toLowerCase();
    final modelLower = upstreamModelId.toLowerCase();
    return pid.contains('zhipu') ||
        pid.contains('智谱') ||
        h.contains('open.bigmodel.cn') ||
        h.contains('bigmodel') ||
        h == 'api.z.ai' ||
        modelLower.startsWith('glm-');
  }

  /// Normalize the chat-completions body for Moonshot Kimi thinking models
  /// (kimi-k2-thinking / kimi-k2.5 / kimi-k2.7). k2.5/k2.7 use `thinking: {type: enabled|disabled}`
  /// and reject sampling params while thinking; other Kimi thinking models
  /// fall back to the vendor default by omitting `thinking`.
  static void _normalizeMoonshotKimiChatBody(
    Map<String, dynamic> body, {
    required String upstreamModelId,
    required bool isReasoning,
    int? thinkingBudget,
    String? wire,
  }) {
    if (!_isKimiThinkingModel(upstreamModelId)) return;
    // An explicit reasoning dialect owns the thinking keys; keep only the
    // vendor sampling-parameter stripping (plan batch 2 §12.3).
    if (wire != null) {
      if (_isKimiOmitsSamplingParamsModel(upstreamModelId)) {
        _removeMoonshotKimiUnsupportedSamplingParams(body);
      }
      return;
    }

    body.remove('reasoning_effort');
    if (!isReasoning) {
      body.remove('thinking');
      if (_isKimiOmitsSamplingParamsModel(upstreamModelId)) {
        _removeMoonshotKimiUnsupportedSamplingParams(body);
      }
      return;
    }

    if (_isKimiOmitsSamplingParamsModel(upstreamModelId)) {
      body['thinking'] = {
        'type': _isOff(thinkingBudget) ? 'disabled' : 'enabled',
      };
      _removeMoonshotKimiUnsupportedSamplingParams(body);
      return;
    }

    body.remove('thinking');
    if (_isKimiOmitsSamplingParamsModel(upstreamModelId)) {
      _removeMoonshotKimiUnsupportedSamplingParams(body);
    }
  }

  static void _applyDeepSeekThinkingKnob(
    Map<String, dynamic> body, {
    required String host,
    required String modelId,
    required bool isReasoning,
    required int? thinkingBudget,
  }) {
    if (host.contains('openrouter.ai') ||
        (!host.contains('deepseek') &&
            !modelId.toLowerCase().contains('deepseek'))) {
      return;
    }
    body.remove('reasoning_content');
    body.remove('reasoning_budget');
    // reasoning_effort must never reach DeepSeek alongside the Anthropic-style
    // thinking knob (manual §5.3), in either thinking state.
    body.remove('reasoning_effort');
    if (isReasoning) {
      body['thinking'] = {
        'type': _isOff(thinkingBudget) ? 'disabled' : 'enabled',
      };
    } else {
      body.remove('thinking');
    }
  }

  static String _effortForBudget(int? budget) {
    if (budget == null || budget == -1) return 'auto';
    if (_isOff(budget)) return 'off';
    if (budget <= 2000) return 'low';
    if (budget <= 20000) return 'medium';
    return 'high';
  }

  static String _openAIEffortForBudget(
    int? budget,
    String modelId, {
    ProviderConfig? config,
  }) {
    final base = _effortForBudget(budget);
    final capabilities = reasoningCapabilitiesForCall(
      ReasoningTransport.openAi,
      modelId,
      config,
    );
    var requested = base;
    if (base == 'high' && budget != null) {
      if (budget >= ReasoningBudget.max && capabilities.supportsMax) {
        requested = 'max';
      } else if (budget >= ReasoningBudget.xhigh &&
          capabilities.supportsXhigh) {
        requested = 'xhigh';
      }
    }
    requested = capabilities.normalizeOpenAiEffort(requested);
    if (requested == 'max' && !capabilities.supportsMax) {
      return capabilities.supportsXhigh ? 'xhigh' : 'high';
    }
    if (requested == 'xhigh' && !capabilities.supportsXhigh) {
      return 'high';
    }
    return requested;
  }

  static String _claudeEffortForBudget(
    int? budget,
    String modelId, {
    ProviderConfig? config,
  }) {
    if (budget == null || budget == -1) return 'auto';
    if (_isOff(budget)) return 'off';
    if (budget <= 2000) return 'low';
    if (budget <= 20000) return 'medium';

    final capabilities = reasoningCapabilitiesForCall(
      ReasoningTransport.claude,
      modelId,
      config,
    );
    final requested = budget <= 32000
        ? 'high'
        : (budget <= ReasoningBudget.xhigh ? 'xhigh' : 'max');
    if (requested == 'max' && !capabilities.supportsMax) {
      return capabilities.supportsXhigh ? 'xhigh' : 'high';
    }
    if (requested == 'xhigh' && !capabilities.supportsXhigh) {
      return capabilities.supportsMax ? 'max' : 'high';
    }
    return requested;
  }

  static bool _isDeepSeekClaudeCompatible(
    String modelId, {
    ProviderConfig? config,
  }) {
    final lowerModelId = modelId.trim().toLowerCase();
    if (lowerModelId.contains('deepseek')) return true;
    if (config == null) return false;
    final baseUrl = config.baseUrl.trim().toLowerCase();
    final providerId = config.id.trim().toLowerCase();
    final providerName = config.name.trim().toLowerCase();
    return baseUrl.contains('api.deepseek.com') ||
        providerId.contains('deepseek') ||
        providerName.contains('deepseek');
  }

  static Map<String, dynamic>? _claudeThinkingConfig(
    String modelId,
    int? budget, {
    ProviderConfig? config,
  }) {
    final capabilities = reasoningCapabilitiesForCall(
      ReasoningTransport.claude,
      modelId,
      config,
    );
    // Explicit dialect: the user's wire format replaces the auto chain.
    final wire = reasoningWireForCall(config, modelId);
    if (ReasoningWire.isExplicit(wire)) {
      final resolved = resolveClaudeReasoningWire(
        wire: wire,
        isReasoning: true,
        thinkingBudget: budget,
        caps: capabilities,
        effort: _claudeEffortForBudget(budget, modelId, config: config),
      );
      // A wire saved for another transport resolves to inactive; keep the
      // auto chain instead of silently disabling thinking.
      if (resolved.active) return resolved.thinking;
    }
    if (budget == 0 && !capabilities.thinkingAlwaysOn) {
      return {
        'type': capabilities.claudeOffBetweenTools
            ? 'between_tools'
            : 'disabled',
      };
    }
    if (_isDeepSeekClaudeCompatible(modelId, config: config)) {
      return {'type': 'enabled'};
    }
    if (capabilities.thinkingAlwaysOn ||
        capabilities.supportsAdaptiveThinking) {
      return {'type': 'adaptive', 'display': 'summarized'};
    }
    if (budget != null && budget > 0) {
      final effectiveBudget =
          capabilities.supportsXhigh ||
              capabilities.supportsMax ||
              budget <= ReasoningBudget.heavy
          ? budget
          : ReasoningBudget.heavy;
      return {'type': 'enabled', 'budget_tokens': effectiveBudget};
    }
    // Auto on legacy Claude leaves the provider default untouched.
    return null;
  }

  static Map<String, dynamic>? _claudeOutputConfig(
    String modelId,
    int? budget, {
    ProviderConfig? config,
  }) {
    final effort = _claudeEffortForBudget(budget, modelId, config: config);
    final wire = reasoningWireForCall(config, modelId);
    if (ReasoningWire.isExplicit(wire)) {
      final resolved = resolveClaudeReasoningWire(
        wire: wire,
        isReasoning: true,
        thinkingBudget: budget,
        caps: reasoningCapabilitiesForCall(
          ReasoningTransport.claude,
          modelId,
          config,
        ),
        effort: effort,
      );
      if (resolved.active) return resolved.outputConfig;
    }
    final capabilities = reasoningCapabilitiesForCall(
      ReasoningTransport.claude,
      modelId,
      config,
    );
    if (effort == 'auto') return null;
    if (effort == 'off') {
      // Always-thinking models clamp Off to the lowest explicit tier; other
      // models simply omit output_config while thinking is disabled.
      if (!capabilities.thinkingAlwaysOn) return null;
      return {'effort': capabilities.claudeOffEffort ?? 'low'};
    }
    if (_isDeepSeekClaudeCompatible(modelId, config: config)) {
      return {'effort': effort == 'xhigh' || effort == 'max' ? 'max' : 'high'};
    }
    if (!capabilities.supportsAdaptiveThinking) return null;
    return {'effort': effort};
  }

  static bool _claudeUsesAdaptiveThinking(
    String modelId,
    int? budget, {
    ProviderConfig? config,
  }) {
    final capabilities = reasoningCapabilitiesForCall(
      ReasoningTransport.claude,
      modelId,
      config,
    );
    final wire = reasoningWireForCall(config, modelId);
    if (ReasoningWire.isExplicit(wire)) {
      final resolved = resolveClaudeReasoningWire(
        wire: wire,
        isReasoning: true,
        thinkingBudget: budget,
        caps: capabilities,
        effort: _claudeEffortForBudget(budget, modelId, config: config),
      );
      if (resolved.active) return resolved.usesAdaptive;
    }
    if (budget == 0) {
      return capabilities.thinkingAlwaysOn ||
          capabilities.claudeOffBetweenTools;
    }
    return capabilities.supportsAdaptiveThinking;
  }

  // Structural JSON Schema repair shared by every transport.
  //
  // Ensures objects carry a `properties` map, arrays carry `items`, and every
  // `required` entry exists in `properties`. Only adds missing structure; it
  // never removes schema keywords (OpenAI / Claude keep `additionalProperties`,
  // numeric bounds and `default` — Phase 1 §2.3).
  static Map<String, dynamic> _repairSchemaStructure(
    Map<String, dynamic> schema,
  ) {
    final result = Map<String, dynamic>.from(schema);

    final rawProps = result['properties'];
    final isObject = result['type'] == 'object';
    if (rawProps is Map || isObject) {
      final props = <String, dynamic>{};
      if (rawProps is Map) {
        rawProps.forEach((key, value) {
          props[key.toString()] = value is Map
              ? _repairSchemaStructure(Map<String, dynamic>.from(value))
              : value;
        });
      }

      // Gemini requires every entry in `required` to exist in `properties`
      final req = result['required'];
      if (req is List) {
        for (final r in req) {
          final name = r.toString();
          if (!props.containsKey(name)) {
            props[name] = <String, dynamic>{
              'type': 'string',
            }; // Fallback to a simple string field
          }
        }
      }
      result['properties'] = props;
    }

    // Handle array items recursively (top-level and nested arrays alike).
    if (result['items'] is Map) {
      result['items'] = _repairSchemaStructure(
        Map<String, dynamic>.from(result['items'] as Map),
      );
    } else if (result['type'] == 'array' && result['items'] is! Map) {
      // Missing, boolean (`items: true` is valid JSON Schema but not a Gemini
      // Schema message) or tuple-list `items` — fall back to a permissive
      // string array.
      result['items'] = <String, dynamic>{'type': 'string'};
    }

    return result;
  }

  // Gemini Developer API (generativelanguage v1beta) only accepts a strict
  // subset of JSON Schema keywords; any other key fails the request with
  // 400 INVALID_ARGUMENT ("Unknown name ..."). Native Gemini transport only:
  // OpenAI / Claude paths keep these keywords (Phase 1 §2.3).
  static const Set<String> _geminiSchemaAllowedKeys = <String>{
    'type',
    'description',
    'properties',
    'required',
    'items',
    'enum',
    'minimum',
    'maximum',
    'minLength',
    'maxLength',
    'minItems',
    'maxItems',
    'nullable',
  };

  // Normalize JSON Schema constructs Google Gemini cannot accept verbatim:
  // nullable unions (`anyOf: [T, null]`, `type: ["string", "null"]`) become
  // `nullable: true` on the concrete branch, matching upstream
  // `json_schema_utils` rules. Other `anyOf` variants are stripped later by
  // the Gemini keyword whitelist.
  static Map<String, dynamic> _normalizeSchemaForGemini(
    Map<String, dynamic> schema,
  ) {
    final result = Map<String, dynamic>.from(schema);

    bool isNullBranch(dynamic branch) {
      if (branch is! Map) return false;
      final t = branch['type'];
      if (t == 'null') return true;
      return t is List &&
          t.isNotEmpty &&
          t.every((e) => e.toString() == 'null');
    }

    final anyOf = result['anyOf'];
    if (anyOf is List && anyOf.length == 2) {
      final nullIndex = anyOf.indexWhere(isNullBranch);
      if (nullIndex >= 0) {
        final other = anyOf[1 - nullIndex];
        if (other is Map) {
          final outer = Map<String, dynamic>.from(result)..remove('anyOf');
          if (outer['type'] == null) outer.remove('type');
          final merged = <String, dynamic>{
            ...Map<String, dynamic>.from(other),
            ...outer,
          };
          merged['nullable'] = true;
          return _normalizeSchemaForGemini(merged);
        }
      }
    }

    final rawType = result['type'];
    if (rawType is List) {
      final nonNull = rawType
          .map((e) => e.toString())
          .where((e) => e != 'null')
          .toList();
      if (rawType.any((e) => e.toString() == 'null')) {
        result['nullable'] = true;
      }
      if (nonNull.length == 1) {
        result['type'] = nonNull.first;
      }
    }

    if (result['properties'] is Map) {
      final props = <String, dynamic>{};
      (result['properties'] as Map).forEach((key, value) {
        props[key.toString()] = value is Map
            ? _normalizeSchemaForGemini(Map<String, dynamic>.from(value))
            : value;
      });
      result['properties'] = props;
    }
    if (result['items'] is Map) {
      result['items'] = _normalizeSchemaForGemini(
        Map<String, dynamic>.from(result['items'] as Map),
      );
    }
    return result;
  }

  static Map<String, dynamic> _sanitizeSchemaForGemini(
    Map<String, dynamic> schema, {
    bool vertexAI = false,
  }) {
    final result = Map<String, dynamic>.from(schema);
    if (vertexAI) result.remove('pattern');

    // Clean children before filtering this node's keys so synthesized
    // `properties` / `items` survive.
    if (result['properties'] is Map) {
      final props = <String, dynamic>{};
      (result['properties'] as Map).forEach((key, value) {
        props[key.toString()] = value is Map
            ? _sanitizeSchemaForGemini(
                Map<String, dynamic>.from(value),
                vertexAI: vertexAI,
              )
            : value;
      });
      result['properties'] = props;
    }
    if (result['items'] is Map) {
      result['items'] = _sanitizeSchemaForGemini(
        Map<String, dynamic>.from(result['items'] as Map),
        vertexAI: vertexAI,
      );
    }

    // Gemini only accepts string enums. Coerce numeric/boolean values under a
    // string schema; otherwise drop the enum so the request stays valid.
    final enumValues = result['enum'];
    if (enumValues is List && !enumValues.every((e) => e is String)) {
      if (result['type'] == 'string') {
        result['enum'] = enumValues.map((e) => e?.toString() ?? '').toList();
      } else {
        result.remove('enum');
      }
    }

    result.removeWhere((key, _) => !_geminiSchemaAllowedKeys.contains(key));
    return result;
  }

  // Clean JSON Schema for Google Gemini API strict validation.
  //
  // Normalize nullable unions, structurally repair (missing `items` /
  // `properties` / `required` entries), then strip keywords the API rejects
  // (for example `additionalProperties`, `default`, `format`, non-nullable
  // `anyOf`). Native Gemini transport only — OpenAI-compatible paths must
  // call `_repairSchemaStructure` so they keep `additionalProperties` and
  // bounds.
  static Map<String, dynamic> _cleanSchemaForGemini(
    Map<String, dynamic> schema, {
    bool vertexAI = false,
  }) => _sanitizeSchemaForGemini(
    _repairSchemaStructure(_normalizeSchemaForGemini(schema)),
    vertexAI: vertexAI,
  );

  static Map<String, dynamic> _openRouterWebFetchEntry(
    ProviderConfig config,
    String modelId,
  ) {
    Map<String, dynamic> wf = const <String, dynamic>{};
    try {
      final ov = config.modelOverrides[modelId];
      if (ov is Map && ov['webFetch'] is Map) {
        wf = (ov['webFetch'] as Map).cast<String, dynamic>();
      }
    } catch (_) {}
    final parameters = <String, dynamic>{};
    final engine = (wf['engine'] ?? '').toString().trim();
    if (engine.isNotEmpty) parameters['engine'] = engine;
    final maxUses = (wf['maxUses'] ?? wf['max_uses']) as int?;
    if (maxUses != null && maxUses > 0) {
      parameters['max_uses'] = maxUses.clamp(1, 20);
    }
    final maxContentTokens =
        (wf['maxContentTokens'] ?? wf['max_content_tokens']) as int?;
    if (maxContentTokens != null && maxContentTokens > 0) {
      parameters['max_content_tokens'] = maxContentTokens.clamp(1024, 200000);
    }
    final allowed = _stringList(wf['allowedDomains'] ?? wf['allowed_domains']);
    if (allowed.isNotEmpty) parameters['allowed_domains'] = allowed;
    final blocked = _stringList(wf['blockedDomains'] ?? wf['blocked_domains']);
    if (blocked.isNotEmpty) parameters['blocked_domains'] = blocked;
    return <String, dynamic>{
      'type': 'openrouter:web_fetch',
      'parameters': parameters,
    };
  }

  static List<String> _stringList(dynamic value) {
    if (value is! List) return const <String>[];
    final out = <String>[];
    final seen = <String>{};
    for (final item in value) {
      final text = item.toString().trim();
      if (text.isEmpty || !seen.add(text)) continue;
      out.add(text);
    }
    return out;
  }

  // Repair OpenAI-format tool schemas before sending to compatible backends.
  // Structural repairs only: OpenAI / Claude keep `additionalProperties` and
  // numeric bounds (Phase 1 §2.3). The native Gemini transport applies its
  // strict keyword whitelist separately in `_sanitizeSchemaForGemini`.
  static List<Map<String, dynamic>> _cleanToolsForCompatibility(
    List<Map<String, dynamic>> tools,
  ) {
    final cleaned = tools.map((tool) {
      final result = Map<String, dynamic>.from(tool);
      final fn = result['function'];
      if (fn is Map) {
        final fnMap = Map<String, dynamic>.from(fn as Map);
        final params = fnMap['parameters'];
        if (params is Map) {
          // Structural repairs only: OpenAI / Claude keep
          // `additionalProperties` and numeric bounds (Phase 1 §2.3).
          fnMap['parameters'] = _repairSchemaStructure(
            Map<String, dynamic>.from(params),
          );
        }
        result['function'] = fnMap;
      }
      return result;
    }).toList();
    // print('[ChatApi/Tools] Cleaned ${cleaned.length} tools: ${jsonEncode(cleaned)}');
    return cleaned;
  }

  /// Test seam — Gemini-only schema cleanup (structural repair + strict
  /// keyword whitelist) used by the native Gemini transport.
  @visibleForTesting
  static Map<String, dynamic> debugCleanSchemaForGemini(
    Map<String, dynamic> schema, {
    bool vertexAI = false,
  }) => _cleanSchemaForGemini(schema, vertexAI: vertexAI);

  /// Test seam — OpenAI Chat Completions compatibility cleanup (structural
  /// repair only; keeps `additionalProperties` and numeric bounds).
  @visibleForTesting
  static List<Map<String, dynamic>> debugCleanToolsForCompatibility(
    List<Map<String, dynamic>> tools,
  ) => _cleanToolsForCompatibility(tools);

  // Convert Chat Completions style tools to Responses API style
  // { type: 'function', name, description?, parameters?, strict? }
  static List<Map<String, dynamic>> _toResponsesToolsFormat(
    List<Map<String, dynamic>> tools,
  ) {
    return tools.map((tool) {
      // Keep non-function tools (e.g., web_search) unchanged
      if ((tool['type'] ?? '').toString() != 'function') {
        return Map<String, dynamic>.from(tool);
      }

      // If already flattened (no nested 'function'), return as-is
      if (tool['function'] is! Map) {
        return Map<String, dynamic>.from(tool);
      }

      final fn = Map<String, dynamic>.from(tool['function'] as Map);
      final out = <String, dynamic>{
        'type': 'function',
        if (fn['name'] != null) 'name': fn['name'],
        if (fn['description'] != null) 'description': fn['description'],
      };
      final params = fn['parameters'];
      if (params is Map<String, dynamic>) {
        // Ensure parameters stays as-is (schema)
        out['parameters'] = params;
      }
      // Preserve strict flag if present (either at tool-level or function-level)
      final strict = (tool['strict'] ?? fn['strict']);
      if (strict is bool) {
        out['strict'] = strict;
      }
      return out;
    }).toList();
  }

  /// Always-on structured summary for a failed (4xx/5xx) HTTP request.
  ///
  /// Replaces the old raw-body logger, which wrote up to 64 KiB of the request
  /// body to `logs/wire_errors.log` on every failure — a privacy leak (image
  /// base64, system prompts, user text, tool arguments) and a large allocation
  /// (`request.body` re-decodes the whole byte buffer).
  ///
  /// Only bounded counters and error codes are recorded. Body size is read from
  /// `request.bodyBytes.length`; the raw body is never touched. Failures are
  /// still always-on (independent of the user logging toggle) because they are
  /// rare and are the primary diagnostic for provider compatibility bugs.
  /// [label] distinguishes the initial request from follow-up rounds.
  static void _logFailedRequestSummary({
    String? debugRequestId,
    required String label,
    required int statusCode,
    required int bodyBytes,
    VisionImageTarget? target,
    VisionImageProfile? profile,
    VisionRequestImagePlan? visionPlan,
    ToolImagePlan? imagePlan,
  }) {
    final ridTag = (debugRequestId == null || debugRequestId.isEmpty)
        ? null
        : 'req:$debugRequestId';
    final tag = ['chat-api', ?ridTag].nonNulls.join('/');
    final plan = visionPlan;
    final toolPlan = imagePlan ?? plan?.toolImagePlan ?? ToolImagePlan.empty;
    final issueCounts = <String, int>{};
    for (final issue in plan?.issues ?? const <VisionImageIssue>[]) {
      issueCounts[issue.code] = (issueCounts[issue.code] ?? 0) + 1;
    }
    for (final error in toolPlan.errors) {
      final code = 'tool:${error.code}';
      issueCounts[code] = (issueCounts[code] ?? 0) + 1;
    }
    final issues = issueCounts.entries
        .take(8)
        .map((e) => '${e.key}:${e.value}')
        .join(',');
    final buf = StringBuffer()
      ..write('HTTP error request summary ($label) ')
      ..write('status=$statusCode ')
      ..write(
        'bodyBytes=$bodyBytes/${ApiRequestEncoding.defaultMaxJsonBodyBytes} ',
      );
    if (target != null) buf.write('target=${target.name} ');
    if (profile != null) buf.write('profile=${profile.name} ');
    if (plan != null) {
      buf
        ..write('images=${plan.messageImageCount} ')
        ..write('toolImages=${toolPlan.totalImages} ')
        ..write('base64=${plan.totalBase64Bytes} ')
        ..write('passThrough=${plan.passThroughCount} ')
        ..write('omitted=${plan.omittedCount} ');
    }
    if (issues.isNotEmpty) buf.write('issues=$issues ');
    FlutterLogger.logWireError(buf.toString().trimRight(), tag: tag);
  }

  static Stream<ChatStreamChunk> _sendOpenAIStream(
    http.Client client,
    ProviderConfig config,
    String modelId,
    List<Map<String, dynamic>> messages, {
    List<String>? userImagePaths,
    int? thinkingBudget,
    double? temperature,
    double? topP,
    int? maxTokens,
    List<Map<String, dynamic>>? tools,
    Map<String, String>? extraHeaders,
    Map<String, dynamic>? extraBody,
    bool stream = true,
    bool webFetchEnabled = true,
    String? imageAspectRatio,
    ToolImagePlan? imagePlan,
    VisionRequestImagePlan? visionPlan,
    // Failure-summary context (plan §A): target + profile only; the summary
    // helper never receives the request body.
    VisionImageTarget? visionTarget,
    VisionImageProfile visionImageProfile = VisionImageProfile.user,
    StreamAttemptFlags? flags,
    // Wire-capture diagnostics: tag for the on-error wire logger (see
    // [sendMessageStream.debugRequestId]).
    String? debugRequestId,
    // Stable conversation id used for `prompt_cache_key` on official OpenAI
    // endpoints (docs/manual_compression_plan.md decision 3).
    String? sessionId,
    // Stop token for result-image downloads in the chat fallback.
    CancelToken? downloadCancelToken,
    // Stop token for Responses media uploads / preflight cancellation.
    CancelToken? cancelToken,
  }) async* {
    final upstreamModelId = _apiModelId(config, modelId);
    // Result-image downloads are deduped per stream: a provider that re-sends
    // the same `image_url` delta must not download it twice.
    final chatImageCache = <String, String>{};
    final url = Uri.parse(
      resolveProviderRequestUrl(
        baseUrl: config.baseUrl,
        providerType: 'openai',
        modelId: upstreamModelId,
        chatPath: config.chatPath,
        useResponses: config.useResponseApi == true,
      ).url,
    );
    // OpenRouter server-side web fetch (chat-completions only). It is a
    // server tool in the normal `tools` array; `plugins:[{id:'web'}]` remains
    // the separate search plugin.
    if (webFetchEnabled &&
        config.useResponseApi != true &&
        BuiltInToolsHelper.isNativeWebFetchEnabled(
          cfg: config,
          modelId: modelId,
        )) {
      final augmented = <Map<String, dynamic>>[...?tools];
      final exists = augmented.any(
        (tool) => (tool['type'] ?? '').toString() == 'openrouter:web_fetch',
      );
      if (!exists) augmented.add(_openRouterWebFetchEntry(config, modelId));
      tools = augmented;
    }
    // Chat-completions wire-shape guard (see [_normalizeOpenAiCompatMessageContent]):
    // strict validators reject image-only content arrays on any message and
    // non-string content on assistant / tool messages. Applied here so the
    // Responses-API branch is untouched while both the initial request and
    // the follow-up rounds below start from a normalized list.
    if (config.useResponseApi != true) {
      messages = _normalizeOpenAiCompatMessageContent(messages);
    }

    final effectiveInfo = _effectiveModelInfo(config, modelId);
    final isReasoning = effectiveInfo.abilities.contains(
      ModelAbility.reasoning,
    );
    final wantsImageOutput = effectiveInfo.output.contains(Modality.image);
    final bool canImageInput = effectiveInfo.input.contains(Modality.image);

    final effort = _openAIEffortForBudget(
      thinkingBudget,
      upstreamModelId,
      config: config,
    );
    final host = Uri.tryParse(config.baseUrl)?.host.toLowerCase() ?? '';
    final providerId = config.id.toLowerCase();
    final modelLower = upstreamModelId.toLowerCase();
    final bool isAzureOpenAI = host.contains('openai.azure.com');
    final bool isMimoHost = host.contains('xiaomimimo');
    final bool isMimoModel =
        modelLower.startsWith('mimo-') || modelLower.contains('/mimo-');
    final bool isMimo = isMimoHost || isMimoModel;
    final bool isZhipu = _isZhipuLikeProvider(
      providerId: providerId,
      host: host,
      upstreamModelId: upstreamModelId,
    );
    // Custom reasoning wire (plan batch 2): resolved once per request and
    // threaded through every retry/follow-up body builder.
    final String? reasoningWire = reasoningWireForCall(config, modelId);
    final ReasoningCapabilities reasoningCaps = reasoningCapabilitiesForCall(
      ReasoningTransport.openAi,
      upstreamModelId,
      config,
    );
    // Catalog replay-field candidates (plan batch 1 §7.1). A miss keeps the
    // existing vendor rules untouched.
    final catalogEntry = ModelCatalog.instance?.lookup(
      providerId: config.catalogProviderId,
      host: host,
      modelId: upstreamModelId,
    );
    final catalogInterleaved = catalogEntry?.interleavedField;
    final bool needsReasoningEcho =
        (host.contains('deepseek') ||
            modelLower.contains('deepseek') ||
            isMimo ||
            isZhipu ||
            _isKimiThinkingModel(upstreamModelId) ||
            catalogInterleaved == 'reasoning_content') &&
        isReasoning;
    // OpenRouter reasoning models require preserving `reasoning_details` across tool-calling turns.
    final bool preserveReasoningDetails =
        (host.contains('openrouter.ai') ||
            catalogInterleaved == 'reasoning_details') &&
        isReasoning;
    final String completionTokensKey = (isAzureOpenAI || isMimo)
        ? 'max_completion_tokens'
        : 'max_tokens';
    void _setMaxTokens(Map<String, dynamic> map) {
      if (maxTokens != null) map[completionTokensKey] = maxTokens;
    }

    // Responses media state. A single send attempt rebuilds the media input
    // and body when a cached Files API id is rejected (400/404 file_expired);
    // that retry does not consume the L1 transient retry budget.
    final bool isResponses = config.useResponseApi == true;
    final ResponsesMediaSupport responsesSupport = isResponses
        ? ResponsesMediaSupport.resolve(config, upstreamModelId)
        : ResponsesMediaSupport.none;
    final String pinnedApiKey = _apiKeyForRequest(config, modelId);
    final String? mediaConversationId = (sessionId ?? '').trim().isNotEmpty
        ? sessionId!.trim()
        : null;
    final Map<String, dynamic> responsesOverrides = <String, dynamic>{
      ..._customBody(config, modelId),
    };
    if (extraBody != null) {
      extraBody.forEach((k, v) {
        responsesOverrides[k] = (v is String) ? _parseOverrideValue(v) : v;
      });
    }
    ResponsesFiles? responsesFiles;
    if (isResponses &&
        responsesSupport == ResponsesMediaSupport.audioAndVideo) {
      responsesFiles = ResponsesFiles(
        clientFactory: () => _mediaUploadClientFor(config, cancelToken),
        headers: _mediaUploadHeaders(config, modelId, pinnedApiKey),
        providerId: config.id,
        conversationId: mediaConversationId,
      );
    }
    ResponsesMediaInput? activeMedia;
    late Map<String, dynamic> body;
    late http.StreamedResponse response;
    late http.Request request;
    Uint8List? encodedBodyBytes;

    for (var mediaAttempt = 0; mediaAttempt < 2; mediaAttempt++) {
      activeMedia = null;
      encodedBodyBytes = null;
      if (config.useResponseApi == true) {
        final input = <Map<String, dynamic>>[];
        // Extract system messages into `instructions` (Responses API best practice)
        String instructions = '';
        // Prepare tools list for Responses path (may be augmented with built-in web search)
        final List<Map<String, dynamic>> toolList = [];
        if (tools != null && tools.isNotEmpty) {
          for (final t in tools) {
            if (t is Map<String, dynamic>) {
              toolList.add(Map<String, dynamic>.from(t));
            }
          }
        }

        final builtIns = _builtInTools(config, modelId);
        void addResponsesBuiltInTool(Map<String, dynamic> entry) {
          final type = (entry['type'] ?? '').toString();
          if (type.isEmpty) return;
          final exists = toolList.any(
            (e) => (e['type'] ?? '').toString() == type,
          );
          if (!exists) toolList.add(entry);
        }

        // OpenAI built-in tools (Responses API)
        if (builtIns.contains(BuiltInToolNames.codeInterpreter)) {
          addResponsesBuiltInTool({
            'type': 'code_interpreter',
            'container': {'type': 'auto', 'memory_limit': '4g'},
          });
        }
        if (builtIns.contains(BuiltInToolNames.imageGeneration)) {
          addResponsesBuiltInTool({'type': 'image_generation'});
        }

        // Built-in web search for Responses API when enabled on supported models
        bool _isResponsesWebSearchSupported(String id) {
          final m = id.toLowerCase();
          if (m.startsWith('gpt-4o')) return true; // gpt-4o, gpt-4o-mini
          if (m == 'gpt-4.1' || m == 'gpt-4.1-mini') return true;
          if (m.startsWith('o4-mini')) return true;
          if (m == 'o3' || m.startsWith('o3-')) return true;
          if (m.startsWith('gpt-5'))
            return true; // supports reasoning web search
          return false;
        }

        if (_isResponsesWebSearchSupported(upstreamModelId)) {
          if (builtIns.contains(BuiltInToolNames.search)) {
            // Optional per-model configuration under modelOverrides[modelId]['webSearch']
            Map<String, dynamic> ws = const <String, dynamic>{};
            try {
              final ov = config.modelOverrides[modelId];
              if (ov is Map && ov['webSearch'] is Map) {
                ws = (ov['webSearch'] as Map).cast<String, dynamic>();
              }
            } catch (_) {}
            final usePreview =
                (ws['preview'] == true) ||
                ((ws['tool'] ?? '').toString() == 'preview');
            final entry = <String, dynamic>{
              'type': usePreview ? 'web_search_preview' : 'web_search',
            };
            // Domain filters
            if (ws['allowed_domains'] is List &&
                (ws['allowed_domains'] as List).isNotEmpty) {
              entry['filters'] = {
                'allowed_domains': List<String>.from(
                  (ws['allowed_domains'] as List).map((e) => e.toString()),
                ),
              };
            }
            // User location
            if (ws['user_location'] is Map) {
              entry['user_location'] = (ws['user_location'] as Map)
                  .cast<String, dynamic>();
            }
            // Search context size (preview tool only)
            if (usePreview && ws['search_context_size'] is String) {
              entry['search_context_size'] = ws['search_context_size'];
            }
            addResponsesBuiltInTool(entry);
            // Optionally request sources in output
            if (ws['include_sources'] == true) {
              // Merge/append include array
              // We'll add this after input loop when building body
            }
          }
        }
        final mediaToolList = _toResponsesToolsFormat(toolList);
        final ResponsesMediaInput media = ResponsesMediaInput(
          files: responsesFiles,
          overrides: responsesOverrides,
          tools: mediaToolList,
          fixPath: SandboxPathResolver.fix,
        );
        activeMedia = media;
        int lastUserIndex = -1;
        for (int i = messages.length - 1; i >= 0; i--) {
          if ((messages[i]['role'] ?? '').toString() == 'user') {
            lastUserIndex = i;
            break;
          }
        }
        if (lastUserIndex >= 0) {
          var latestHasAudio = false;
          var latestHasVideo = false;
          final latestMedia = messages[lastUserIndex]['_native_media'];
          if (latestMedia is List) {
            for (final rawDescriptor in latestMedia) {
              if (rawDescriptor is! Map) continue;
              final kind = (rawDescriptor['kind'] ?? '').toString();
              if (kind == 'video') {
                latestHasVideo = true;
              } else if (kind == 'audio') {
                latestHasAudio = true;
              }
            }
          }
          ResponsesMediaInput.validateLatest(
            support: responsesSupport,
            hasAudio: latestHasAudio,
            hasVideo: latestHasVideo,
          );
        }
        // Collect the last assistant image to attach to the new user message
        String? lastAssistantImageUrl;
        for (int i = 0; i < messages.length; i++) {
          final m = messages[i];
          final isLast = i == messages.length - 1;
          final raw = (m['content'] ?? '').toString();
          final roleRaw = (m['role'] ?? 'user').toString();

          // Responses API supports a top-level `instructions` field that has higher priority
          if (roleRaw == 'system') {
            if (raw.isNotEmpty) {
              instructions = instructions.isEmpty
                  ? raw
                  : (instructions + '\n\n' + raw);
            }
            continue;
          }

          // Handle replayed tool result messages (role: 'tool') → function_call_output
          if (roleRaw == 'tool') {
            final toolCallId = (m['tool_call_id'] ?? '').toString();
            final content = (m['content'] ?? '').toString();
            final resolution = imagePlan?.byMessageIndex[i];
            final attachedImages =
                resolution?.images ?? const <ToolImagePayload>[];
            final hasImages = attachedImages.isNotEmpty;
            final cleanText = resolution?.cleanText ?? content;
            final output = !hasImages
                ? content
                : <Map<String, dynamic>>[
                    {
                      'type': 'input_text',
                      'text': cleanText.isEmpty ? '(no output)' : cleanText,
                    },
                    for (final image in attachedImages)
                      {
                        'type': 'input_image',
                        'image_url':
                            'data:${image.mime};base64,${base64Encode(image.bytes)}',
                        'detail': 'auto',
                      },
                  ];
            if (toolCallId.isNotEmpty) {
              input.add({
                'type': 'function_call_output',
                'call_id': toolCallId,
                'output': output,
              });
            }
            continue;
          }

          final isAssistant = roleRaw == 'assistant';

          // Responses audio/video descriptors attached by the message builder
          // (last user turn only). Latest-turn errors abort the request (typed
          // error); historical media degrades to a text placeholder.
          final mediaParts = <Map<String, dynamic>>[];
          final rawMedia = m['_native_media'];
          if (!isAssistant && rawMedia is List && rawMedia.isNotEmpty) {
            final isLatestUser = i == lastUserIndex;
            for (final rawDescriptor in rawMedia) {
              if (rawDescriptor is! Map) continue;
              final descriptor = rawDescriptor;
              final partPath = (descriptor['path'] ?? '').toString();
              final partMime = (descriptor['mime'] ?? '').toString();
              final partKind = (descriptor['kind'] ?? '').toString();
              final isVideo = partKind == 'video';
              final placeholder = <String, dynamic>{
                'type': 'input_text',
                'text': isVideo
                    ? '[Earlier video attachment unavailable.]'
                    : '[Earlier audio attachment unavailable.]',
              };
              try {
                mediaParts.add(
                  await media.build(
                    support: responsesSupport,
                    upstreamId: upstreamModelId,
                    uri: partPath,
                    mime: partMime,
                    video: isVideo,
                  ),
                );
              } on ResponsesMediaError {
                if (isLatestUser) rethrow;
                mediaParts.add(placeholder);
              } on FileSystemException {
                if (isLatestUser) {
                  throw const ResponsesMediaError(
                    ResponsesMediaError.fileUnreadable,
                    'The media attachment is missing or unreadable.',
                  );
                }
                mediaParts.add(placeholder);
              } on FormatException {
                if (isLatestUser) {
                  throw const ResponsesMediaError(
                    ResponsesMediaError.unsupportedAudioFormat,
                    'Unsupported Responses audio format. Use WAV, MP3, M4A or '
                    'OGG.',
                  );
                }
                mediaParts.add(placeholder);
              } on UnsupportedError {
                if (isLatestUser) {
                  throw const ResponsesMediaError(
                    ResponsesMediaError.unsupportedAudioConnection,
                    'This connection does not support this attachment type.',
                  );
                }
                mediaParts.add(placeholder);
              }
            }
          }

          // Handle replayed assistant messages carrying tool_calls → function_call items
          if (isAssistant && m['tool_calls'] is List) {
            final toolCalls = m['tool_calls'] as List;
            // Kernel path: the round's raw output items are carried on the
            // neutral assistant message via `assistantExtras`; replay them
            // verbatim (message item included) and append any function_call
            // items missing from the raw set, so follow-up rounds stay
            // byte-identical to the streamed response.
            final rawOutputItems = m['responses_output_items'];
            if (rawOutputItems is List && rawOutputItems.isNotEmpty) {
              final callInfos = <ToolCallInfo>[
                for (final tc in toolCalls)
                  if (tc is Map)
                    ToolCallInfo(
                      id: (tc['id'] ?? '').toString(),
                      name:
                          ((tc['function'] is Map)
                                  ? (tc['function'] as Map)['name']
                                  : null)
                              ?.toString() ??
                          '',
                      arguments: _decodeToolArguments(
                        (tc['function'] is Map)
                            ? (tc['function'] as Map)['arguments']
                            : null,
                        ((tc['function'] is Map)
                                    ? (tc['function'] as Map)['name']
                                    : null)
                                ?.toString() ??
                            '',
                      ).arguments,
                    ),
              ];
              input.addAll(
                _withResponsesFunctionCallItems(
                  rawOutputItems
                      .map((e) => (e as Map).cast<String, dynamic>())
                      .toList(),
                  callInfos,
                ),
              );
            } else {
              for (final tc in toolCalls) {
                if (tc is! Map) continue;
                final callId = (tc['id'] ?? '').toString();
                final fn = tc['function'];
                if (fn is! Map) continue;
                final name = (fn['name'] ?? '').toString();
                final arguments = (fn['arguments'] ?? '{}').toString();
                if (callId.isNotEmpty && name.isNotEmpty) {
                  input.add({
                    'type': 'function_call',
                    'call_id': callId,
                    'name': name,
                    'arguments': arguments,
                  });
                }
              }
            }
            // Skip adding the assistant message content if it only contains tool calls
            if (raw.trim().isEmpty || raw.trim() == '\n\n') continue;
          }

          // Unified planner path: one clean text + normalized images per
          // message. Assistant turns never carry input_image blocks here; the
          // planner already attached their newest valid image to the tail user
          // turn (deduped) per ADR-7.
          final msgPlan = visionPlan?.byMessageIndex[i];
          if (msgPlan != null) {
            if (isAssistant) {
              input.add({
                'type': 'message',
                'role': 'assistant',
                'status': 'completed',
                'content': <Map<String, dynamic>>[
                  {'type': 'output_text', 'text': msgPlan.cleanText},
                ],
              });
              continue;
            }
            final parts = <Map<String, dynamic>>[];
            final nativeParts = _nativeInputPartsFor(
              m,
              NativeInputProtocol.responses,
            );
            if (msgPlan.cleanText.isNotEmpty) {
              parts.add({'type': 'input_text', 'text': msgPlan.cleanText});
            }
            for (final image in msgPlan.images) {
              parts.add({
                'type': 'input_image',
                'image_url':
                    'data:${image.mime};base64,${base64Encode(image.bytes)}',
              });
            }
            for (final url in msgPlan.remoteImageUrls) {
              parts.add({'type': 'input_image', 'image_url': url});
            }
            if (msgPlan.videos.isNotEmpty &&
                responsesSupport != ResponsesMediaSupport.audioAndVideo) {
              // Defense: Responses video only travels via `_native_media`. Never
              // produce a `[video: name]` placeholder pretending the model saw it.
              throw const ResponsesMediaError(
                ResponsesMediaError.unsupportedVideoConnection,
                'This connection does not support video_read. Use GPT-6.3 '
                'Astra with an OpenAI API key.',
              );
            }
            if (nativeParts.isNotEmpty) parts.addAll(nativeParts);
            if (mediaParts.isNotEmpty) parts.addAll(mediaParts);
            input.add({'role': roleRaw, 'content': parts.isEmpty ? '' : parts});
            continue;
          }

          final plannerActive =
              visionPlan != null &&
              visionPlan.normalizeUserImages &&
              m['content'] is String;
          // Prebuilt `input_file` items (multimodal plan B3). Responses has no
          // native audio input, so only PDFs are present here.
          final nativeParts = _nativeInputPartsFor(
            m,
            NativeInputProtocol.responses,
          );
          if (plannerActive) {
            if (nativeParts.isNotEmpty || mediaParts.isNotEmpty) {
              final parts = <Map<String, dynamic>>[];
              if (raw.isNotEmpty) {
                parts.add({
                  'type': isAssistant ? 'output_text' : 'input_text',
                  'text': raw,
                });
              }
              parts.addAll(nativeParts);
              parts.addAll(mediaParts);
              if (isAssistant) {
                input.add({
                  'type': 'message',
                  'role': 'assistant',
                  'status': 'completed',
                  'content': parts,
                });
              } else {
                input.add({'role': roleRaw, 'content': parts});
              }
            } else if (isAssistant) {
              input.add({
                'type': 'message',
                'role': 'assistant',
                'status': 'completed',
                'content': [
                  {'type': 'output_text', 'text': raw},
                ],
              });
            } else {
              input.add({'role': roleRaw, 'content': raw});
            }
            continue;
          }

          // Only parse images if there are images to process
          final hasMarkdownImages = raw.contains('![') && raw.contains('](');
          final hasCustomImages = raw.contains('[image:');
          final hasAttachedImages =
              isLast &&
              (userImagePaths?.isNotEmpty == true) &&
              (m['role'] == 'user');
          // For the last user message, also attach the last assistant image if available
          final shouldAttachAssistantImage =
              isLast && (m['role'] == 'user') && lastAssistantImageUrl != null;

          if (hasMarkdownImages ||
              hasCustomImages ||
              hasAttachedImages ||
              shouldAttachAssistantImage ||
              nativeParts.isNotEmpty ||
              mediaParts.isNotEmpty) {
            final parsed = await _parseTextAndImages(
              raw,
              allowRemoteImages: canImageInput,
              allowLocalImages: true,
              keepRemoteMarkdownText: true,
            );
            final parts = <Map<String, dynamic>>[];
            final seenImageSources = <String>{};
            final seenImageUrls = <String>{};
            String normalizeSrc(String src) {
              if (src.startsWith('http') || src.startsWith('data:')) return src;
              try {
                return SandboxPathResolver.fix(src);
              } catch (_) {
                return src;
              }
            }

            void addImage(String url) {
              if (url.isEmpty) return;
              if (seenImageUrls.add(url)) {
                parts.add({'type': 'input_image', 'image_url': url});
              }
            }

            if (parsed.text.isNotEmpty) {
              // Use output_text for assistant, input_text for user
              parts.add({
                'type': isAssistant ? 'output_text' : 'input_text',
                'text': parsed.text,
              });
            }
            // Images extracted from this message's text
            for (final ref in parsed.images) {
              final normalized = normalizeSrc(ref.src);
              if (!seenImageSources.add(normalized)) continue;
              String url;
              if (ref.kind == 'data') {
                url = ref.src;
              } else if (ref.kind == 'path') {
                url = await _encodeBase64File(ref.src, withPrefix: true);
              } else {
                url = ref.src; // http(s)
              }
              // For assistant messages, collect the last image; for user messages, add directly
              if (isAssistant) {
                lastAssistantImageUrl = url;
              } else {
                addImage(url);
              }
            }
            // Additional images explicitly attached to the last user message
            if (hasAttachedImages) {
              for (final p in userImagePaths!) {
                final normalized = normalizeSrc(p);
                if (!seenImageSources.add(normalized)) continue;
                final dataUrl = (p.startsWith('http') || p.startsWith('data:'))
                    ? p
                    : await _encodeBase64File(p, withPrefix: true);
                addImage(dataUrl);
              }
            }
            // Attach last assistant image to the last user message
            if (shouldAttachAssistantImage && lastAssistantImageUrl != null) {
              addImage(lastAssistantImageUrl);
            }
            if (nativeParts.isNotEmpty) parts.addAll(nativeParts);
            if (mediaParts.isNotEmpty) parts.addAll(mediaParts);
            // Use proper message object format for assistant messages
            if (isAssistant) {
              input.add({
                'type': 'message',
                'role': 'assistant',
                'status': 'completed',
                'content': parts,
              });
            } else {
              input.add({'role': roleRaw, 'content': parts});
            }
          } else {
            // No images
            if (isAssistant) {
              // Use proper message object format for assistant messages
              input.add({
                'type': 'message',
                'role': 'assistant',
                'status': 'completed',
                'content': [
                  {'type': 'output_text', 'text': raw},
                ],
              });
            } else if (mediaParts.isNotEmpty) {
              final parts = <Map<String, dynamic>>[];
              if (raw.isNotEmpty) {
                parts.add({'type': 'input_text', 'text': raw});
              }
              parts.addAll(mediaParts);
              input.add({'role': roleRaw, 'content': parts});
            } else {
              input.add({'role': roleRaw, 'content': raw});
            }
          }
        }
        if (media.hasVideo) {
          addResponsesBuiltInTool(
            Map<String, dynamic>.from(responsesVideoTool),
          );
        }
        body = {
          'model': upstreamModelId,
          'input': input,
          'stream': stream,
          if (instructions.isNotEmpty) 'instructions': instructions,
          if (temperature != null) 'temperature': temperature,
          if (topP != null) 'top_p': topP,
          if (maxTokens != null) 'max_output_tokens': maxTokens,
          if (toolList.isNotEmpty) 'tools': _toResponsesToolsFormat(toolList),
          if (toolList.isNotEmpty) 'tool_choice': 'auto',
          if (isReasoning && effort != 'off')
            'reasoning': {
              'summary': 'auto',
              if (effort != 'auto') 'effort': effort,
            },
        };
        applyResponsesReasoningWire(
          body as Map<String, dynamic>,
          wire: reasoningWire,
          isReasoning: isReasoning,
          thinkingBudget: thinkingBudget,
          caps: reasoningCaps,
          effort: effort,
        );
        _applyGpt55SamplingParams(
          body as Map<String, dynamic>,
          upstreamModelId: upstreamModelId,
          isReasoning: isReasoning,
          thinkingBudget: thinkingBudget,
          config: config,
        );
        // Append include parameter if we opted into sources via overrides
        try {
          final ov = config.modelOverrides[modelId];
          final ws = (ov is Map ? ov['webSearch'] : null);
          if (ws is Map && ws['include_sources'] == true) {
            (body as Map<String, dynamic>)['include'] = [
              'web_search_call.action.sources',
            ];
          }
        } catch (_) {}
      } else {
        final mm = <Map<String, dynamic>>[];
        for (int i = 0; i < messages.length; i++) {
          final m = messages[i];
          final isLast = i == messages.length - 1;
          // Chat-completions wire-shape guard: List content on a non-tool
          // message is a *request-side* block list, not a wire shape —
          // stringify it here so the else-branch always sees a String and no
          // role:'tool' / assistant message can ever reach the wire with a
          // non-string `content` (DeepSeek HTTP 400 messages.N.content).
          final raw = (m['content'] is List)
              ? flattenContentBlocksToText(m['content'])
              : (m['content'] ?? '').toString();
          final role = (m['role'] ?? 'user').toString();

          // System 消息保持为纯文本，不解析为图片
          if (role == 'system') {
            mm.add({'role': role, 'content': raw});
            continue;
          }

          // Preserve replayed tool result messages and assistant tool_calls as-is.
          if (role == 'tool' ||
              (role == 'assistant' &&
                  m['tool_calls'] is List &&
                  (m['tool_calls'] as List).isNotEmpty)) {
            final copy = Map<String, dynamic>.from(m);
            // Internal Stage 2 metadata is for the send-time planner only.
            copy.remove('_tool_image_allowed_paths');
            copy.remove('_tool_image_sha256');
            copy.remove('_tool_images');
            if (role == 'assistant') {
              if (needsReasoningEcho) {
                // P1-3 fix: echo-capable models (DeepSeek / Zhipu /
                // Kimi-thinking / Mimo) must always receive a `reasoning_content`
                // key on the assistant tool_calls message — the multi-round
                // follow-up path relies on this exact contract. DeepSeek v4
                // treats an EMPTY string as missing (wire-capture 2026-09-12:
                // reasoning_content:"" on every message still 400s), so the
                // value is normalized to a non-empty sentinel when absent.
                copy['reasoning_content'] = _reasoningEchoValue(
                  copy['reasoning_content'],
                );
              } else {
                // Non-echo models must not see the vendor-specific fields.
                copy.remove('reasoning_content');
                copy.remove('reasoning_details');
              }
            }
            mm.add(copy);
            continue;
          }

          // Unified planner path. Assistant turns stay plain strings (never base64
          // in assistant text); user turns carry normalized images / videos.
          final msgPlan = visionPlan?.byMessageIndex[i];
          if (msgPlan != null) {
            if (role == 'assistant') {
              mm.add({
                'role': 'assistant',
                'content': msgPlan.cleanText,
                if (needsReasoningEcho)
                  'reasoning_content': _reasoningEchoValue(
                    m['reasoning_content'],
                  ),
              });
              continue;
            }
            final nativeParts = _nativeInputPartsFor(
              m,
              NativeInputProtocol.openAiChat,
            );
            // Strict text-only OpenAI-compatible endpoints reject array content.
            // Markup that produced no media (missing local image, literal
            // placeholder, SVG data URI) must stay a plain string.
            if (msgPlan.images.isEmpty &&
                msgPlan.remoteImageUrls.isEmpty &&
                msgPlan.videos.isEmpty &&
                nativeParts.isEmpty) {
              mm.add({'role': role, 'content': msgPlan.cleanText});
              continue;
            }
            final parts = <Map<String, dynamic>>[];
            if (msgPlan.cleanText.isNotEmpty) {
              parts.add({'type': 'text', 'text': msgPlan.cleanText});
            }
            for (final image in msgPlan.images) {
              parts.add({
                'type': 'image_url',
                'image_url': {
                  'url':
                      'data:${image.mime};base64,${base64Encode(image.bytes)}',
                },
              });
            }
            for (final url in msgPlan.remoteImageUrls) {
              parts.add({
                'type': 'image_url',
                'image_url': {'url': url},
              });
            }
            for (final video in msgPlan.videos) {
              final bool isInlineUrl =
                  video.startsWith('http://') ||
                  video.startsWith('https://') ||
                  video.startsWith('data:');
              final String dataUrl = isInlineUrl
                  ? video
                  : await _encodeBase64File(video, withPrefix: true);
              parts.add({
                'type': 'video_url',
                'video_url': {'url': dataUrl},
              });
            }
            if (nativeParts.isNotEmpty) parts.addAll(nativeParts);
            // DeepSeek v4.1 Flash rejects an array with no text block.
            if (msgPlan.cleanText.isEmpty && parts.isNotEmpty) {
              parts.insert(0, {'type': 'text', 'text': ''});
            }
            mm.add({'role': role, 'content': parts});
            continue;
          }

          final plannerActive =
              visionPlan != null &&
              visionPlan.normalizeUserImages &&
              m['content'] is String;
          // Native audio/PDF parts were serialized at assembly time. Appending
          // the ready-made blocks here keeps the base64 work (and its budget
          // guard) out of every retry/follow-up round.
          final nativeParts = _nativeInputPartsFor(
            m,
            NativeInputProtocol.openAiChat,
          );
          if (plannerActive) {
            if (nativeParts.isNotEmpty) {
              // Always include a text block (even when empty) so strict
              // OpenAI-compatible validators (e.g. DeepSeek) accept the array.
              final parts = <Map<String, dynamic>>[
                {'type': 'text', 'text': raw},
                ...nativeParts,
              ];
              mm.add({
                'role': role,
                'content': parts,
                if (needsReasoningEcho && role == 'assistant')
                  'reasoning_content': _reasoningEchoValue(
                    m['reasoning_content'],
                  ),
              });
            } else {
              mm.add({
                'role': role,
                'content': raw,
                if (needsReasoningEcho && role == 'assistant')
                  'reasoning_content': _reasoningEchoValue(
                    m['reasoning_content'],
                  ),
              });
            }
            continue;
          }

          // Only parse images if there are images to process. Assistant
          // messages carrying tool_calls and role:'tool' messages are preserved
          // verbatim above and must never enter this branch. A plain assistant
          // message (no tool_calls) may enter it — safe only because the entry
          // guard flattens every assistant array back to a plain string before
          // encode (DeepSeek HTTP 400 messages.N.content), so any image parts
          // it produces degrade to Markdown on the wire.
          final hasMultimodalEligibleRole =
              role == 'user' ||
              (role == 'assistant' && m['tool_calls'] == null);
          final hasMarkdownImages =
              hasMultimodalEligibleRole &&
              raw.contains('![') &&
              raw.contains('](');
          final hasCustomImages =
              hasMultimodalEligibleRole && raw.contains('[image:');
          final hasAttachedImages =
              isLast &&
              (userImagePaths?.isNotEmpty == true) &&
              (role == 'user');

          if (hasMarkdownImages ||
              hasCustomImages ||
              hasAttachedImages ||
              nativeParts.isNotEmpty) {
            final parsed = await _parseTextAndImages(
              raw,
              allowRemoteImages: canImageInput,
              allowLocalImages: true,
              keepRemoteMarkdownText: true,
            );
            final parts = <Map<String, dynamic>>[];
            final seenSources = <String>{};
            final seenImageUrls = <String>{};
            final seenVideoUrls = <String>{};
            String normalizeSrc(String src) {
              if (src.startsWith('http') || src.startsWith('data:')) return src;
              try {
                return SandboxPathResolver.fix(src);
              } catch (_) {
                return src;
              }
            }

            void addImageUrl(String url) {
              if (url.isEmpty) return;
              if (seenImageUrls.add(url)) {
                parts.add({
                  'type': 'image_url',
                  'image_url': {'url': url},
                });
              }
            }

            void addVideoUrl(String url) {
              if (url.isEmpty) return;
              if (seenVideoUrls.add(url)) {
                parts.add({
                  'type': 'video_url',
                  'video_url': {'url': url},
                });
              }
            }

            if (parsed.text.isNotEmpty) {
              parts.add({'type': 'text', 'text': parsed.text});
            }
            for (final ref in parsed.images) {
              final normalized = normalizeSrc(ref.src);
              if (!seenSources.add(normalized)) continue;
              String url;
              if (ref.kind == 'data') {
                url = ref.src;
              } else if (ref.kind == 'path') {
                url = await _encodeBase64File(ref.src, withPrefix: true);
              } else {
                url = ref.src;
              }
              addImageUrl(url);
            }
            if (nativeParts.isNotEmpty) parts.addAll(nativeParts);
            // DeepSeek v4.1 Flash (wire-capture 2026-09-12, Android) rejects a
            // `content` array that contains NO text block with HTTP 400
            // `param: messages.N.content` — OpenAI tolerates image-only arrays,
            // strict validators do not. Attach an empty text part whenever this
            // message has non-text parts but no text part.
            if (parsed.text.isEmpty && parts.isNotEmpty) {
              parts.insert(0, {'type': 'text', 'text': ''});
            }
            if (hasAttachedImages) {
              for (final p in userImagePaths!) {
                final normalized = normalizeSrc(p);
                if (!seenSources.add(normalized)) continue;
                final bool isInlineUrl =
                    p.startsWith('http') || p.startsWith('data:');
                final String mime = isInlineUrl
                    ? _mimeFromDataUrl(p)
                    : _mimeFromPath(p);
                final bool isVideo = mime.toLowerCase().startsWith('video/');
                final String dataUrl = isInlineUrl
                    ? p
                    : await _encodeBase64File(p, withPrefix: true);
                if (isVideo) {
                  addVideoUrl(dataUrl);
                } else {
                  addImageUrl(dataUrl);
                }
              }
            }
            mm.add({
              'role': role,
              'content': parts,
              if (needsReasoningEcho && role == 'assistant')
                'reasoning_content': _reasoningEchoValue(
                  m['reasoning_content'],
                ),
            });
          } else {
            // No images, use simple string content. Echo-capable reasoning
            // models must receive `reasoning_content` on EVERY assistant
            // message — a trailing text-only assistant message without the
            // key triggers DeepSeek HTTP 400 "must be passed back"
            // (wire-capture confirmed 2026-09-12).
            mm.add({
              'role': role,
              'content': raw,
              if (needsReasoningEcho && role == 'assistant')
                'reasoning_content': _reasoningEchoValue(
                  m['reasoning_content'],
                ),
            });
          }
        }
        // Chat Completions has no native image-in-tool-result shape. Attach the
        // final tool group's images as one synthetic user message instead; the
        // tool-role messages above stay protocol-correct text. Send-time only:
        // this message is never persisted and is rebuilt on every round.
        final tailToolImages =
            imagePlan?.tailUserImages ?? const <ToolImagePayload>[];
        if (tailToolImages.isNotEmpty && canImageInput) {
          mm.add({
            'role': 'user',
            'content': <Map<String, dynamic>>[
              {
                'type': 'text',
                'text': 'Tool output images (auto-attached for inspection; continue the task):',
              },
              for (final image in tailToolImages)
                {
                  'type': 'image_url',
                  'image_url': {
                    'url':
                        'data:${image.mime};base64,${base64Encode(image.bytes)}',
                  },
                },
            ],
          });
        }
        body = {
          'model': upstreamModelId,
          'messages': mm,
          'stream': stream,
          if (temperature != null) 'temperature': temperature,
          if (topP != null) 'top_p': topP,
          if (isReasoning && effort != 'off' && effort != 'auto')
            'reasoning_effort': effort,
          if (tools != null && tools.isNotEmpty)
            'tools': _cleanToolsForCompatibility(tools),
          if (tools != null && tools.isNotEmpty) 'tool_choice': 'auto',
        };
        _setMaxTokens(body);
        _removeKimiK3SamplingParams(body, upstreamModelId);
        _applyGpt55SamplingParams(
          body,
          upstreamModelId: upstreamModelId,
          isReasoning: isReasoning,
          thinkingBudget: thinkingBudget,
          config: config,
        );
        _applyOpenRouterClaudePromptCaching(
          body,
          config: config,
          upstreamModelId: upstreamModelId,
        );
        _normalizeMoonshotKimiChatBody(
          body,
          upstreamModelId: upstreamModelId,
          isReasoning: isReasoning,
          thinkingBudget: thinkingBudget,
          wire: reasoningWire,
        );
      }

      // Vendor-specific reasoning knobs for chat-completions compatible hosts
      if (config.useResponseApi != true) {
        applyChatReasoningWire(
          body,
          wire: reasoningWire,
          host: host,
          upstreamModelId: upstreamModelId,
          isReasoning: isReasoning,
          thinkingBudget: thinkingBudget,
          caps: reasoningCaps,
          isZhipu: isZhipu,
          isMimo: isMimo,
          effort: effort,
        );
      }

      final headers = <String, String>{
        // Pin the API key once per attempt so multi-key rotation cannot make
        // the Files API upload and the chat request use different keys.
        'Authorization': 'Bearer $pinnedApiKey',
        'Content-Type': 'application/json',
        'Accept': stream ? 'text/event-stream' : 'application/json',
      };
      // Merge custom headers (override takes precedence)
      headers.addAll(_customHeaders(config, modelId));
      if (extraHeaders != null && extraHeaders.isNotEmpty) {
        headers.addAll(extraHeaders);
      }
      // Ask for usage in streaming for chat-completions compatible hosts (when supported)
      if (stream && config.useResponseApi != true) {
        final h = Uri.tryParse(config.baseUrl)?.host.toLowerCase() ?? '';
        if (!h.contains('mistral.ai') && !h.contains('openrouter')) {
          (body as Map<String, dynamic>)['stream_options'] = {
            'include_usage': true,
          };
        }
      }
      // Inject Grok built-in search if configured
      if (upstreamModelId.toLowerCase().contains('grok')) {
        final builtIns = _builtInTools(config, modelId);
        if (builtIns.contains(BuiltInToolNames.search)) {
          (body as Map<String, dynamic>)['search_parameters'] = {
            'mode': 'auto',
            'return_citations': true,
          };
        }
      }

      // Inject OpenRouter built-in search (chat-completions path only) as a
      // `plugins: [{'id': 'web'}]` body key, merged with any existing plugins.
      if (BuiltInToolsHelper.isOpenRouterProvider(config) &&
          config.useResponseApi != true &&
          _builtInTools(config, modelId).contains(BuiltInToolNames.search)) {
        final plugins = <Map<String, dynamic>>[];
        final existingPlugins = body['plugins'];
        if (existingPlugins is List) {
          for (final plugin in existingPlugins) {
            if (plugin is Map) {
              plugins.add(plugin.cast<String, dynamic>());
            }
          }
        }
        final hasWebPlugin = plugins.any(
          (plugin) => (plugin['id'] ?? '').toString() == 'web',
        );
        if (!hasWebPlugin) {
          plugins.add({'id': 'web'});
        }
        body['plugins'] = plugins;
      }

      // Merge custom body keys (override takes precedence). Responses pre-merges
      // the same map into `responsesOverrides` for media preflight checks.
      if (responsesOverrides.isNotEmpty) {
        (body as Map<String, dynamic>).addAll(responsesOverrides);
      }
      if (activeMedia != null && activeMedia.hasMedia) {
        // Custom `input` / different `model` override conflicts with media even
        // if build-time validation did not run on the latest turn.
        final customInput = activeMedia.overrides.containsKey('input');
        final customModel =
            activeMedia.overrides.containsKey('model') &&
            (activeMedia.overrides['model']?.toString().trim() ?? '') !=
                upstreamModelId;
        if (customInput || customModel) {
          throw const ResponsesMediaError(
            ResponsesMediaError.customOverrideConflict,
            'Remove the custom input or model override before sending audio or '
            'video.',
          );
        }
        activeMedia.restoreVideoTool(body as Map<String, dynamic>);
      }
      // Image-output models on the chat-completions path ("Use Images API" toggle
      // off) still emit images via responseModalities; apply the selected ratio
      // as `size`/`aspect_ratio` there too (custom body keys still win).
      if (wantsImageOutput &&
          config.useResponseApi != true &&
          imageAspectRatio != null &&
          imageAspectRatio.isNotEmpty) {
        _applyOpenAIImagesSize(body, config, modelId, imageAspectRatio);
      }
      // Final wire-shape guard: every other body mutation above (vendor knobs,
      // extraBody overrides, prompt caching) is now settled, so this is the
      // single point where the request can be proven DeepSeek-shaped before it
      // leaves the app (HTTP 400 messages.N.content regression, 2026-09-12).
      if (config.useResponseApi != true) {
        body['messages'] = _normalizeOpenAiCompatMessageContent(
          (body['messages'] as List)
              .map((e) => (e as Map).cast<String, dynamic>())
              .toList(),
        );
      }
      _normalizeReasoningEchoBody(
        body,
        preserveDetails: preserveReasoningDetails,
        needsText: needsReasoningEcho,
      );
      // Prompt-cache affinity for official OpenAI / Azure OpenAI. Inject after
      // custom body and extraBody so a user override still wins; unknown
      // gateways are skipped because strict validators reject unknown keys.
      final cacheKey = (sessionId ?? '').trim();
      if (cacheKey.isNotEmpty &&
          shouldInjectOpenAiPromptCacheKey(config, url)) {
        body.putIfAbsent('prompt_cache_key', () => cacheKey);
      }
      // Single-pass JSON→UTF-8 (plan §B): no intermediate UTF-16 JSON string
      // and no `request.body` getter read (which would re-decode all bytes).
      // ChatGPT OAuth with inline audio defers encoding to CodexMediaRequest so
      // the OAuth interceptor shapes the payload map directly (no decode/re-encode).
      final bool useCodexMediaRequest =
          config.useResponseApi == true &&
          config.oauthProvider == OAuthProvider.chatgpt &&
          (activeMedia?.hasInlineMedia ?? false);
      if (useCodexMediaRequest) {
        request = CodexMediaRequest(
          'POST',
          url,
          payload: Map<String, dynamic>.from(body),
        )..headers.addAll(headers);
        encodedBodyBytes = null;
      } else {
        final req = http.Request('POST', url)..headers.addAll(headers);
        final bytes = ApiRequestEncoding.encodeJsonBody(body);
        req.bodyBytes = bytes;
        request = req;
        encodedBodyBytes = bytes;
      }

      response = await client.send(request);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final errorBody = await response.stream.bytesToString();
        // 400/404 for an expired / missing cached Files API id: discard the
        // cached id and rebuild media + body once (does not consume L1 retries).
        if (isResponses &&
            responsesFiles != null &&
            responsesFiles.used &&
            mediaAttempt == 0 &&
            (response.statusCode == 400 || response.statusCode == 404) &&
            !(cancelToken?.isCancelled ?? false) &&
            responsesFiles.isRejectionError(errorBody)) {
          responsesFiles.discardRejected(errorBody);
          continue;
        }
        final loggedBytes = encodedBodyBytes?.length ?? 0;
        _logFailedRequestSummary(
          debugRequestId: debugRequestId,
          // Responses-dialect bodies share this send site; label the actual
          // wire shape so the summary matches what the provider rejected.
          label: config.useResponseApi == true
              ? 'openai responses/stream main request'
              : 'openai chat-completions/stream main request',
          statusCode: response.statusCode,
          bodyBytes: loggedBytes,
          target: visionTarget,
          profile: visionImageProfile,
          visionPlan: visionPlan,
          imagePlan: imagePlan,
        );
        throw ApiHttpException(
          response.statusCode,
          errorBody,
          headers: response.headers,
        );
      }
      break;
    }

    // Non-streaming path: parse one-shot JSON and optionally follow tool calls.
    if (!stream) {
      final txt = await response.stream.bytesToString();
      // A non-streaming response is by definition a complete turn —
      // sync the L1 retry loop's silent-interruption detector.
      if (flags != null) {
        flags.finishReason = 'stop';
      }
      try {
        final obj = jsonDecode(txt);
        // Responses API non-stream
        if (config.useResponseApi == true) {
          String outText = '';
          try {
            outText = (obj['output_text'] ?? '').toString();
          } catch (_) {}
          if (outText.isEmpty) {
            try {
              outText = (obj['response']?['output_text'] ?? '').toString();
            } catch (_) {}
          }
          if (outText.isEmpty) {
            try {
              final out = obj['output'] as List?;
              if (out != null) {
                final buf = StringBuffer();
                for (final it in out) {
                  if (it is Map && it['type'] == 'output_text') {
                    final c = (it['content'] ?? '').toString();
                    if (c.isNotEmpty) buf.write(c);
                  } else if (it is Map && it['type'] == 'message') {
                    final content = it['content'] as List?;
                    if (content != null) {
                      for (final part in content) {
                        if (part is Map &&
                            (part['type'] == 'output_text' ||
                                part['type'] == 'text')) {
                          final t = (part['text'] ?? part['content'] ?? '')
                              .toString();
                          if (t.isNotEmpty) buf.write(t);
                        }
                      }
                    }
                  }
                }
                outText = buf.toString();
              }
            } catch (_) {}
          }
          TokenUsage? usage;
          try {
            final u = (obj['usage'] ?? obj['response']?['usage']) as Map?;
            if (u != null) {
              usage = _parseUsage(
                config: config,
                modelId: modelId,
                rawUsage: u,
                wire: UsageWire.openaiResponses,
              );
            }
          } catch (_) {}
          yield ChatStreamChunk(
            content: outText,
            isDone: true,
            totalTokens: usage?.totalTokens ?? 0,
            usage: usage,
            finishReason: flags?.finishReason,
            hasUsage: usage != null,
          );
          return;
        }

        // Chat Completions non-stream: one request, one round. Tool calls
        // are surfaced for the agent-loop kernel, never executed here.
        TokenUsage? aggUsage;
        final Map<String, dynamic> lastObj = (obj is Map)
            ? (obj as Map).cast<String, dynamic>()
            : <String, dynamic>{};
        {
          Map<String, dynamic>? c0;
          try {
            final choices = lastObj['choices'] as List?;
            if (choices != null && choices.isNotEmpty) {
              c0 = (choices.first as Map).cast<String, dynamic>();
            }
          } catch (_) {}
          if (c0 == null) {
            // Non-stream legacy tool loop completion — a full JSON response
            // is by definition a complete turn; sync the L1 silent-
            // interruption detector so the completed loop is never
            // misclassified as a dropped stream and re-requested 4×.
            if (flags != null) {
              flags.finishReason ??= 'stop';
              flags.hasUsage = flags.hasUsage || aggUsage != null;
            }
            final s = (lastObj['output_text'] ?? '').toString();
            yield ChatStreamChunk(
              content: s,
              isDone: true,
              totalTokens: aggUsage?.totalTokens ?? 0,
              usage: aggUsage,
              finishReason: flags?.finishReason,
              hasUsage: aggUsage != null,
            );
            return;
          }
          // usage
          try {
            final u = lastObj['usage'];
            if (u is Map) {
              final round = _parseUsage(
                config: config,
                modelId: modelId,
                rawUsage: u,
                wire: UsageWire.openaiChat,
              );
              if (round != null) {
                aggUsage = (aggUsage ?? const TokenUsage()).accumulate(round);
              }
            }
          } catch (_) {}

          final msg =
              (c0['message'] as Map?)?.cast<String, dynamic>() ??
              const <String, dynamic>{};
          final reasoningForTools =
              (msg['reasoning_content'] ?? msg['reasoning'])?.toString() ?? '';
          final reasoningDetailsForTools = msg['reasoning_details'];
          final tcs = (msg['tool_calls'] as List?) ?? const <dynamic>[];
          if (tcs.isNotEmpty) {
            final callInfos = <ToolCallInfo>[];
            for (int i = 0; i < tcs.length; i++) {
              final t = (tcs[i] as Map).cast<String, dynamic>();
              final id = (t['id'] ?? 'call_$i').toString();
              final f =
                  (t['function'] as Map?)?.cast<String, dynamic>() ??
                  const <String, dynamic>{};
              final name = (f['name'] ?? '').toString();
              final parsed = _decodeToolArguments(f['arguments'], name);
              callInfos.add(
                ToolCallInfo(
                  id: id,
                  name: name,
                  arguments: parsed.arguments,
                  argumentsError: parsed.error,
                ),
              );
            }
            if (callInfos.isNotEmpty) {
              yield ChatStreamChunk(
                content: '',
                isDone: false,
                totalTokens: aggUsage?.totalTokens ?? 0,
                usage: aggUsage,
                toolCalls: callInfos,
                // Transport-owned echo policy: the agent-loop kernel merges
                // these onto the follow-up assistant message (P0-2).
                assistantExtras: <String, dynamic>{
                  if (needsReasoningEcho)
                    'reasoning_content': _reasoningEchoValue(reasoningForTools),
                  if (preserveReasoningDetails &&
                      reasoningDetailsForTools is List &&
                      reasoningDetailsForTools.isNotEmpty)
                    'reasoning_details': mergeReasoningDetails(
                      reasoningDetailsForTools,
                    ),
                },
              );
            }
            // Single round: surface the tool calls and stop; the agent-loop
            // kernel executes them and composes the follow-up. A
            // non-streaming JSON response is by definition a complete turn —
            // sync the L1 silent-interruption detector so the cancelled round
            // is never re-requested.
            if (flags != null) {
              flags.finishReason ??= 'tool_calls';
              flags.hasUsage = flags.hasUsage || aggUsage != null;
            }
            return;
          }

          // No tool calls -> final content
          String content = '';
          final cmsg = (c0['message'] as Map?)?.cast<String, dynamic>();
          if (cmsg != null) {
            final cc = cmsg['content'];
            if (cc is String) {
              content = cc;
            } else if (cc is List) {
              final buf = StringBuffer();
              for (final it in cc) {
                if (it is Map && (it['type'] == 'text')) {
                  final t = (it['text'] ?? '').toString();
                  if (t.isNotEmpty) buf.write(t);
                } else if (it is Map &&
                    (it['type'] == 'image_url' || it['type'] == 'image')) {
                  dynamic iu = it['image_url'];
                  String? url;
                  if (iu is String) {
                    url = iu;
                  } else if (iu is Map) {
                    final u2 = iu['url'];
                    if (u2 is String) url = u2;
                  }
                  if (url != null && url.isNotEmpty) {
                    buf.write(
                      '\n\n${await _chatImageMarkdown(config, modelId, url, cancelToken: downloadCancelToken, cache: chatImageCache)}',
                    );
                  }
                }
              }
              content = buf.toString();
            }
          }
          // Non-stream completion (no tool calls in this round). Same sync as
          // the c0==null branch above: a full JSON response is a definitive
          // turn end for the L1 silent-interrupt detector.
          if (flags != null) {
            flags.finishReason ??= 'stop';
            flags.hasUsage = flags.hasUsage || aggUsage != null;
          }
          yield ChatStreamChunk(
            content: content,
            isDone: true,
            totalTokens: aggUsage?.totalTokens ?? 0,
            usage: aggUsage,
            finishReason: flags?.finishReason,
            hasUsage: aggUsage != null,
          );
          return;
        }
      } catch (e) {
        throw HttpException('Invalid JSON: $e');
      }
    }

    // Streaming path
    final sse = response.stream.transform(utf8.decoder);
    String buffer = '';
    int totalTokens = 0;
    TokenUsage? usage;
    // Fallback approx token calculation when provider doesn't include usage
    int _approxTokensFromChars(int chars) => (chars / 4).round();
    final int approxPromptChars = messages.fold<int>(
      0,
      (acc, m) => acc + ((m['content'] ?? '').toString().length),
    );
    final int approxPromptTokens = _approxTokensFromChars(approxPromptChars);
    int approxCompletionChars = 0;
    String reasoningBuffer = '';
    dynamic reasoningDetailsBuffer;

    // Track potential tool calls (OpenAI Chat Completions)
    final Map<int, Map<String, String>> toolAcc =
        <int, Map<String, String>>{}; // index -> {id,name,args}
    // Track potential tool calls (OpenAI Responses API)
    final Map<String, Map<String, String>> toolAccResp =
        <String, Map<String, String>>{}; // id/name -> {name,args}
    // Responses API: track by output_index to capture call_id reliably
    final Map<int, Map<String, String>> respToolCallsByIndex =
        <int, Map<String, String>>{}; // index -> {call_id,name,args}
    List<Map<String, dynamic>> lastResponseOutputItems =
        const <Map<String, dynamic>>[];
    String? finishReason;

    await for (final chunk in sse) {
      buffer += chunk;
      final lines = buffer.split('\n');
      buffer = lines.last;

      for (int i = 0; i < lines.length - 1; i++) {
        final line = lines[i].trim();
        if (line.isEmpty || !line.startsWith('data:')) continue;

        final data = line.substring(5).trimLeft();
        if (data == '[DONE]') {
          // If the model streamed tool calls, surface them as a single round:
          // the agent-loop kernel executes them and composes the follow-up.
          if (toolAcc.isNotEmpty) {
            final callInfos = <ToolCallInfo>[];
            toolAcc.forEach((idx, m) {
              final id = (m['id'] ?? 'call_$idx');
              final name = (m['name'] ?? '');
              final parsed = _decodeToolArguments(m['args'], name);
              callInfos.add(
                ToolCallInfo(
                  id: id,
                  name: name,
                  arguments: parsed.arguments,
                  argumentsError: parsed.error,
                ),
              );
            });

            if (callInfos.isNotEmpty) {
              final approxTotal =
                  approxPromptTokens +
                  _approxTokensFromChars(approxCompletionChars);
              yield ChatStreamChunk(
                content: '',
                isDone: false,
                totalTokens: usage?.totalTokens ?? approxTotal,
                usage: usage,
                toolCalls: callInfos,
                // Transport-owned echo policy (P0-2): the kernel forwards
                // these onto its follow-up assistant message.
                assistantExtras: <String, dynamic>{
                  if (needsReasoningEcho)
                    'reasoning_content': _reasoningEchoValue(reasoningBuffer),
                  if (preserveReasoningDetails &&
                      reasoningDetailsBuffer is List &&
                      reasoningDetailsBuffer.isNotEmpty)
                    'reasoning_details': mergeReasoningDetails(
                      reasoningDetailsBuffer,
                    ),
                },
              );
            }

            // Single round: surface the tool calls and stop. [DONE] is a
            // complete, unambiguous round end — sync the L1 retry loop's
            // silent-interruption detector so a cancelled round is never
            // misclassified as a dropped stream and re-requested (standard
            // voice mode answered 4× regression, 2026-09-13).
            if (flags != null) {
              flags.finishReason ??= 'tool_calls';
              flags.hasUsage = flags.hasUsage || usage != null;
            }
            return;
          }

          final approxTotal =
              approxPromptTokens +
              _approxTokensFromChars(approxCompletionChars);
          yield ChatStreamChunk(
            content: '',
            isDone: true,
            totalTokens: usage?.totalTokens ?? approxTotal,
            usage: usage,
            finishReason: finishReason,
            hasUsage: usage != null,
          );
          return;
        }

        try {
          final json = jsonDecode(data);
          String content = '';
          String? reasoning;

          if (config.useResponseApi == true) {
            // OpenAI /responses SSE types
            final type = json['type'];
            if (type == 'response.output_text.delta') {
              final delta = json['delta'];
              if (delta is String) {
                content = delta;
                approxCompletionChars += content.length;
              }
            } else if (type == 'response.reasoning_summary_text.delta') {
              final delta = json['delta'];
              if (delta is String) reasoning = delta;
            } else if (type == 'response.output_item.added') {
              try {
                final item = json['item'];
                final idx = (json['output_index'] ?? 0) as int;
                if (item is Map && (item['type'] ?? '') == 'function_call') {
                  final name = (item['name'] ?? '').toString();
                  final callId = (item['call_id'] ?? '').toString();
                  respToolCallsByIndex[idx] = {
                    'call_id': callId,
                    'name': name,
                    'args': '',
                  };
                }
              } catch (_) {}
            } else if (type == 'response.function_call_arguments.delta') {
              try {
                final idx = (json['output_index'] ?? 0) as int;
                final delta = (json['delta'] ?? '').toString();
                final entry = respToolCallsByIndex.putIfAbsent(
                  idx,
                  () => {'call_id': '', 'name': '', 'args': ''},
                );
                if (delta.isNotEmpty) {
                  entry['args'] = (entry['args'] ?? '') + delta;
                }
              } catch (_) {}
            } else if (type == 'response.output_item.done') {
              try {
                final item = json['item'];
                final idx = (json['output_index'] ?? 0) as int;
                if (item is Map && (item['type'] ?? '') == 'function_call') {
                  final args = (item['arguments'] ?? '').toString();
                  final entry = respToolCallsByIndex.putIfAbsent(
                    idx,
                    () => {
                      'call_id': (item['call_id'] ?? '').toString(),
                      'name': (item['name'] ?? '').toString(),
                      'args': '',
                    },
                  );
                  if (args.isNotEmpty) entry['args'] = args;
                }
              } catch (_) {}
            } else if (type is String && type.contains('function_call')) {
              // Accumulate function call args for Responses API
              final id = (json['id'] ?? json['call_id'] ?? '').toString();
              final name = (json['name'] ?? json['function']?['name'] ?? '')
                  .toString();
              final argsDelta =
                  (json['arguments'] ??
                          json['arguments_delta'] ??
                          json['delta'] ??
                          '')
                      .toString();
              if (id.isNotEmpty || name.isNotEmpty) {
                final key = id.isNotEmpty ? id : name;
                final entry = toolAccResp.putIfAbsent(
                  key,
                  () => {'name': name, 'args': ''},
                );
                if (name.isNotEmpty) entry['name'] = name;
                if (argsDelta.isNotEmpty) {
                  entry['args'] = (entry['args'] ?? '') + argsDelta;
                }
              }
            } else if (type == 'response.completed') {
              final u = json['response']?['usage'];
              if (u != null) {
                final parsed = _parseUsage(
                  config: config,
                  modelId: modelId,
                  rawUsage: u,
                  wire: UsageWire.openaiResponses,
                );
                if (parsed != null) {
                  usage = (usage ?? const TokenUsage()).merge(parsed);
                  totalTokens = usage!.totalTokens;
                }
              }
              // Sync the L1 retry loop's silent-interruption detector.
              // `hasUsage` is OR-ed: a later completed chunk without usage
              // must not flip an already-seen usage block back to false
              // (same overwrite class as the chat-completions finish_reason
              // fix above).
              if (flags != null) {
                flags.finishReason = 'completed';
                flags.hasUsage = flags.hasUsage || u != null;
              }
              // Extract web search citations from final output (Responses API)
              try {
                final output = json['response']?['output'];
                final items = <Map<String, dynamic>>[];
                // Save output items for potential follow-up call input
                lastResponseOutputItems = const <Map<String, dynamic>>[];
                if (output is List) {
                  lastResponseOutputItems = _stripResponsesVideoServerItems([
                    for (final it in output)
                      if (it is Map) (it.cast<String, dynamic>()),
                  ]);
                }
                if (output is List) {
                  int idx = 1;
                  final seen = <String>{};
                  for (final it in output) {
                    if (it is! Map) continue;
                    if (it['type'] == 'message') {
                      final content =
                          it['content'] as List? ?? const <dynamic>[];
                      for (final block in content) {
                        if (block is! Map) continue;
                        final anns =
                            block['annotations'] as List? ?? const <dynamic>[];
                        for (final an in anns) {
                          if (an is! Map) continue;
                          if ((an['type'] ?? '') == 'url_citation') {
                            final url = (an['url'] ?? '').toString();
                            if (url.isEmpty || seen.contains(url)) continue;
                            final title = (an['title'] ?? '').toString();
                            items.add({
                              'index': idx,
                              'url': url,
                              if (title.isNotEmpty) 'title': title,
                            });
                            seen.add(url);
                            idx += 1;
                          }
                        }
                      }
                    } else if (it['type'] == 'image_generation_call') {
                      // Handle image generation output from OpenAI Responses API
                      // it['result'] is directly the base64 image data
                      final b64 = (it['result'] ?? '').toString();
                      if (b64.isNotEmpty) {
                        final savedPath = await _saveInlineImageToFile(
                          'image/png',
                          b64,
                        );
                        if (savedPath != null && savedPath.isNotEmpty) {
                          final mdImg = '\n![Generated Image]($savedPath)\n';
                          yield ChatStreamChunk(
                            content: mdImg,
                            isDone: false,
                            totalTokens: totalTokens,
                            usage: usage,
                          );
                        }
                      }
                    }
                  }
                }
                if (items.isNotEmpty) {
                  final payload = jsonEncode({'items': items});
                  yield ChatStreamChunk(
                    content: '',
                    isDone: false,
                    totalTokens: totalTokens,
                    usage: usage,
                    toolResults: [
                      ToolResultInfo(
                        id: 'builtin_search',
                        name: 'search_web',
                        arguments: const <String, dynamic>{},
                        content: payload,
                      ),
                    ],
                  );
                }
              } catch (_) {}
              // Responses tool calling follow-up handling
              final bool hasRespCalls =
                  respToolCallsByIndex.isNotEmpty || toolAccResp.isNotEmpty;
              if (hasRespCalls) {
                // Prefer the indexed calls (with call_id); fallback to toolAccResp
                final callInfos = <ToolCallInfo>[];
                if (respToolCallsByIndex.isNotEmpty) {
                  final sorted = respToolCallsByIndex.keys.toList()..sort();
                  for (final idx in sorted) {
                    final m = respToolCallsByIndex[idx]!;
                    final callId = (m['call_id'] ?? '').toString();
                    final name = (m['name'] ?? '').toString();
                    final parsed = _decodeToolArguments(m['args'], name);
                    callInfos.add(
                      ToolCallInfo(
                        id: callId.isNotEmpty ? callId : 'call_$idx',
                        name: name,
                        arguments: parsed.arguments,
                        argumentsError: parsed.error,
                      ),
                    );
                  }
                } else {
                  int idx = 0;
                  toolAccResp.forEach((key, m) {
                    final parsed = _decodeToolArguments(
                      m['args'],
                      (m['name'] ?? ''),
                    );
                    final id2 = key.isNotEmpty ? key : 'call_$idx';
                    callInfos.add(
                      ToolCallInfo(
                        id: id2,
                        name: (m['name'] ?? ''),
                        arguments: parsed.arguments,
                        argumentsError: parsed.error,
                      ),
                    );
                    idx += 1;
                  });
                }
                if (callInfos.isNotEmpty) {
                  final approxTotal =
                      approxPromptTokens +
                      _approxTokensFromChars(approxCompletionChars);
                  yield ChatStreamChunk(
                    content: '',
                    isDone: false,
                    totalTokens: usage?.totalTokens ?? approxTotal,
                    usage: usage,
                    toolCalls: callInfos,
                    // Carry the round's raw output items (assistant `message`
                    // item included) so the kernel's follow-up can replay them
                    // verbatim and append any missing function_call items.
                    assistantExtras: lastResponseOutputItems.isEmpty
                        ? null
                        : <String, dynamic>{
                            'responses_output_items': lastResponseOutputItems,
                          },
                  );
                }
                // Single-round mode: surface the tool calls and stop. The
                // agent-loop kernel executes them and composes the follow-up.
                // `response.completed` already synced flags above; keep the
                // fallback in case a vendor omits it.
                if (flags != null) {
                  flags.finishReason ??= 'tool_calls';
                  flags.hasUsage = flags.hasUsage || usage != null;
                }
                return;
              }

              final approxTotal =
                  approxPromptTokens +
                  _approxTokensFromChars(approxCompletionChars);
              yield ChatStreamChunk(
                content: '',
                reasoning: null,
                isDone: true,
                totalTokens: usage?.totalTokens ?? approxTotal,
                usage: usage,
                finishReason: flags?.finishReason,
                hasUsage: usage != null,
              );
              return;
            } else {
              // Fallback for providers that inline output
              final output = json['output'];
              if (output != null) {
                content = (output['content'] ?? '').toString();
                approxCompletionChars += content.length;
                final u = json['usage'];
                if (u != null) {
                  final parsed = _parseUsage(
                    config: config,
                    modelId: modelId,
                    rawUsage: u,
                    wire: UsageWire.openaiResponses,
                  );
                  if (parsed != null) {
                    usage = (usage ?? const TokenUsage()).merge(parsed);
                    totalTokens = usage!.totalTokens;
                  }
                }
              }
            }
          } else {
            // Handle standard OpenAI Chat Completions format
            final choices = json['choices'];
            if (choices != null && choices.isNotEmpty) {
              final c0 = choices[0];
              // Keep the last NON-NULL finish_reason. Some gateways (e.g.
              // Agnes apihub) append a trailing usage chunk that still has a
              // non-empty `choices` array whose `finish_reason` is null.
              // Overwriting the captured 'stop' with that null made the L1
              // retry loop treat a completed stream as a silent interruption
              // (answer re-streamed 4× then "connection interrupted",
              // 2026-11-09).
              final chunkFinishReason = c0['finish_reason'] as String?;
              if (chunkFinishReason != null) {
                finishReason = chunkFinishReason;
                flags?.finishReason = chunkFinishReason;
              }
              // if (finishReason != null) {
              //   print('[ChatApi] Received finishReason from choices: $finishReason');
              // }

              // Some providers may include both delta and message.content in SSE chunks.
              // Prioritize delta, then fallback to message.content; merge if both present.
              final message = c0['message'];
              final delta = c0['delta'];

              // 1) Parse delta first
              if (delta != null) {
                // Streaming format: choices[0].delta.content
                final dc = delta['content'];
                String deltaContent = '';
                if (dc is String) {
                  deltaContent = dc;
                } else if (dc is List) {
                  final sb = StringBuffer();
                  for (final it in dc) {
                    if (it is Map) {
                      final t =
                          (it['text'] ?? it['delta'] ?? '') as String? ?? '';
                      if (t.isNotEmpty &&
                          (it['type'] == null || it['type'] == 'text')) {
                        sb.write(t);
                      }
                    }
                  }
                  deltaContent = sb.toString();
                } else {
                  deltaContent = (dc ?? '') as String;
                }
                if (deltaContent.isNotEmpty) {
                  content += deltaContent;
                  approxCompletionChars += deltaContent.length;
                }

                // reasoning_content handling (unchanged)
                final rc =
                    (delta['reasoning_content'] ?? delta['reasoning'])
                        as String?;
                if (rc != null && rc.isNotEmpty) {
                  reasoning = rc;
                  if (needsReasoningEcho) reasoningBuffer += rc;
                }
                if (preserveReasoningDetails) {
                  reasoningDetailsBuffer = appendReasoningDetails(
                    reasoningDetailsBuffer,
                    delta['reasoning_details'],
                    allowSnapshots: !host.contains('openrouter.ai'),
                  );
                }

                // images handling from delta (unchanged)
                if (wantsImageOutput) {
                  final List<dynamic> imageItems = <dynamic>[];
                  final imgs = delta['images'];
                  if (imgs is List) imageItems.addAll(imgs);
                  if (dc is List) {
                    for (final it in dc) {
                      if (it is Map &&
                          (it['type'] == 'image_url' ||
                              it['type'] == 'image')) {
                        imageItems.add(it);
                      }
                    }
                  }
                  final singleImage = delta['image_url'];
                  if (singleImage is Map || singleImage is String) {
                    imageItems.add({
                      'type': 'image_url',
                      'image_url': singleImage,
                    });
                  }
                  if (imageItems.isNotEmpty) {
                    final buf = StringBuffer();
                    for (final it in imageItems) {
                      if (it is! Map) continue;
                      dynamic iu = it['image_url'];
                      String? url;
                      if (iu is String) {
                        url = iu;
                      } else if (iu is Map) {
                        final u2 = iu['url'];
                        if (u2 is String) url = u2;
                      }
                      if (url != null && url.isNotEmpty) {
                        buf.write(
                          '\n\n'
                          '${await _chatImageMarkdown(config, modelId, url, cancelToken: downloadCancelToken, cache: chatImageCache)}',
                        );
                      }
                    }
                    if (buf.isNotEmpty) content = content + buf.toString();
                  }
                }

                // tool_calls handling from delta (unchanged)
                final tcs = delta['tool_calls'] as List?;
                if (tcs != null) {
                  for (final t in tcs) {
                    final idx = (t['index'] as int?) ?? 0;
                    final id = t['id'] as String?;
                    final func = t['function'] as Map<String, dynamic>?;
                    final name = func?['name'] as String?;
                    final argsDelta = func?['arguments'] as String?;
                    final entry = toolAcc.putIfAbsent(
                      idx,
                      () => {'id': '', 'name': '', 'args': ''},
                    );
                    if (id != null) entry['id'] = id;
                    if (name != null && name.isNotEmpty) entry['name'] = name;
                    if (argsDelta != null && argsDelta.isNotEmpty) {
                      entry['args'] = (entry['args'] ?? '') + argsDelta;
                    }
                  }
                }
              }

              if (preserveReasoningDetails && message != null) {
                reasoningDetailsBuffer = appendReasoningDetails(
                  reasoningDetailsBuffer,
                  message['reasoning_details'],
                  allowSnapshots: !host.contains('openrouter.ai'),
                );
              }

              // 2) Fallback and merge: parse choices[0].message.content
              if (message != null && message['content'] != null) {
                final mc = message['content'];
                String messageContent = '';
                if (mc is String) {
                  messageContent = mc;
                } else if (mc is List) {
                  final sb = StringBuffer();
                  for (final it in mc) {
                    if (it is Map) {
                      final t = (it['text'] ?? '') as String? ?? '';
                      if (t.isNotEmpty &&
                          (it['type'] == null || it['type'] == 'text')) {
                        sb.write(t);
                      }
                    }
                  }
                  messageContent = sb.toString();
                } else {
                  messageContent = (mc ?? '').toString();
                }
                if (messageContent.isNotEmpty) {
                  content += messageContent;
                  approxCompletionChars += messageContent.length;
                }

                // Capture reasoning_content if only present on the message object
                if (message != null) {
                  final rcMsg =
                      message['reasoning_content'] ?? message['reasoning'];
                  if (rcMsg is String && rcMsg.isNotEmpty) {
                    if (needsReasoningEcho) reasoningBuffer += rcMsg;
                    reasoning ??= rcMsg;
                  }
                }

                // images handling from message content (unchanged)
                if (wantsImageOutput && mc is List) {
                  final List<dynamic> imageItems = <dynamic>[];
                  for (final it in mc) {
                    if (it is Map &&
                        (it['type'] == 'image_url' || it['type'] == 'image')) {
                      imageItems.add(it);
                    }
                  }
                  if (imageItems.isNotEmpty) {
                    final buf = StringBuffer();
                    for (final it in imageItems) {
                      if (it is! Map) continue;
                      dynamic iu = it['image_url'];
                      String? url;
                      if (iu is String) {
                        url = iu;
                      } else if (iu is Map) {
                        final u2 = iu['url'];
                        if (u2 is String) url = u2;
                      }
                      if (url != null && url.isNotEmpty) {
                        buf.write(
                          '\n\n'
                          '${await _chatImageMarkdown(config, modelId, url, cancelToken: downloadCancelToken, cache: chatImageCache)}',
                        );
                      }
                    }
                    if (buf.isNotEmpty) content = content + buf.toString();
                  }
                }
              }
            }
            // XinLiu (iflow.cn) compatibility: tool_calls at root level instead of delta
            final rootToolCalls = json['tool_calls'] as List?;
            if (rootToolCalls != null) {
              // print('[ChatApi/XinLiu] Detected root-level tool_calls, count: ${rootToolCalls.length}, original finishReason: $finishReason');
              // print('[ChatApi/XinLiu] Full JSON keys: ${json.keys.toList()}');
              // print('[ChatApi/XinLiu] Full JSON: ${jsonEncode(json)}');
              for (final t in rootToolCalls) {
                if (t is! Map) continue;
                final id = (t['id'] ?? '').toString();
                final type = (t['type'] ?? 'function').toString();
                if (type != 'function') continue;
                final func = t['function'] as Map<String, dynamic>?;
                if (func == null) continue;
                final name = (func['name'] ?? '').toString();
                final argsStr = (func['arguments'] ?? '').toString();
                if (name.isEmpty) continue;
                // print('[ChatApi/XinLiu] Tool call: id=$id, name=$name, args=${argsStr.length} chars');
                final idx = toolAcc.length;
                final entry = toolAcc.putIfAbsent(
                  idx,
                  () => {
                    'id': id.isEmpty ? 'call_$idx' : id,
                    'name': name,
                    'args': argsStr,
                  },
                );
                if (id.isNotEmpty) entry['id'] = id;
                entry['name'] = name;
                entry['args'] = argsStr;
              }
              // When root-level tool_calls are present, always treat as tool_calls finish reason
              // (override any other finish_reason from provider)
              if (rootToolCalls.isNotEmpty) {
                // print('[ChatApi/XinLiu] Overriding finishReason from "$finishReason" to "tool_calls"');
                finishReason = 'tool_calls';
                flags?.finishReason = finishReason;
              }
            }
            final u = json['usage'];
            if (u != null) {
              final parsed = _parseUsage(
                config: config,
                modelId: modelId,
                rawUsage: u,
                wire: UsageWire.openaiChat,
              );
              if (parsed != null) {
                usage = (usage ?? const TokenUsage()).merge(parsed);
                totalTokens = usage!.totalTokens;
              }
            }
          }

          if (content.isNotEmpty ||
              (reasoning != null && reasoning!.isNotEmpty)) {
            final approxTotal =
                approxPromptTokens +
                _approxTokensFromChars(approxCompletionChars);
            yield ChatStreamChunk(
              content: content,
              reasoning: reasoning,
              isDone: false,
              totalTokens: totalTokens > 0 ? totalTokens : approxTotal,
              usage: usage,
            );
          }

          // Some providers (e.g., OpenRouter) may omit the [DONE] sentinel
          // and only send finish_reason on the last delta. If we see a
          // definitive finish that's not tool_calls, end the stream now so
          // the UI can persist the message.
          // XinLiu compatibility: Execute tools immediately if we have finish_reason='tool_calls' and accumulated calls
          if (config.useResponseApi != true &&
              finishReason == 'tool_calls' &&
              toolAcc.isNotEmpty) {
            // print('[ChatApi/XinLiu] Executing tools immediately (finishReason=tool_calls, toolAcc.size=${toolAcc.length})');
            // Some providers (like XinLiu) return tool_calls with finish_reason='tool_calls' but no [DONE].
            // The round ends here; the kernel executes the tools.
            final callInfos = <ToolCallInfo>[];
            toolAcc.forEach((idx, m) {
              final id = (m['id'] ?? 'call_$idx');
              final name = (m['name'] ?? '');
              final parsed = _decodeToolArguments(m['args'], name);
              callInfos.add(
                ToolCallInfo(
                  id: id,
                  name: name,
                  arguments: parsed.arguments,
                  argumentsError: parsed.error,
                ),
              );
            });
            if (callInfos.isNotEmpty) {
              final approxTotal =
                  approxPromptTokens +
                  _approxTokensFromChars(approxCompletionChars);
              yield ChatStreamChunk(
                content: '',
                isDone: false,
                totalTokens: usage?.totalTokens ?? approxTotal,
                usage: usage,
                toolCalls: callInfos,
                // Transport-owned echo policy (P0-2): the kernel forwards
                // these onto its follow-up assistant message (DeepSeek /
                // Kimi / GLM tool continuations need them).
                assistantExtras: <String, dynamic>{
                  if (needsReasoningEcho)
                    'reasoning_content': _reasoningEchoValue(reasoningBuffer),
                  if (preserveReasoningDetails &&
                      reasoningDetailsBuffer is List &&
                      reasoningDetailsBuffer.isNotEmpty)
                    'reasoning_details': mergeReasoningDetails(
                      reasoningDetailsBuffer,
                    ),
                },
              );
            }
            // Single round: surface the tool calls and stop. Same L1 sync as
            // the [DONE] return above: the vendor no-DONE fallback is a
            // complete round, never a dropped stream. The kernel executes the
            // tools and composes the follow-up.
            if (flags != null) {
              flags.finishReason ??= 'tool_calls';
              flags.hasUsage = flags.hasUsage || usage != null;
            }
            return;
          }
          // XinLiu compatibility: don't end early when tool calls were
          // accumulated. Some providers (XinLiu/iflow.cn) return tool_calls
          // with finish_reason='stop' and may not send a [DONE] marker; the
          // round still ends at the surface.
          if (config.useResponseApi != true &&
              finishReason != null &&
              finishReason != 'tool_calls' &&
              toolAcc.isNotEmpty) {
            final callInfos = <ToolCallInfo>[];
            toolAcc.forEach((idx, m) {
              final id = (m['id'] ?? 'call_$idx');
              final name = (m['name'] ?? '');
              final parsed = _decodeToolArguments(m['args'], name);
              callInfos.add(
                ToolCallInfo(
                  id: id,
                  name: name,
                  arguments: parsed.arguments,
                  argumentsError: parsed.error,
                ),
              );
            });
            if (callInfos.isNotEmpty) {
              final approxTotal =
                  approxPromptTokens +
                  _approxTokensFromChars(approxCompletionChars);
              yield ChatStreamChunk(
                content: '',
                isDone: false,
                totalTokens: usage?.totalTokens ?? approxTotal,
                usage: usage,
                toolCalls: callInfos,
                // Transport-owned echo policy (P0-2): the kernel forwards
                // these onto its follow-up assistant message.
                assistantExtras: <String, dynamic>{
                  if (needsReasoningEcho)
                    'reasoning_content': _reasoningEchoValue(reasoningBuffer),
                  if (preserveReasoningDetails &&
                      reasoningDetailsBuffer is List &&
                      reasoningDetailsBuffer.isNotEmpty)
                    'reasoning_details': mergeReasoningDetails(
                      reasoningDetailsBuffer,
                    ),
                },
              );
            }
            // Single round: surfaced above, stop before execution. No-DONE
            // vendor streams may never set `finishReason` otherwise — a
            // definitive round end, not an interruption.
            if (flags != null) {
              flags.finishReason ??= 'tool_calls';
              flags.hasUsage = flags.hasUsage || usage != null;
            }
            return;
          }
        } catch (e) {
          // Skip malformed JSON
        }
      }
    }

    // Fallback: provider closed SSE without sending [DONE].
    // If [finishReason] is still null at this point, the L1 retry loop
    // will detect a silent interruption and reissue the request.
    if (flags != null) {
      flags.finishReason = finishReason;
      flags.hasUsage = usage != null;
    }
    final approxTotal =
        usage?.totalTokens ??
        (approxPromptTokens + _approxTokensFromChars(approxCompletionChars));
    yield ChatStreamChunk(
      content: '',
      isDone: true,
      totalTokens: approxTotal,
      usage: usage,
      finishReason: finishReason,
      hasUsage: usage != null,
    );
  }

  /// Test-only seam around [_sendClaudeStream]: drives the real Claude
  /// sender (max_tokens negotiation, thinking-budget clamp, window
  /// learning) against an injected [http.Client]. Not for production use.
  @visibleForTesting
  static Stream<ChatStreamChunk> debugSendClaudeStream({
    required http.Client client,
    required ProviderConfig config,
    required String modelId,
    required List<Map<String, dynamic>> messages,
    int? thinkingBudget,
    int? maxTokens,
    bool stream = false,
  }) => _sendClaudeStream(
    client,
    config,
    modelId,
    messages,
    thinkingBudget: thinkingBudget,
    maxTokens: maxTokens,
    stream: stream,
  );

  static Stream<ChatStreamChunk> _sendClaudeStream(
    http.Client client,
    ProviderConfig config,
    String modelId,
    List<Map<String, dynamic>> messages, {
    List<String>? userImagePaths,
    int? thinkingBudget,
    double? temperature,
    double? topP,
    int? maxTokens,
    List<Map<String, dynamic>>? tools,
    Map<String, String>? extraHeaders,
    Map<String, dynamic>? extraBody,
    bool stream = true,
    bool webFetchEnabled = true,
    ToolImagePlan? imagePlan,
    VisionRequestImagePlan? visionPlan,
    // Failure-summary context (plan §A).
    VisionImageTarget? visionTarget,
    VisionImageProfile visionImageProfile = VisionImageProfile.user,
    String? debugRequestId,
    StreamAttemptFlags? flags,
  }) async* {
    final upstreamModelId = _apiModelId(config, modelId);
    // Endpoint and headers (constant across rounds)
    final url = Uri.parse(
      resolveProviderRequestUrl(
        baseUrl: config.baseUrl,
        providerType: 'claude',
        modelId: upstreamModelId,
      ).url,
    );

    final isReasoning = _effectiveModelInfo(
      config,
      modelId,
    ).abilities.contains(ModelAbility.reasoning);

    // Extract system prompt (Anthropic uses top-level `system`)
    String systemPrompt = '';
    final requiresClaudeThinkingSignature = _claudeRequiresThinkingSignature(
      config,
    );
    final nonSystemMessages = <Map<String, dynamic>>[];
    for (int i = 0; i < messages.length; i++) {
      final m = messages[i];
      final role = (m['role'] ?? '').toString();
      if (role == 'system') {
        final s = (m['content'] ?? '').toString();
        if (s.isNotEmpty) {
          systemPrompt = systemPrompt.isEmpty ? s : (systemPrompt + '\n\n' + s);
        }
        continue;
      }
      // Convert replayed OpenAI-format tool messages to Anthropic blocks.
      if (role == 'tool') {
        final id = (m['tool_call_id'] ?? '').toString();
        if (id.isNotEmpty) {
          final resolution = imagePlan?.byMessageIndex[i];
          final attachedImages =
              resolution?.images ?? const <ToolImagePayload>[];
          final hasImages = attachedImages.isNotEmpty;
          final cleanText =
              resolution?.cleanText ?? (m['content'] ?? '').toString();
          nonSystemMessages.add({
            'role': 'user',
            'content': [
              {
                'type': 'tool_result',
                'tool_use_id': id,
                'content': hasImages
                    ? <Map<String, dynamic>>[
                        {
                          'type': 'text',
                          'text': claudeToolResultContent(cleanText),
                        },
                        for (final image in attachedImages)
                          {
                            'type': 'image',
                            'source': {
                              'type': 'base64',
                              'media_type': image.mime,
                              'data': base64Encode(image.bytes),
                            },
                          },
                      ]
                    : claudeToolResultContent(cleanText),
              },
            ],
          });
        }
        continue;
      } // Convert replayed assistant tool_calls to Anthropic tool_use blocks.
      if (role == 'assistant' && m['tool_calls'] is List) {
        final toolCalls = m['tool_calls'] as List;
        final blocks = <Map<String, dynamic>>[];
        final text = (m['content'] ?? '').toString();
        if (text.trim().isNotEmpty && text.trim() != '\n\n') {
          blocks.add({'type': 'text', 'text': text});
        }
        // P0-3: re-attach thinking blocks preserved by the tool-call round
        // (carried on the neutral assistant message via `assistantExtras`).
        // Anthropic requires the thinking block (with its signature) to be
        // echoed when thinking is enabled.
        final thinking = m['claude_thinking_blocks'];
        if (thinking is List) {
          blocks.addAll(
            _filterClaudeThinkingBlocks(
              thinking,
              requiresSignature: requiresClaudeThinkingSignature,
            ),
          );
        }
        for (final tc in toolCalls.whereType<Map>()) {
          final block = _claudeToolUseBlockFromToolCall(tc);
          if (block != null) blocks.add(block);
        }
        if (blocks.isNotEmpty) {
          nonSystemMessages.add({'role': 'assistant', 'content': blocks});
        }
        continue;
      }
      nonSystemMessages.add({
        'role': role.isEmpty ? 'user' : role,
        'content': m['content'] ?? '',
        // Carried so the last-message block builder can append the prebuilt
        // `document` blocks (multimodal plan B3).
        if (m['_native_input'] != null) '_native_input': m['_native_input'],
        // Planner lookup key after system/tool messages are filtered out.
        '_vision_index': i,
      });
    }

    // Build the final Anthropic message list. The unified planner supplies
    // per-message clean text + normalized images; when a message has no plan
    // entry (planner disabled / structured content) the legacy paths below
    // remain available as an emergency fallback.
    final initialMessages = <Map<String, dynamic>>[];
    for (int i = 0; i < nonSystemMessages.length; i++) {
      final m = nonSystemMessages[i];
      final isLast = i == nonSystemMessages.length - 1;
      final sourceIndex = (m['_vision_index'] as int?) ?? -1;
      final msgPlan = sourceIndex >= 0
          ? visionPlan?.byMessageIndex[sourceIndex]
          : null;
      // Replayed tool_result messages carry List content (blocks) — never run
      // them through the image pipeline or their blocks get replaced.
      final nativeBlocks = _nativeInputPartsFor(m, NativeInputProtocol.claude);
      final role = m['role'] ?? 'user';
      final content = m['content'] ?? '';

      if (role == 'user' && content is String) {
        if (msgPlan != null) {
          final parts = <Map<String, dynamic>>[];
          if (msgPlan.cleanText.isNotEmpty) {
            parts.add({'type': 'text', 'text': msgPlan.cleanText});
          }
          if (nativeBlocks.isNotEmpty) parts.addAll(nativeBlocks);
          for (final image in msgPlan.images) {
            parts.add({
              'type': 'image',
              'source': {
                'type': 'base64',
                'media_type': image.mime,
                'data': base64Encode(image.bytes),
              },
            });
          }
          for (final url in msgPlan.remoteImageUrls) {
            parts.add({
              'type': 'image',
              'source': {'type': 'url', 'url': url},
            });
          }
          // Claude has no video input: the planner already dropped video
          // paths (issue `video_unsupported`). Never emit a `[video: name]`
          // placeholder pretending the model saw the clip.
          initialMessages.add({
            'role': 'user',
            'content': parts.isEmpty ? '' : parts,
          });
          continue;
        }

        // Native parts (`_native_input`) are per-message: they must survive
        // every round, not only while the message is last. The kernel's
        // follow-up appends assistant/tool messages after the user turn, so a
        // last-only gate would silently drop documents on round 2 (F3).
        final plannerActive =
            visionPlan != null && visionPlan.normalizeUserImages;
        final wantsImageTransform =
            !plannerActive && isLast && userImagePaths?.isNotEmpty == true;
        if (wantsImageTransform || nativeBlocks.isNotEmpty) {
          final parts = <Map<String, dynamic>>[];
          final text = content;
          if (text.isNotEmpty) parts.add({'type': 'text', 'text': text});
          if (nativeBlocks.isNotEmpty) parts.addAll(nativeBlocks);
          if (wantsImageTransform && userImagePaths != null) {
            for (final p in userImagePaths) {
              if (p.startsWith('http') || p.startsWith('data:')) {
                parts.add({'type': 'text', 'text': p});
              } else {
                final mime = _mimeFromPath(p);
                final b64 = await _encodeBase64File(p, withPrefix: false);
                parts.add({
                  'type': 'image',
                  'source': {'type': 'base64', 'media_type': mime, 'data': b64},
                });
              }
            }
          }
          initialMessages.add({'role': 'user', 'content': parts});
          continue;
        }
      }

      final cleanedContent = (msgPlan != null && content is String)
          ? msgPlan.cleanText
          : content;
      initialMessages.add({'role': role, 'content': cleanedContent});
    }

    // Map OpenAI-style tools to Anthropic custom tools (client tools)
    List<Map<String, dynamic>>? anthropicTools;
    if (tools != null && tools.isNotEmpty) {
      anthropicTools = [];
      for (final t in tools) {
        final fn = (t['function'] as Map<String, dynamic>?);
        if (fn == null) continue;
        final name = (fn['name'] ?? '').toString();
        if (name.isEmpty) continue;
        final desc = (fn['description'] ?? '').toString();
        final params =
            (fn['parameters'] as Map?)?.cast<String, dynamic>() ??
            <String, dynamic>{'type': 'object'};
        anthropicTools.add({
          'name': name,
          if (desc.isNotEmpty) 'description': desc,
          'input_schema': params,
        });
      }
    }

    // Collect final tools list: client + server + built-in web_search
    final List<Map<String, dynamic>> allTools = [];
    if (anthropicTools != null && anthropicTools.isNotEmpty) {
      allTools.addAll(anthropicTools);
    }
    if (tools != null && tools.isNotEmpty) {
      for (final t in tools) {
        if (t is Map &&
            t['type'] is String &&
            (t['type'] as String).startsWith('web_search_')) {
          allTools.add(t);
        }
      }
    }
    final builtIns = _builtInTools(config, modelId);
    if (builtIns.contains(BuiltInToolNames.search)) {
      Map<String, dynamic> ws = const <String, dynamic>{};
      try {
        final ov = config.modelOverrides[modelId];
        if (ov is Map && ov['webSearch'] is Map) {
          ws = (ov['webSearch'] as Map).cast<String, dynamic>();
        }
      } catch (_) {}
      final searchToolType = BuiltInToolsHelper.claudeBuiltInSearchToolType(
        cfg: config,
        modelId: modelId,
      );
      final entry = <String, dynamic>{
        'type': searchToolType,
        'name': 'web_search',
      };
      // The new dynamic web search (web_search_20260209) requires the
      // code_execution companion server tool on supported official models.
      if (searchToolType == 'web_search_20260209') {
        allTools.add(<String, dynamic>{
          'type': 'code_execution_20250825',
          'name': 'code_execution',
        });
      }
      if (ws['max_uses'] is int && (ws['max_uses'] as int) > 0) {
        entry['max_uses'] = ws['max_uses'];
      }
      if (ws['allowed_domains'] is List) {
        entry['allowed_domains'] = List<String>.from(
          (ws['allowed_domains'] as List).map((e) => e.toString()),
        );
      }
      if (ws['blocked_domains'] is List) {
        entry['blocked_domains'] = List<String>.from(
          (ws['blocked_domains'] as List).map((e) => e.toString()),
        );
      }
      if (ws['user_location'] is Map) {
        entry['user_location'] = (ws['user_location'] as Map)
            .cast<String, dynamic>();
      }
      allTools.add(entry);
    }

    // Claude server-side web fetch. Only the official Anthropic endpoint is
    // allowed: Claude-compatible relays (DeepSeek / gateways) reject or
    // silently ignore server tools.
    if (webFetchEnabled &&
        builtIns.contains(BuiltInToolNames.webFetch) &&
        BuiltInToolsHelper.supportsNativeWebFetch(
          cfg: config,
          modelId: modelId,
        )) {
      Map<String, dynamic> wf = const <String, dynamic>{};
      try {
        final ov = config.modelOverrides[modelId];
        if (ov is Map && ov['webFetch'] is Map) {
          wf = (ov['webFetch'] as Map).cast<String, dynamic>();
        }
      } catch (_) {}
      final fetchToolType = BuiltInToolsHelper.claudeBuiltInFetchToolType(
        cfg: config,
        modelId: modelId,
      );
      final maxContentTokens =
          (wf['maxContentTokens'] ?? wf['max_content_tokens']) as int?;
      final entry = <String, dynamic>{
        'type': fetchToolType,
        'name': 'web_fetch',
        'max_content_tokens': (maxContentTokens ?? 30000).clamp(1024, 200000),
      };
      final maxUses = (wf['maxUses'] ?? wf['max_uses']) as int?;
      if (maxUses != null && maxUses > 0) {
        entry['max_uses'] = maxUses.clamp(1, 20);
      }
      final allowed = _stringList(
        wf['allowedDomains'] ?? wf['allowed_domains'],
      );
      if (allowed.isNotEmpty) entry['allowed_domains'] = allowed;
      final blocked = _stringList(
        wf['blockedDomains'] ?? wf['blocked_domains'],
      );
      if (blocked.isNotEmpty) entry['blocked_domains'] = blocked;
      allTools.add(entry);
    }

    // Headers (constant across rounds)
    final baseHeaders = <String, String>{
      'x-api-key': _effectiveApiKey(config),
      'anthropic-version': '2023-06-01',
      'Content-Type': 'application/json',
      'Accept': stream ? 'text/event-stream' : 'application/json',
    };
    baseHeaders.addAll(_customHeaders(config, modelId));
    if (extraHeaders != null && extraHeaders.isNotEmpty) {
      baseHeaders.addAll(extraHeaders);
    }
    final claudeFetchToolType = BuiltInToolsHelper.claudeBuiltInFetchToolType(
      cfg: config,
      modelId: modelId,
    );
    final fetchBeta = BuiltInToolsHelper.claudeWebFetchBetaHeader(
      claudeFetchToolType,
    );
    if (webFetchEnabled &&
        fetchBeta != null &&
        builtIns.contains(BuiltInToolNames.webFetch) &&
        BuiltInToolsHelper.supportsNativeWebFetch(
          cfg: config,
          modelId: modelId,
        )) {
      final existing = (baseHeaders['anthropic-beta'] ?? '').trim();
      baseHeaders['anthropic-beta'] = existing.isEmpty
          ? fetchBeta
          : '$existing,$fetchBeta';
    }

    // Running conversation across rounds
    List<Map<String, dynamic>> convo = List<Map<String, dynamic>>.from(
      initialMessages,
    );
    TokenUsage? totalUsage;
    final usesAdaptive =
        isReasoning &&
        _claudeUsesAdaptiveThinking(
          upstreamModelId,
          thinkingBudget,
          config: config,
        );
    final claudeCaps = reasoningCapabilitiesForCall(
      ReasoningTransport.claude,
      upstreamModelId,
      config,
    );

    // === max_tokens negotiation ========================================
    // Anthropic requires `max_tokens` on every request, so unlike the
    // OpenAI-compatible paths we cannot hand the decision to the provider.
    // Start from the ceiling learned for this model (otherwise the highest
    // any current model accepts) and let a 400 state the real one. See
    // claude_max_tokens.dart. Callers that pin the value through `maxTokens`
    // or a customBody keep it and never negotiate.
    final extraClaude = _customBody(config, modelId);
    final pinnedMaxTokens =
        maxTokens != null ||
        extraClaude.containsKey('max_tokens') ||
        (extraBody?.containsKey('max_tokens') ?? false);
    // Learned caps are keyed by the logical model id (same convention as
    // LearnedContextWindows): every other learner/caller has that id on
    // hand, and it survives `apiModelId` mapping changes.
    // Value for the next attempt; rewritten by each negotiation round.
    // An explicit user `maxOutput` (Token limits field) lowers the start
    // value, but never raises it above the learned endpoint ceiling: a lower
    // user value is a deliberate budget choice, a higher one would only pay
    // for a 400 round trip.
    var negotiatedStart = claudeMaxTokensInitial;
    if (!pinnedMaxTokens) {
      final learnedCap = await LearnedMaxOutputCaps.lookup(config.id, modelId);
      final configuredCap = ModelRegistry.parseIntOverride(
        config.modelOverrides[modelId]?['maxOutput'],
      );
      negotiatedStart = learnedCap == null
          ? (configuredCap ?? claudeMaxTokensInitial)
          : (configuredCap == null
                ? learnedCap
                : math.min(learnedCap, configuredCap));
    }
    var sentMaxTokens = maxTokens ?? negotiatedStart;
    int maxTokensAttempts = 0;

    // Bounded loop: `pause_turn` / server-tool rounds continue the SAME turn
    // (provider-internal continuation, not a client tool loop). One
    // continuation max — the agent-loop kernel owns client tool execution.
    // `max_tokens` negotiation `continue`s through the same loop, so the
    // iteration bound is generous; `maxTokensAttempts` is the real limiter.
    var pauseTurnRounds = 0;
    for (var round = 0; round < 8; round++) {
      // Prepare request body per round
      // Anthropic requires `thinking.budget_tokens` to stay strictly below
      // `max_tokens`; a negotiated or learned ceiling below the requested
      // budget would otherwise 400 the retry with an unrelated-looking
      // error. Clamp the budget to what this attempt can carry.
      final thinkingBudgetForAttempt = claudeThinkingBudgetForMaxTokens(
        thinkingBudget,
        sentMaxTokens,
      );
      final thinking = isReasoning
          ? _claudeThinkingConfig(
              upstreamModelId,
              thinkingBudgetForAttempt,
              config: config,
            )
          : null;
      final outputConfig = isReasoning
          ? _claudeOutputConfig(upstreamModelId, thinkingBudget, config: config)
          : null;
      final body = <String, dynamic>{
        'model': upstreamModelId,
        'max_tokens': sentMaxTokens,
        'messages': convo,
        'stream': stream,
        if (systemPrompt.isNotEmpty) 'system': systemPrompt,
        if (config.claudePromptCachingEnabled == true)
          'cache_control': ProviderConfig.claudePromptCacheControl(
            config.claudePromptCachingTtl,
          ),
        if (!usesAdaptive &&
            !claudeCaps.samplingRequiresNone &&
            temperature != null)
          'temperature': temperature,
        if (!usesAdaptive && !claudeCaps.samplingRequiresNone && topP != null)
          'top_p': topP,
        if (allTools.isNotEmpty) 'tools': allTools,
        if (allTools.isNotEmpty) 'tool_choice': {'type': 'auto'},
        if (thinking != null) 'thinking': thinking,
        if (outputConfig != null) 'output_config': outputConfig,
      };
      if (extraClaude.isNotEmpty) {
        (body as Map<String, dynamic>).addAll(extraClaude);
      }
      if (extraBody != null && extraBody.isNotEmpty) {
        extraBody.forEach((k, v) {
          (body as Map<String, dynamic>)[k] = (v is String)
              ? _parseOverrideValue(v)
              : v;
        });
      }

      final request = http.Request('POST', url);
      request.headers.addAll(baseHeaders);
      final bodyBytes = ApiRequestEncoding.encodeJsonBody(body);
      request.bodyBytes = bodyBytes;

      final response = await client.send(request);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final errorBody = await response.stream.bytesToString();
        // Negotiate a max_tokens this endpoint accepts. Validation happens
        // before a single output byte, so `continue` is invisible downstream;
        // null means the failure is not ours to fix and it throws as before.
        if (response.statusCode == 400 && !pinnedMaxTokens) {
          final nextMaxTokens = claudeMaxTokensNextOn400(
            errorBody: errorBody,
            current: sentMaxTokens,
            attempts: maxTokensAttempts,
          );
          // Record any ceiling the server stated even when the attempt
          // budget is spent or the value is unchanged — the next message
          // then starts from the last stated value instead of paying the
          // same 400 again (min-keep makes re-recording a no-op).
          await rememberClaudeOutputCeiling(config.id, modelId, errorBody);
          if (nextMaxTokens != null) {
            maxTokensAttempts += 1;
            sentMaxTokens = nextMaxTokens;
            // A `prompt is too long` body also states the context window.
            // This negotiation consumes the error before the L1
            // context-overflow trim path would see it, so the window (a
            // model fact, unlike the per-request slack) is remembered here
            // — keyed by the logical model id, like every other
            // LearnedContextWindows call site.
            final statedWindow = parseClaudePromptTooLongWindow(errorBody);
            if (statedWindow != null) {
              await LearnedContextWindows.record(
                config.id,
                modelId,
                statedWindow,
              );
            }
            continue;
          }
        }
        // Only genuine (terminal) failures reach the summary: a successful
        // max_tokens negotiation is a self-healing validation 400 and must not
        // add wire-log noise.
        _logFailedRequestSummary(
          debugRequestId: debugRequestId,
          label: 'claude messages stream',
          statusCode: response.statusCode,
          bodyBytes: bodyBytes.length,
          target: visionTarget,
          profile: visionImageProfile,
          visionPlan: visionPlan,
          imagePlan: imagePlan,
        );
        throw ApiHttpException(
          response.statusCode,
          errorBody,
          headers: response.headers,
        );
      }

      // Non-streaming path: parse full JSON, handle tool_use, then continue loop if needed.
      if (!stream) {
        final txt = await response.stream.bytesToString();
        final obj = jsonDecode(txt) as Map;
        // Sync the L1 retry loop's silent-interruption detector with the
        // non-streaming response. A non-streaming JSON response is by
        // definition a complete turn, so fill in a non-null finishReason
        // and mark usage as present whenever usage was sent.
        if (flags != null) {
          flags.finishReason = 'end_turn';
          flags.hasUsage = (obj['usage'] as Map?) != null;
        }
        // Usage
        try {
          final u = (obj['usage'] as Map?)?.cast<String, dynamic>();
          if (u != null) {
            final round = _parseUsage(
              config: config,
              modelId: modelId,
              rawUsage: u,
              wire: UsageWire.anthropicMessages,
              upstreamModelId: upstreamModelId,
            );
            if (round != null) {
              totalUsage = (totalUsage ?? const TokenUsage()).accumulate(round);
            }
          }
        } catch (_) {}
        final content = (obj['content'] as List?) ?? const <dynamic>[];
        final List<Map<String, dynamic>> assistantBlocks =
            <Map<String, dynamic>>[];
        final Map<String, Map<String, dynamic>> toolUses =
            <String, Map<String, dynamic>>{}; // id -> {name,args}
        final buf = StringBuffer();
        for (final it in content) {
          if (it is! Map) continue;
          final type = (it['type'] ?? '').toString();
          if (type == 'text') {
            final t = (it['text'] ?? '').toString();
            if (t.isNotEmpty) {
              assistantBlocks.add({'type': 'text', 'text': t});
              buf.write(t);
            }
          } else if (type == 'thinking' || type == 'redacted_thinking') {
            // Preserve thinking blocks unmodified for tool-use continuation.
            // When thinking is enabled, the next request must include the last assistant
            // message starting with a thinking/redacted_thinking block.
            try {
              final block = Map<String, dynamic>.from(
                it.cast<String, dynamic>(),
              );
              if (_keepClaudeThinkingBlock(
                block,
                requiresSignature: requiresClaudeThinkingSignature,
              )) {
                assistantBlocks.add(block);
              }
            } catch (_) {}
          } else if (type == 'tool_use') {
            final id = (it['id'] ?? '').toString();
            final name = _claudeResponseToolName(
              config,
              (it['name'] ?? '').toString(),
            );
            final args =
                (it['input'] as Map?)?.cast<String, dynamic>() ??
                const <String, dynamic>{};
            if (id.isNotEmpty) {
              toolUses[id] = {'name': name, 'args': args};
              assistantBlocks.add({
                'type': 'tool_use',
                'id': id,
                'name': name,
                'input': args,
              });
            }
          }
        }
        if (toolUses.isNotEmpty) {
          final callInfos = <ToolCallInfo>[];
          for (final e in toolUses.entries) {
            callInfos.add(
              ToolCallInfo(
                id: e.key,
                name: (e.value['name'] ?? '').toString(),
                arguments: (e.value['args'] as Map<String, dynamic>),
              ),
            );
          }
          // P0-3: carry this round's thinking blocks (with signatures) so the
          // agent-loop kernel can echo them on the follow-up assistant
          // message — Anthropic rejects tool-continuation requests that drop
          // the thinking block when thinking is enabled.
          final thinkingBlocks = _filterClaudeThinkingBlocks(
            assistantBlocks,
            requiresSignature: requiresClaudeThinkingSignature,
          );
          yield ChatStreamChunk(
            content: '',
            isDone: false,
            totalTokens: (totalUsage?.totalTokens ?? 0),
            usage: totalUsage,
            toolCalls: callInfos,
            // Never persist an empty list: official endpoints drop every
            // unsigned block, and the follow-up then needs no extras at all.
            assistantExtras: thinkingBlocks.isEmpty
                ? null
                : <String, dynamic>{'claude_thinking_blocks': thinkingBlocks},
          );
          // Single round: surface the tool calls and stop. A non-streaming
          // JSON response is by definition a complete turn — sync the L1
          // silent-interruption detector so the cancelled round is never
          // re-requested. The agent-loop kernel executes the tools.
          if (flags != null) {
            flags.finishReason ??= 'end_turn';
            flags.hasUsage = flags.hasUsage || totalUsage != null;
          }
          return;
        }
        // No tool use -> return final text
        yield ChatStreamChunk(
          content: buf.toString(),
          isDone: true,
          totalTokens: (totalUsage?.totalTokens ?? 0),
          usage: totalUsage,
        );
        return;
      }

      final sse = response.stream.transform(utf8.decoder);
      String buffer = '';
      int roundTokens = 0;
      TokenUsage? usage;
      Map<String, dynamic>? anthropicUsageRaw;
      String? _lastStopReason;

      // Per-round accumulation
      final Map<String, Map<String, dynamic>> _anthToolUse =
          <String, Map<String, dynamic>>{}; // id -> {name, args}
      final Map<int, String> _cliIndexToId =
          <int, String>{}; // client tool: index -> id
      final List<Map<String, dynamic>> assistantBlocks =
          <Map<String, dynamic>>[];
      final StringBuffer textBuf = StringBuffer();

      // Track thinking blocks so they can be sent back for tool-use continuation.
      final Map<int, int> _thinkingIndexToAssistantBlock = <int, int>{};
      final Map<int, StringBuffer> _thinkingText = <int, StringBuffer>{};
      final Map<int, StringBuffer> _thinkingSig = <int, StringBuffer>{};
      final Map<int, int> _redactedThinkingIndexToAssistantBlock = <int, int>{};
      final Map<int, StringBuffer> _redactedThinkingData =
          <int, StringBuffer>{};

      int? _parseIndex(dynamic raw) {
        if (raw == null) return null;
        if (raw is int) return raw;
        return int.tryParse(raw.toString());
      }

      void _flushTextBlock() {
        final t = textBuf.toString();
        if (t.isNotEmpty) {
          assistantBlocks.add({'type': 'text', 'text': t});
          textBuf.clear();
        }
      }

      // Server tool helpers (web_search)
      final Map<int, String> _srvIndexToId = <int, String>{};
      final Map<String, String> _srvArgsStr = <String, String>{};
      final Map<int, String> _srvIndexToName = <int, String>{};
      final Map<int, int> _srvIndexToBlock = <int, int>{};
      final Map<String, Map<String, dynamic>> _srvArgs =
          <String, Map<String, dynamic>>{};

      bool messageStopped = false;

      await for (final chunk in sse) {
        buffer += chunk;
        final lines = buffer.split('\n');
        buffer = lines.last;

        for (int i = 0; i < lines.length - 1; i++) {
          final line = lines[i].trim();
          if (line.isEmpty || !line.startsWith('data:')) continue;

          final data = line.substring(5).trimLeft();
          try {
            final obj = jsonDecode(data);
            final type = obj['type'];

            if (type == 'content_block_start') {
              final cb = obj['content_block'];
              final idx = _parseIndex(obj['index']);
              if (cb is Map && (cb['type'] == 'thinking')) {
                // Preserve thinking blocks (with signature) for tool-use continuation.
                _flushTextBlock();
                if (idx != null) {
                  assistantBlocks.add({
                    'type': 'thinking',
                    'thinking': '',
                    'signature': '',
                  });
                  _thinkingIndexToAssistantBlock[idx] =
                      assistantBlocks.length - 1;
                  _thinkingText[idx] = StringBuffer();
                  _thinkingSig[idx] = StringBuffer();
                }
              } else if (cb is Map && (cb['type'] == 'redacted_thinking')) {
                _flushTextBlock();
                if (idx != null) {
                  assistantBlocks.add({
                    'type': 'redacted_thinking',
                    'data': '',
                  });
                  _redactedThinkingIndexToAssistantBlock[idx] =
                      assistantBlocks.length - 1;
                  _redactedThinkingData[idx] = StringBuffer();
                }
              } else if (cb is Map && (cb['type'] == 'tool_use')) {
                // Flush text block before tool_use
                _flushTextBlock();
                final id = (cb['id'] ?? '').toString();
                final name = _claudeResponseToolName(
                  config,
                  (cb['name'] ?? '').toString(),
                );
                final idx2 = idx ?? -1;
                if (id.isNotEmpty) {
                  _anthToolUse.putIfAbsent(
                    id,
                    () => {'name': name, 'args': ''},
                  );
                  assistantBlocks.add({
                    'type': 'tool_use',
                    'id': id,
                    'name': name,
                    'input': {},
                  });
                  if (idx2 >= 0) _cliIndexToId[idx2] = id;
                  // Single-round: the round-end surface yields one chunk with
                  // the fully-assembled arguments instead of a placeholder.
                }
              } else if (cb is Map && (cb['type'] == 'server_tool_use')) {
                final id = (cb['id'] ?? '').toString();
                final name = (cb['name'] ?? '').toString();
                final idx2 = idx ?? -1;
                if (id.isNotEmpty && idx2 >= 0) {
                  _srvIndexToId[idx2] = id;
                  _srvIndexToName[idx2] = name;
                  _srvArgsStr[id] = '';
                  _srvIndexToBlock[idx2] = assistantBlocks.length;
                  assistantBlocks.add(Map<String, dynamic>.from(cb));
                }
                // Single-round: the round-end surface owns tool-call emission.
              } else if (cb is Map &&
                  (cb['type'] == 'web_search_tool_result')) {
                // Emit simplified search results to UI
                final toolUseId = (cb['tool_use_id'] ?? '').toString();
                final contentBlock = cb['content'];
                final items = <Map<String, dynamic>>[];
                String? errorCode;
                if (contentBlock is List) {
                  for (int j = 0; j < contentBlock.length; j++) {
                    final it = contentBlock[j];
                    if (it is Map && (it['type'] == 'web_search_result')) {
                      items.add({
                        'index': j + 1,
                        'title': (it['title'] ?? '').toString(),
                        'url': (it['url'] ?? '').toString(),
                        if ((it['page_age'] ?? '').toString().isNotEmpty)
                          'page_age': (it['page_age'] ?? '').toString(),
                      });
                    }
                  }
                } else if (contentBlock is Map &&
                    (contentBlock['type'] == 'web_search_tool_result_error')) {
                  errorCode = (contentBlock['error_code'] ?? '').toString();
                }
                // Keep the server result block for pause_turn continuation.
                assistantBlocks.add(Map<String, dynamic>.from(cb));
                Map<String, dynamic> args = const <String, dynamic>{};
                if (_srvArgs.containsKey(toolUseId)) {
                  args = _srvArgs[toolUseId]!;
                }
                final payload = jsonEncode({
                  'items': items,
                  if ((errorCode ?? '').isNotEmpty) 'error': errorCode,
                });
                yield ChatStreamChunk(
                  content: '',
                  isDone: false,
                  totalTokens: roundTokens,
                  usage: usage,
                  toolResults: [
                    ToolResultInfo(
                      id: toolUseId.isEmpty ? 'builtin_search' : toolUseId,
                      name: 'search_web',
                      arguments: args,
                      content: payload,
                    ),
                  ],
                );
              } else if (cb is Map && (cb['type'] == 'web_fetch_tool_result')) {
                // Keep the server result block for pause_turn continuation.
                assistantBlocks.add(Map<String, dynamic>.from(cb));
                final toolUseId = (cb['tool_use_id'] ?? '').toString();
                final contentBlock = cb['content'];
                String? url;
                String? errorCode;
                String? errorMessage;
                String? text;
                if (contentBlock is Map) {
                  if ((contentBlock['type'] ?? '').toString() ==
                      'web_fetch_tool_result_error') {
                    errorCode = (contentBlock['error_code'] ?? '')
                        .toString()
                        .trim();
                    errorMessage = (contentBlock['error_message'] ?? '')
                        .toString()
                        .trim();
                  } else {
                    url = (contentBlock['url'] ?? '').toString().trim();
                    final inner = contentBlock['content'];
                    if (inner is String) {
                      text = inner;
                    } else if (inner is Map) {
                      final source = inner['source'];
                      if (source is Map && source['data'] is String) {
                        text = source['data'] as String;
                      }
                      if ((text ?? '').isEmpty && inner['content'] is String) {
                        text = inner['content'] as String;
                      }
                    }
                    if ((text ?? '').isEmpty &&
                        contentBlock['text'] is String) {
                      text = contentBlock['text'] as String;
                    }
                  }
                }
                Map<String, dynamic> args = const <String, dynamic>{};
                if (_srvArgs.containsKey(toolUseId)) {
                  args = _srvArgs[toolUseId]!;
                }
                var fetched = (text ?? '').trim();
                if (fetched.length > 20000) {
                  fetched = '${fetched.substring(0, 20000)}…';
                }
                final payload = StringBuffer();
                if ((url ?? '').isNotEmpty) payload.writeln('URL: $url');
                if ((errorCode ?? '').isNotEmpty) {
                  payload.writeln('Error: $errorCode');
                }
                if ((errorMessage ?? '').isNotEmpty) {
                  payload.writeln('Message: $errorMessage');
                }
                if (fetched.isNotEmpty) {
                  payload
                    ..writeln()
                    ..write(fetched);
                }
                final payloadText = payload.toString().trim();
                yield ChatStreamChunk(
                  content: '',
                  isDone: false,
                  totalTokens: roundTokens,
                  usage: usage,
                  toolResults: [
                    ToolResultInfo(
                      id: toolUseId.isEmpty ? 'builtin_web_fetch' : toolUseId,
                      name: 'web_fetch',
                      arguments: args,
                      content: payloadText,
                    ),
                  ],
                );
              }
            } else if (type == 'content_block_delta') {
              final delta = obj['delta'];
              if (delta != null) {
                if (delta['type'] == 'text_delta') {
                  final content = delta['text'] ?? '';
                  if (content is String && content.isNotEmpty) {
                    textBuf.write(content);
                    yield ChatStreamChunk(
                      content: content,
                      isDone: false,
                      totalTokens: roundTokens,
                    );
                  }
                } else if (delta['type'] == 'thinking_delta') {
                  final idx = _parseIndex(obj['index']);
                  final thinking =
                      (delta['thinking'] ?? delta['text'] ?? '') as String;
                  if (thinking.isNotEmpty) {
                    yield ChatStreamChunk(
                      content: '',
                      reasoning: thinking,
                      isDone: false,
                      totalTokens: roundTokens,
                    );
                    if (idx != null && _thinkingText.containsKey(idx)) {
                      _thinkingText[idx]!.write(thinking);
                    }
                  }
                } else if (delta['type'] == 'signature_delta') {
                  final idx = _parseIndex(obj['index']);
                  final sig = (delta['signature'] ?? '').toString();
                  if (sig.isNotEmpty &&
                      idx != null &&
                      _thinkingSig.containsKey(idx)) {
                    _thinkingSig[idx]!.write(sig);
                  }
                } else if (delta['type'] == 'redacted_thinking_delta') {
                  final idx = _parseIndex(obj['index']);
                  final data = (delta['data'] ?? '').toString();
                  if (data.isNotEmpty &&
                      idx != null &&
                      _redactedThinkingData.containsKey(idx)) {
                    _redactedThinkingData[idx]!.write(data);
                  }
                } else if (delta['type'] == 'tool_use_delta') {
                  // Client tool input fragments stream under the same content_block index
                  final idx = (obj['index'] is int)
                      ? obj['index'] as int
                      : int.tryParse((obj['index'] ?? '').toString());
                  final id = (idx != null && _cliIndexToId.containsKey(idx))
                      ? _cliIndexToId[idx]!
                      : '';
                  if (id.isNotEmpty) {
                    final argsDelta =
                        (delta['partial_json'] ??
                                delta['input'] ??
                                delta['text'] ??
                                '')
                            .toString();
                    final entry = _anthToolUse.putIfAbsent(
                      id,
                      () => {'name': '', 'args': ''},
                    );
                    if (argsDelta.isNotEmpty) {
                      entry['args'] = (entry['args'] ?? '') + argsDelta;
                    }
                  }
                } else if (delta['type'] == 'input_json_delta') {
                  final idxRaw = obj['index'];
                  final index = (idxRaw is int)
                      ? idxRaw
                      : int.tryParse((idxRaw ?? '').toString());
                  final part = (delta['partial_json'] ?? '').toString();
                  if (index != null && part.isNotEmpty) {
                    if (_cliIndexToId.containsKey(index)) {
                      final id = _cliIndexToId[index]!;
                      final entry = _anthToolUse.putIfAbsent(
                        id,
                        () => {'name': '', 'args': ''},
                      );
                      entry['args'] = (entry['args'] ?? '') + part;
                    } else if (_srvIndexToId.containsKey(index)) {
                      final id = _srvIndexToId[index]!;
                      _srvArgsStr[id] = (_srvArgsStr[id] ?? '') + part;
                    }
                  }
                }
              }
            } else if (type == 'content_block_stop') {
              final idx = _parseIndex(obj['index']);
              // Finalize thinking blocks so they can be sent back unmodified.
              if (idx != null &&
                  _thinkingIndexToAssistantBlock.containsKey(idx)) {
                final pos = _thinkingIndexToAssistantBlock.remove(idx)!;
                final t = _thinkingText.remove(idx)?.toString() ?? '';
                final sig = _thinkingSig.remove(idx)?.toString() ?? '';
                assistantBlocks[pos] = {
                  'type': 'thinking',
                  'thinking': t,
                  'signature': sig,
                };
              }
              if (idx != null &&
                  _redactedThinkingIndexToAssistantBlock.containsKey(idx)) {
                final pos = _redactedThinkingIndexToAssistantBlock.remove(idx)!;
                final data =
                    _redactedThinkingData.remove(idx)?.toString() ?? '';
                assistantBlocks[pos] = {
                  'type': 'redacted_thinking',
                  'data': data,
                };
              }
              String id = (obj['content_block']?['id'] ?? obj['id'] ?? '')
                  .toString();
              if (id.isEmpty && idx != null && _cliIndexToId.containsKey(idx)) {
                id = _cliIndexToId[idx]!;
              }
              if (id.isNotEmpty && _anthToolUse.containsKey(id)) {
                final name = (_anthToolUse[id]!['name'] ?? '').toString();
                final args = _decodeToolArguments(
                  _anthToolUse[id]!['args'],
                  name,
                ).arguments;
                // Update last assistant tool_use block input
                for (int k = assistantBlocks.length - 1; k >= 0; k--) {
                  final b = assistantBlocks[k];
                  if (b['type'] == 'tool_use' &&
                      (b['id']?.toString() ?? '') == id) {
                    assistantBlocks[k] = {
                      'type': 'tool_use',
                      'id': id,
                      'name': name,
                      'input': args,
                    };
                    break;
                  }
                }
                // Client tool execution belongs to the agent-loop kernel.
              } else {
                if (idx != null && _srvIndexToId.containsKey(idx)) {
                  final sid = _srvIndexToId[idx]!;
                  final args = _decodeToolArguments(
                    _srvArgsStr[sid],
                    _srvIndexToName[idx] ?? 'web_search',
                  ).arguments;
                  _srvArgs[sid] = args;
                  final blockIndex = _srvIndexToBlock[idx];
                  if (blockIndex != null &&
                      blockIndex >= 0 &&
                      blockIndex < assistantBlocks.length) {
                    assistantBlocks[blockIndex]['input'] = args;
                  }
                  final srvName = _srvIndexToName[idx] ?? 'web_search';
                  if (srvName != 'code_execution') {
                    yield ChatStreamChunk(
                      content: '',
                      isDone: false,
                      totalTokens: roundTokens,
                      usage: usage,
                      toolCalls: [
                        ToolCallInfo(
                          id: sid,
                          name: srvName == 'web_fetch'
                              ? 'web_fetch'
                              : 'search_web',
                          arguments: args,
                          // Server-side execution: display-only for the UI —
                          // the kernel must not run it as a client tool.
                          execute: false,
                        ),
                      ],
                    );
                  }
                }
              }
            } else if (type == 'message_start') {
              final u = obj['message']?['usage'];
              if (u is Map) {
                anthropicUsageRaw = ProviderUsageParser.mergeRawUsageSnapshots(
                  anthropicUsageRaw,
                  u.cast<String, dynamic>(),
                );
              }
            } else if (type == 'message_delta') {
              final u = obj['usage'] ?? obj['message']?['usage'];
              if (u is Map) {
                anthropicUsageRaw = ProviderUsageParser.mergeRawUsageSnapshots(
                  anthropicUsageRaw,
                  u.cast<String, dynamic>(),
                );
                final parsed = _parseUsage(
                  config: config,
                  modelId: modelId,
                  rawUsage: anthropicUsageRaw,
                  wire: UsageWire.anthropicMessages,
                  upstreamModelId: upstreamModelId,
                );
                if (parsed != null) {
                  usage = (usage ?? const TokenUsage()).merge(parsed);
                  roundTokens = usage!.totalTokens;
                }
              }
              // Capture stop reason to handle pause_turn for server tools
              try {
                final d = obj['delta'];
                final sr = (d is Map)
                    ? (d['stop_reason'] ?? d['stopReason'])
                    : null;
                if (sr is String && sr.isNotEmpty) {
                  _lastStopReason = sr;
                  flags?.finishReason = sr;
                }
              } catch (_) {}
            } else if (type == 'message_stop') {
              if (anthropicUsageRaw != null && usage == null) {
                final parsed = _parseUsage(
                  config: config,
                  modelId: modelId,
                  rawUsage: anthropicUsageRaw,
                  wire: UsageWire.anthropicMessages,
                  upstreamModelId: upstreamModelId,
                );
                if (parsed != null) {
                  usage = parsed;
                  roundTokens = usage!.totalTokens;
                }
              }
              // Flush remaining text
              final t = textBuf.toString();
              if (t.isNotEmpty) {
                assistantBlocks.add({'type': 'text', 'text': t});
              }
              messageStopped = true;
            }
          } catch (_) {
            // ignore malformed chunk
          }
        }
        if (messageStopped) break; // break await-for
      }

      // Interrupted Claude streams have partial output; never price an
      // incomplete round as if it were complete.
      if (!messageStopped && usage != null) {
        final mu = usage!.messageUsage;
        if (mu != null && mu.costKind != 'actual') {
          final downgraded = mu.asUnknown('incompleteUsage');
          usage = TokenUsage(
            promptTokens: usage!.promptTokens,
            completionTokens: usage!.completionTokens,
            cachedTokens: usage!.cachedTokens,
            totalTokens: usage!.totalTokens,
            subagentTokens: usage!.subagentTokens,
            messageUsage: downgraded,
          );
        }
      }

      // Merge usage across rounds for final token count
      if (usage != null) {
        totalUsage = (totalUsage ?? const TokenUsage()).accumulate(usage!);
      }

      // If no client tool calls, decide whether to continue (pause_turn/server tool) or finalize
      if (_anthToolUse.isEmpty) {
        final hadServerTool =
            assistantBlocks.any(
              (b) =>
                  (b is Map) &&
                  (b['type'] == 'tool_use' || b['type'] == 'text'),
            ) &&
            _srvIndexToId.isNotEmpty;
        final sr = _lastStopReason ?? '';
        if ((sr == 'pause_turn' || hadServerTool) && pauseTurnRounds == 0) {
          pauseTurnRounds += 1;
          // Continue this turn with assistant content only
          final replayBlocks = <Map<String, dynamic>>[
            for (final b in assistantBlocks)
              if (b['type'] != 'thinking' ||
                  _keepClaudeThinkingBlock(
                    b,
                    requiresSignature: requiresClaudeThinkingSignature,
                  ))
                b,
          ];
          convo = [
            ...convo,
            {'role': 'assistant', 'content': replayBlocks},
          ];
          // Loop to next round
          continue;
        }
        // Surface the stop reason to the L1 retry loop for silent
        // interruption detection. Claude always sends `message_stop`,
        // so [finishReason] will normally be set here — the retry loop
        // only fires on a truly dropped connection.
        if (flags != null) {
          flags.finishReason = _lastStopReason;
          flags.hasUsage = (totalUsage ?? usage) != null;
        }
        yield ChatStreamChunk(
          content: '',
          isDone: true,
          totalTokens: (totalUsage?.totalTokens ?? roundTokens),
          usage: totalUsage ?? usage,
          finishReason: _lastStopReason,
          hasUsage: (totalUsage ?? usage) != null,
        );
        return;
      }

      // Single-round: surface every collected tool call once and stop without
      // executing them — the agent-loop kernel runs them and builds the
      // tool_result continuation.
      final exposed = <ToolCallInfo>[];
      for (final entry in _anthToolUse.entries) {
        final name = (entry.value['name'] ?? '').toString();
        final parsed = _decodeToolArguments(entry.value['args'], name);
        exposed.add(
          ToolCallInfo(
            id: entry.key,
            name: name,
            arguments: parsed.arguments,
            argumentsError: parsed.error,
          ),
        );
      }
      if (exposed.isNotEmpty) {
        // P0-3: carry this round's thinking blocks (with signatures) so the
        // agent-loop kernel can echo them on the follow-up assistant
        // message — Anthropic rejects tool-continuation requests that drop
        // the thinking block when thinking is enabled.
        final thinkingBlocks = _filterClaudeThinkingBlocks(
          assistantBlocks,
          requiresSignature: requiresClaudeThinkingSignature,
        );
        yield ChatStreamChunk(
          content: '',
          isDone: false,
          totalTokens: (totalUsage?.totalTokens ?? roundTokens),
          usage: totalUsage ?? usage,
          toolCalls: exposed,
          assistantExtras: thinkingBlocks.isEmpty
              ? null
              : <String, dynamic>{'claude_thinking_blocks': thinkingBlocks},
        );
      }
      // Claude always sends `message_stop` (synced into flags above when
      // message_delta carried a stop_reason); the fallback guards against
      // a vendor variant that ends the SSE body without one. Either way this
      // is a definitive round end — sync the L1 silent-interruption detector
      // so the cancelled round is never re-requested.
      if (flags != null) {
        flags.finishReason ??= _lastStopReason ?? 'tool_use';
        flags.hasUsage = flags.hasUsage || (totalUsage ?? usage) != null;
      }
      return;
    }

    // Safety net: the max_tokens negotiation cap (2) and the pause_turn cap
    // (1) make the round bound above exhaustive, so this is unreachable.
    // Emit a terminal chunk anyway — a silent generator end would leave the
    // UI streaming forever.
    if (flags != null) {
      flags.finishReason ??= 'end_turn';
      flags.hasUsage = totalUsage != null;
    }
    yield ChatStreamChunk(
      content: '',
      isDone: true,
      totalTokens: totalUsage?.totalTokens ?? 0,
      usage: totalUsage,
    );
  }

  /// Gemini `parts` for one neutral message. Shared by the streaming and
  /// non-streaming builders so both transports encode vision identically.
  static Future<List<Map<String, dynamic>>> _buildGeminiContentParts({
    required Map<String, dynamic> msg,
    required String raw,
    required String role,
    required bool isLast,
    required int messageIndex,
    required VisionRequestImagePlan? visionPlan,
    required List<String>? userImagePaths,
  }) async {
    final nativeParts = _nativeInputPartsFor(msg, NativeInputProtocol.gemini);
    final msgPlan = visionPlan?.byMessageIndex[messageIndex];
    final parts = <Map<String, dynamic>>[];

    if (msgPlan != null) {
      // The planner scans raw persisted content, so a replayed Gemini model
      // turn can still carry its thought-signature comment inside cleanText.
      // Strip it before it leaks into a visible text part (the transport
      // already extracted the signature meta from the raw message).
      final planText = _extractGeminiThoughtMeta(msgPlan.cleanText).cleanedText
          .trim();
      if (planText.isNotEmpty) {
        parts.add({'text': planText});
      }
      for (final image in msgPlan.images) {
        parts.add({
          'inline_data': {
            'mime_type': image.mime,
            'data': base64Encode(image.bytes),
          },
        });
      }
      for (final url in msgPlan.remoteImageUrls) {
        parts.add({'text': '(image) $url'});
      }
      for (final video in msgPlan.videos) {
        if (video.startsWith('data:')) {
          final mime = _normalizeGeminiVideoMime(_mimeFromDataUrl(video));
          final idx = video.indexOf('base64,');
          if (idx > 0) {
            parts.add({
              'inline_data': {
                'mime_type': mime,
                'data': video.substring(idx + 7),
              },
            });
          }
        } else if (video.startsWith('http://') ||
            video.startsWith('https://')) {
          parts.add({'text': '(video) $video'});
        } else {
          try {
            final mime = _normalizeGeminiVideoMime(_mimeFromPath(video));
            final b64 = await _encodeBase64File(video, withPrefix: false);
            parts.add({
              'inline_data': {'mime_type': mime, 'data': b64},
            });
          } catch (_) {
            // The planner validated readability before we got here; a race
            // must fail loudly instead of faking a text placeholder.
            throw InlineMediaUnreadableException(_visionBasename(video));
          }
        }
      }
      if (nativeParts.isNotEmpty) parts.addAll(nativeParts);
      return parts;
    }

    final plannerActive =
        visionPlan != null &&
        visionPlan.normalizeUserImages &&
        msg['content'] is String;
    if (plannerActive) {
      if (raw.isNotEmpty) parts.add({'text': raw});
      if (nativeParts.isNotEmpty) parts.addAll(nativeParts);
      return parts;
    }

    // Legacy path (planner disabled / structured content): unchanged.
    final seenSources = <String>{};
    String normalizeSrc(String src) {
      if (src.startsWith('http') || src.startsWith('data:')) return src;
      try {
        return SandboxPathResolver.fix(src);
      } catch (_) {
        return src;
      }
    }

    final hasMarkdownImages = raw.contains('![') && raw.contains('](');
    final hasCustomImages = raw.contains('[image:');
    final hasAttachedImages =
        isLast && role == 'user' && (userImagePaths?.isNotEmpty == true);
    if (hasMarkdownImages ||
        hasCustomImages ||
        hasAttachedImages ||
        nativeParts.isNotEmpty) {
      final parsed = await _parseTextAndImages(
        raw,
        // Gemini API 目前无法直接拉取远程 http(s) 图片
        allowRemoteImages: false,
        allowLocalImages: true,
        keepRemoteMarkdownText: true,
      );
      if (parsed.text.isNotEmpty) parts.add({'text': parsed.text});
      for (final ref in parsed.images) {
        final normalized = normalizeSrc(ref.src);
        if (!seenSources.add(normalized)) continue;
        if (ref.kind == 'data') {
          final mime = _mimeFromDataUrl(ref.src);
          final idx = ref.src.indexOf('base64,');
          if (idx > 0) {
            final b64 = ref.src.substring(idx + 7);
            parts.add({
              'inline_data': {'mime_type': mime, 'data': b64},
            });
          } else {
            parts.add({'text': ref.src});
          }
        } else if (ref.kind == 'path') {
          final mime = _mimeFromPath(ref.src);
          final b64 = await _encodeBase64File(ref.src, withPrefix: false);
          parts.add({
            'inline_data': {'mime_type': mime, 'data': b64},
          });
        } else {
          parts.add({'text': '(image) ${ref.src}'});
        }
      }
      if (hasAttachedImages) {
        for (final p in userImagePaths!) {
          final normalized = normalizeSrc(p);
          if (!seenSources.add(normalized)) continue;
          if (p.startsWith('data:')) {
            final mime = _mimeFromDataUrl(p);
            final idx = p.indexOf('base64,');
            if (idx > 0) {
              final b64 = p.substring(idx + 7);
              parts.add({
                'inline_data': {'mime_type': mime, 'data': b64},
              });
            }
          } else if (!(p.startsWith('http://') || p.startsWith('https://'))) {
            final mime = _mimeFromPath(p);
            final b64 = await _encodeBase64File(p, withPrefix: false);
            parts.add({
              'inline_data': {'mime_type': mime, 'data': b64},
            });
          } else {
            parts.add({'text': '(image) ${p}'});
          }
        }
      }
      if (nativeParts.isNotEmpty) parts.addAll(nativeParts);
    } else if (raw.isNotEmpty) {
      parts.add({'text': raw});
    }
    return parts;
  }

  static Stream<ChatStreamChunk> _sendGoogleStream(
    http.Client client,
    ProviderConfig config,
    String modelId,
    List<Map<String, dynamic>> messages, {
    List<String>? userImagePaths,
    int? thinkingBudget,
    double? temperature,
    double? topP,
    int? maxTokens,
    List<Map<String, dynamic>>? tools,
    Map<String, String>? extraHeaders,
    Map<String, dynamic>? extraBody,
    bool stream = true,
    bool webFetchEnabled = true,
    String? imageAspectRatio,
    ToolImagePlan? imagePlan,
    VisionRequestImagePlan? visionPlan,
    // Failure-summary context (plan §A).
    VisionImageTarget? visionTarget,
    VisionImageProfile visionImageProfile = VisionImageProfile.user,
    String? debugRequestId,
    StreamAttemptFlags? flags,
  }) async* {
    // Resolve the upstream id once: capability checks for thought signatures
    // and multimodal functionResponse parts must agree, otherwise a logical
    // alias could add image parts while skipping the required signature.
    final upstreamModelId = _apiModelId(config, modelId);
    final bool _persistGeminiThoughtSigs = isGeminiThoughtSignatureModel(
      upstreamModelId,
    );
    // Gemini 3+ accepts multimodal functionResponse parts; older generations
    // stay text-only even if the planner produced images.
    final bool gemini3 = isGemini3OrNewer(upstreamModelId);
    final String geminiScope = _geminiProviderScope(config, modelId: modelId);
    final builtIns = _builtInTools(config, modelId);
    final enableYoutube = builtIns.contains(BuiltInToolNames.youtube);
    // Non-streaming path: use generateContent
    if (!stream) {
      // A non-streaming response is by definition a complete turn —
      // sync the L1 retry loop's silent-interruption detector.
      if (flags != null) {
        flags.finishReason = 'STOP';
      }
      final isVertex = config.vertexAI == true;
      final url = resolveProviderRequestUrl(
        baseUrl: config.baseUrl,
        providerType: 'google',
        modelId: modelId,
        vertexAI: isVertex,
        location: config.location,
        projectId: config.projectId,
      ).url;

      // Convert messages to contents
      final contents = <Map<String, dynamic>>[];
      for (int i = 0; i < messages.length; i++) {
        final msg = messages[i];
        final role0 = (msg['role'] ?? 'user').toString();
        // Convert replayed OpenAI-format tool messages to Gemini functionResponse.
        if (role0 == 'tool') {
          final name = (msg['name'] ?? '').toString();
          final content = (msg['content'] ?? '').toString();
          final toolCallId = (msg['tool_call_id'] ?? '').toString();
          if (name.isNotEmpty) {
            Map<String, dynamic> response;
            try {
              response = (jsonDecode(content) as Map).cast<String, dynamic>();
            } catch (_) {
              response = {'result': content};
            }
            final resolution = imagePlan?.byMessageIndex[i];
            final attachedImages =
                resolution?.images ?? const <ToolImagePayload>[];
            final hasImages = attachedImages.isNotEmpty;
            final cleanText = resolution?.cleanText ?? content;
            final functionResponse = <String, dynamic>{
              'name': name,
              // Only the multimodal (image-bearing) response needs the call-id
              // echo; keeping the text-only shape unchanged avoids provider
              // drift for existing Gemini conversations.
              if (gemini3 && hasImages && toolCallId.isNotEmpty)
                'id': toolCallId,
              'response': hasImages
                  ? _geminiResponseWithImages(cleanText)
                  : response,
              if (hasImages)
                'parts': <Map<String, dynamic>>[
                  for (var k = 0; k < attachedImages.length; k++)
                    {
                      'inlineData': {
                        'displayName': attachedImages[k].displayName,
                        'mimeType': attachedImages[k].mime,
                        'data': base64Encode(attachedImages[k].bytes),
                      },
                    },
                ],
            };
            contents.add({
              'role': 'user',
              'parts': [
                {'functionResponse': functionResponse},
              ],
            });
          }
          continue;
        }
        // Convert replayed assistant tool_calls to Gemini functionCall parts.
        if (role0 == 'assistant' && msg['tool_calls'] is List) {
          final toolCalls = msg['tool_calls'] as List;
          final parts = <Map<String, dynamic>>[];
          final text = (msg['content'] ?? '').toString();
          if (text.trim().isNotEmpty && text.trim() != '\n\n') {
            parts.add({'text': text});
          }
          final thoughtSigs = msg['gemini_thought_sigs'];
          for (final tc in toolCalls.whereType<Map>()) {
            final part = _googleFunctionCallPartFromToolCall(tc);
            if (part != null) {
              // P0-3: re-attach the per-call thought signature carried via
              // `assistantExtras`.
              final callId = (tc['id'] ?? '').toString();
              if (thoughtSigs is Map && thoughtSigs[callId] is Map) {
                final sig = (thoughtSigs[callId] as Map)
                    .cast<String, dynamic>();
                final key = (sig['key'] ?? '').toString();
                if (key.isNotEmpty && sig.containsKey('value')) {
                  part[key] = sig['value'];
                }
              }
              parts.add(part);
            }
          }
          if (_persistGeminiThoughtSigs) {
            _ensureGeminiFunctionCallThoughtSig(parts);
          }
          if (parts.isNotEmpty) {
            contents.add({'role': 'model', 'parts': parts});
          }
          continue;
        }
        if (role0 == 'system') {
          // Gemini has no system role in `contents`; keep injected system
          // blocks as plain text so prompt content can never be interpreted
          // as an inline image marker.
          final systemText = (msg['content'] ?? '').toString();
          if (systemText.isNotEmpty) {
            contents.add({
              'role': 'user',
              'parts': [
                {'text': systemText},
              ],
            });
          }
          continue;
        }
        final role = role0 == 'assistant' ? 'model' : 'user';
        final isLast = i == messages.length - 1;
        final meta = _signatureMetaForProvider(
          _extractGeminiThoughtMeta((msg['content'] ?? '').toString()),
          config: config,
          targetScope: geminiScope,
          message: msg,
        );
        final raw = meta.cleanedText;
        final parts = await _buildGeminiContentParts(
          msg: msg,
          raw: raw,
          role: role,
          isLast: isLast,
          messageIndex: i,
          visionPlan: visionPlan,
          userImagePaths: userImagePaths,
        );
        // YouTube URL ingestion as file_data parts (Gemini official API);
        // only on the last user message of this request.
        if (role == 'user' && isLast && enableYoutube) {
          parts.addAll(
            _geminiYouTubeFileDataParts(
              _extractYouTubeUrls(raw),
              vertexAI: isVertex,
            ),
          );
        }
        if (role == 'model') {
          _applyGeminiThoughtSignatures(
            meta,
            parts,
            attachDummyWhenMissing: _persistGeminiThoughtSigs,
          );
        }
        contents.add({'role': role, 'parts': parts});
      }

      // Map OpenAI-style tools to Gemini functionDeclarations (MCP)
      List<Map<String, dynamic>>? geminiTools;
      if (tools != null && tools.isNotEmpty) {
        final decls = <Map<String, dynamic>>[];
        for (final t in tools) {
          final fn = (t['function'] as Map<String, dynamic>?);
          if (fn == null) continue;
          final name = (fn['name'] ?? '').toString();
          if (name.isEmpty) continue;
          final desc = (fn['description'] ?? '').toString();
          final params = (fn['parameters'] as Map?)?.cast<String, dynamic>();
          final d = <String, dynamic>{
            'name': name,
            if (desc.isNotEmpty) 'description': desc,
          };
          if (params != null) {
            d['parameters'] = _cleanSchemaForGemini(params, vertexAI: isVertex);
          }
          decls.add(d);
        }
        if (decls.isNotEmpty) {
          geminiTools = [
            {'function_declarations': decls},
          ];
        }
      }

      final headers = <String, String>{'Content-Type': 'application/json'};
      if (isVertex) {
        final token = await GoogleServiceAccountAuth.getAccessTokenFromJson(
          config.serviceAccountJson ?? '',
        );
        headers['Authorization'] = 'Bearer $token';
      } else {
        final apiKey = _effectiveApiKey(config);
        if (apiKey.isNotEmpty) {
          headers['x-goog-api-key'] = apiKey;
        }
      }

      final geminiToolsRequest = _buildGeminiToolsRequest(
        modelId: upstreamModelId,
        builtIns: builtIns,
        webFetchEnabled: webFetchEnabled,
        geminiTools: geminiTools,
        vertexAI: isVertex,
      );
      final toolsArr = geminiToolsRequest.tools;

      Map<String, dynamic> baseBody = {
        'contents': contents,
        if (temperature != null) 'temperature': temperature,
        if (topP != null) 'topP': topP,
        if (maxTokens != null)
          'generationConfig': {'maxOutputTokens': maxTokens},
        if (toolsArr.isNotEmpty) 'tools': toolsArr,
        if (geminiToolsRequest.toolConfig != null)
          'toolConfig': geminiToolsRequest.toolConfig,
      };
      // Non-streaming generateContent must carry the same image options as the
      // streaming builder (title/answer-review calls and `stream: false`).
      final nonStreamWantsImage = _effectiveModelInfo(
        config,
        modelId,
      ).output.contains(Modality.image);
      final nonStreamImageOptions = _geminiImageGenOptions(
        config,
        modelId,
        upstreamModelId,
        wantsImageOutput: nonStreamWantsImage,
        isVertex: isVertex,
        imageAspectRatio: imageAspectRatio,
      );
      if (nonStreamImageOptions != null) {
        final existing =
            (baseBody['generationConfig'] as Map?)?.cast<String, dynamic>() ??
            const <String, dynamic>{};
        baseBody['generationConfig'] = <String, dynamic>{
          ...existing,
          ...nonStreamImageOptions,
        };
      }
      final extraG = _customBody(config, modelId);
      if (extraG.isNotEmpty) baseBody.addAll(extraG);
      if (extraBody != null && extraBody.isNotEmpty) {
        extraBody.forEach((k, v) {
          baseBody[k] = (v is String) ? _parseOverrideValue(v) : v;
        });
      }

      TokenUsage? totalUsage;
      List<Map<String, dynamic>> currentContents =
          List<Map<String, dynamic>>.from(contents);
      {
        final req = http.Request('POST', Uri.parse(url));
        req.headers.addAll(headers);
        final body = Map<String, dynamic>.from(baseBody);
        body['contents'] = currentContents;
        final bodyBytes = ApiRequestEncoding.encodeJsonBody(body);
        req.bodyBytes = bodyBytes;
        // NB3 can take minutes; the other families keep the existing behaviour.
        final nonStreamImageTimeout =
            nonStreamWantsImage &&
                GeminiImageGeneration.familyOf(upstreamModelId) ==
                    GeminiImageFamily.nanoBanana3
            ? GeminiImageGeneration.nanoBanana3Timeout
            : null;
        final resp = nonStreamImageTimeout == null
            ? await client.send(req)
            : await client.send(req).timeout(nonStreamImageTimeout);
        if (resp.statusCode < 200 || resp.statusCode >= 300) {
          final errorBody = await resp.stream.bytesToString();
          _logFailedRequestSummary(
            debugRequestId: debugRequestId,
            label: 'gemini generateContent',
            statusCode: resp.statusCode,
            bodyBytes: bodyBytes.length,
            target: visionTarget,
            profile: visionImageProfile,
            visionPlan: visionPlan,
            imagePlan: imagePlan,
          );
          throw ApiHttpException(
            resp.statusCode,
            errorBody,
            headers: resp.headers,
          );
        }
        final txt = nonStreamImageTimeout == null
            ? await resp.stream.bytesToString()
            : await resp.stream.bytesToString().timeout(nonStreamImageTimeout);
        final obj = jsonDecode(txt) as Map<String, dynamic>;
        _throwIfGeminiPromptBlocked(obj);
        try {
          final u = (obj['usageMetadata'] as Map?)?.cast<String, dynamic>();
          if (u != null) {
            final round = _parseUsage(
              config: config,
              modelId: modelId,
              rawUsage: u,
              wire: UsageWire.gemini,
              upstreamModelId: upstreamModelId,
            );
            if (round != null) {
              totalUsage = (totalUsage ?? const TokenUsage()).accumulate(round);
            }
          }
        } catch (_) {}
        final candidates = (obj['candidates'] as List?) ?? const <dynamic>[];
        if (candidates.isEmpty) {
          yield ChatStreamChunk(
            content: '',
            isDone: true,
            totalTokens: totalUsage?.totalTokens ?? 0,
            usage: totalUsage,
          );
          return;
        }
        final cand = (candidates.first as Map).cast<String, dynamic>();
        _throwIfGeminiCandidateFailed(cand);
        final parts = (cand['content']?['parts'] as List?) ?? const <dynamic>[];
        final fc = parts.firstWhere(
          (e) => (e is Map) && e.containsKey('functionCall'),
          orElse: () => null,
        );
        if (fc is Map && fc['functionCall'] is Map) {
          final call = (fc['functionCall'] as Map).cast<String, dynamic>();
          final name = (call['name'] ?? '').toString();
          final parsedArgs = _decodeToolArguments(call['args'], name);
          final args = parsedArgs.arguments;
          // Prefer the API-provided functionCall id: the follow-up replays
          // the response `parts` verbatim, so the vendor id keeps it
          // byte-identical.
          final vendorCallId = (call['id'] ?? '').toString().trim();
          final callId = vendorCallId.isNotEmpty ? vendorCallId : 'fn_0';
          // Capture the raw part's thought signature (Gemini 3): the follow-up
          // replays the response `parts` verbatim, so it must carry the same
          // sig via `assistantExtras`.
          String? sigKey;
          dynamic sigVal;
          if (fc.containsKey('thoughtSignature')) {
            sigKey = 'thoughtSignature';
            sigVal = fc['thoughtSignature'];
          } else if (fc.containsKey('thought_signature')) {
            sigKey = 'thought_signature';
            sigVal = fc['thought_signature'];
          }
          yield ChatStreamChunk(
            content: '',
            isDone: false,
            totalTokens: totalUsage?.totalTokens ?? 0,
            usage: totalUsage,
            toolCalls: [
              ToolCallInfo(
                id: callId,
                name: name,
                arguments: args,
                argumentsError: parsedArgs.error,
              ),
            ],
            assistantExtras: sigKey == null
                ? null
                : <String, dynamic>{
                    'gemini_thought_sigs': <String, dynamic>{
                      callId: <String, dynamic>{'key': sigKey, 'value': sigVal},
                    },
                  },
          );
          // Single round: surface the tool calls and stop. A non-streaming
          // generateContent response is by definition a complete turn — sync
          // the L1 silent-interruption detector so the cancelled round is
          // never re-requested. The agent-loop kernel executes the tools.
          if (flags != null) {
            flags.finishReason ??= 'STOP';
            flags.hasUsage = flags.hasUsage || totalUsage != null;
          }
          return;
        }
        final buf = StringBuffer();
        for (final p in parts) {
          if (p is Map && p['text'] is String) buf.write(p['text']);
        }
        var contentStr = buf.toString();
        if (_persistGeminiThoughtSigs) {
          final metaComment = _collectThoughtSigCommentFromParts(
            parts,
            providerScope: geminiScope,
          );
          if (metaComment.isNotEmpty) contentStr += metaComment;
        }
        yield ChatStreamChunk(
          content: contentStr,
          isDone: true,
          totalTokens: totalUsage?.totalTokens ?? 0,
          usage: totalUsage,
        );
        return;
      }
    }

    // Implement SSE streaming via :streamGenerateContent with alt=sse
    final uri = Uri.parse(
      resolveProviderRequestUrl(
        baseUrl: config.baseUrl,
        providerType: 'google',
        modelId: modelId,
        vertexAI: config.vertexAI == true,
        location: config.location,
        projectId: config.projectId,
        isStream: true,
      ).url,
    );
    final isVertex = config.vertexAI == true;

    // Convert messages to Google contents format
    final contents = <Map<String, dynamic>>[];
    for (int i = 0; i < messages.length; i++) {
      final msg = messages[i];
      final role0 = (msg['role'] ?? 'user').toString();
      // Convert replayed OpenAI-format tool messages to Gemini functionResponse.
      if (role0 == 'tool') {
        final name = (msg['name'] ?? '').toString();
        final content = (msg['content'] ?? '').toString();
        final toolCallId = (msg['tool_call_id'] ?? '').toString();
        if (name.isNotEmpty) {
          Map<String, dynamic> response;
          try {
            response = (jsonDecode(content) as Map).cast<String, dynamic>();
          } catch (_) {
            response = {'result': content};
          }
          final resolution = imagePlan?.byMessageIndex[i];
          final attachedImages =
              resolution?.images ?? const <ToolImagePayload>[];
          final hasImages = attachedImages.isNotEmpty;
          final cleanText = resolution?.cleanText ?? content;
          final functionResponse = <String, dynamic>{
            'name': name,
            if (gemini3 && hasImages && toolCallId.isNotEmpty) 'id': toolCallId,
            'response': hasImages
                ? _geminiResponseWithImages(cleanText)
                : response,
            if (hasImages)
              'parts': <Map<String, dynamic>>[
                for (var k = 0; k < attachedImages.length; k++)
                  {
                    'inlineData': {
                      'displayName': attachedImages[k].displayName,
                      'mimeType': attachedImages[k].mime,
                      'data': base64Encode(attachedImages[k].bytes),
                    },
                  },
              ],
          };
          contents.add({
            'role': 'user',
            'parts': [
              {'functionResponse': functionResponse},
            ],
          });
        }
        continue;
      }
      // Convert replayed assistant tool_calls to Gemini functionCall parts.
      if (role0 == 'assistant' && msg['tool_calls'] is List) {
        final toolCalls = msg['tool_calls'] as List;
        final parts = <Map<String, dynamic>>[];
        final text = (msg['content'] ?? '').toString();
        if (text.trim().isNotEmpty && text.trim() != '\n\n') {
          parts.add({'text': text});
        }
        final thoughtSigs = msg['gemini_thought_sigs'];
        for (final tc in toolCalls.whereType<Map>()) {
          final part = _googleFunctionCallPartFromToolCall(tc);
          if (part != null) {
            // P0-3: re-attach the per-call thought signature carried via
            // `assistantExtras`, matching the legacy loop's
            // `part[thoughtSigKey] = thoughtSigVal`.
            final callId = (tc['id'] ?? '').toString();
            if (thoughtSigs is Map && thoughtSigs[callId] is Map) {
              final sig = (thoughtSigs[callId] as Map).cast<String, dynamic>();
              final key = (sig['key'] ?? '').toString();
              if (key.isNotEmpty && sig.containsKey('value')) {
                part[key] = sig['value'];
              }
            }
            parts.add(part);
          }
        }
        if (_persistGeminiThoughtSigs) {
          _ensureGeminiFunctionCallThoughtSig(parts);
        }
        if (parts.isNotEmpty) {
          contents.add({'role': 'model', 'parts': parts});
        }
        continue;
      }
      if (role0 == 'system') {
        // Gemini has no system role in `contents`; keep injected system
        // blocks as plain text so prompt content can never be interpreted
        // as an inline image marker.
        final systemText = (msg['content'] ?? '').toString();
        if (systemText.isNotEmpty) {
          contents.add({
            'role': 'user',
            'parts': [
              {'text': systemText},
            ],
          });
        }
        continue;
      }
      final role = role0 == 'assistant' ? 'model' : 'user';
      final isLast = i == messages.length - 1;
      final meta = _signatureMetaForProvider(
        _extractGeminiThoughtMeta((msg['content'] ?? '').toString()),
        config: config,
        targetScope: geminiScope,
        message: msg,
      );
      final raw = meta.cleanedText;
      final parts = await _buildGeminiContentParts(
        msg: msg,
        raw: raw,
        role: role,
        isLast: isLast,
        messageIndex: i,
        visionPlan: visionPlan,
        userImagePaths: userImagePaths,
      );
      // YouTube URL ingestion as file_data parts (Gemini official API);
      // only on the last user message of this request.
      if (role == 'user' && isLast && enableYoutube) {
        parts.addAll(
          _geminiYouTubeFileDataParts(
            _extractYouTubeUrls(raw),
            vertexAI: isVertex,
          ),
        );
      }
      if (role == 'model') {
        _applyGeminiThoughtSignatures(
          meta,
          parts,
          attachDummyWhenMissing: _persistGeminiThoughtSigs,
        );
      }
      contents.add({'role': role, 'parts': parts});
    }

    // Effective model features (includes user overrides)
    final effective = _effectiveModelInfo(config, modelId);
    final isReasoning = effective.abilities.contains(ModelAbility.reasoning);
    final wantsImageOutput = effective.output.contains(Modality.image);
    bool _expectImage = wantsImageOutput;
    bool _receivedImage = false;

    // Map OpenAI-style tools to Gemini functionDeclarations (MCP)
    List<Map<String, dynamic>>? geminiTools;
    if (tools != null && tools.isNotEmpty) {
      final decls = <Map<String, dynamic>>[];
      for (final t in tools) {
        final fn = (t['function'] as Map<String, dynamic>?);
        if (fn == null) continue;
        final name = (fn['name'] ?? '').toString();
        if (name.isEmpty) continue;
        final desc = (fn['description'] ?? '').toString();
        final params = (fn['parameters'] as Map?)?.cast<String, dynamic>();
        final d = <String, dynamic>{
          'name': name,
          if (desc.isNotEmpty) 'description': desc,
        };
        if (params != null) {
          // Google Gemini requires strict JSON Schema compliance
          // Fix array properties that are missing 'items' field
          final cleanedParams = _cleanSchemaForGemini(
            params,
            vertexAI: isVertex,
          );
          d['parameters'] = cleanedParams;
        }
        decls.add(d);
      }
      if (decls.isNotEmpty) {
        geminiTools = [
          {'function_declarations': decls},
        ];
      }
    }
    final geminiToolsRequest = _buildGeminiToolsRequest(
      modelId: upstreamModelId,
      builtIns: builtIns,
      webFetchEnabled: webFetchEnabled,
      geminiTools: geminiTools,
      vertexAI: isVertex,
    );
    final toolsArr = geminiToolsRequest.tools;

    // Maintain a rolling conversation for multi-round tool calls
    List<Map<String, dynamic>> convo = List<Map<String, dynamic>>.from(
      contents,
    );
    final String? geminiReasoningWire = reasoningWireForCall(config, modelId);
    TokenUsage? usage;
    int totalTokens = 0;

    // Accumulate built-in search citations across stream rounds
    final List<Map<String, dynamic>> _builtinCitations =
        <Map<String, dynamic>>[];
    // Gemini url_context retrieval metadata (separate from search citations).
    final List<Map<String, dynamic>> _urlContextCitations =
        <Map<String, dynamic>>[];

    List<Map<String, dynamic>> _parseCitations(dynamic gm) {
      final out = <Map<String, dynamic>>[];
      if (gm is! Map) return out;
      final chunks = gm['groundingChunks'] as List? ?? const <dynamic>[];
      int idx = 1;
      final seen = <String>{};
      for (final ch in chunks) {
        if (ch is! Map) continue;
        final web =
            ch['web'] as Map? ?? ch['webSite'] as Map? ?? ch['webPage'] as Map?;
        if (web is! Map) continue;
        final uri = (web['uri'] ?? web['url'] ?? '').toString();
        if (uri.isEmpty) continue;
        // Deduplicate by uri
        if (seen.contains(uri)) continue;
        seen.add(uri);
        final title = (web['title'] ?? web['name'] ?? uri).toString();
        final id = 'c${idx.toString().padLeft(2, '0')}';
        out.add({'id': id, 'index': idx, 'title': title, 'url': uri});
        idx++;
      }
      return out;
    }

    // Single round: one streamGenerateContent request per call. The agent-loop
    // kernel executes any surfaced function calls and composes the follow-up.
    {
      final gen = <String, dynamic>{
        if (temperature != null) 'temperature': temperature,
        if (topP != null) 'topP': topP,
        if (maxTokens != null) 'maxOutputTokens': maxTokens,
        // Enable IMAGE+TEXT output modalities when model is configured to output images
        if (wantsImageOutput) 'responseModalities': ['TEXT', 'IMAGE'],
      };
      // Verified Nano Banana families get the generationConfig knobs they
      // actually support. Model overrides win; unsupported explicit values
      // fail loudly instead of being dropped.
      final geminiImageFamily = GeminiImageGeneration.familyOf(upstreamModelId);
      final geminiImageOptions = _geminiImageGenOptions(
        config,
        modelId,
        upstreamModelId,
        wantsImageOutput: wantsImageOutput,
        isVertex: isVertex,
        imageAspectRatio: imageAspectRatio,
      );
      if (geminiImageOptions != null) gen.addAll(geminiImageOptions);
      final geminiImageModel =
          wantsImageOutput && geminiImageFamily != GeminiImageFamily.unknown;
      final geminiThinkingConfig = isReasoning
          ? resolveGeminiThinkingConfig(
              wire: geminiReasoningWire,
              modelId: modelId,
              isReasoning: isReasoning,
              thinkingBudget: thinkingBudget,
            )
          : null;
      if (geminiThinkingConfig != null) {
        gen['thinkingConfig'] = geminiThinkingConfig;
      }
      final body = <String, dynamic>{
        'contents': convo,
        if (gen.isNotEmpty) 'generationConfig': gen,
        if (toolsArr.isNotEmpty) 'tools': toolsArr,
        if (geminiToolsRequest.toolConfig != null)
          'toolConfig': geminiToolsRequest.toolConfig,
      };

      final request = http.Request('POST', uri);
      final headers = <String, String>{
        'Content-Type': 'application/json',
        'Accept': 'text/event-stream',
      };
      if (config.vertexAI == true) {
        final token = await _maybeVertexAccessToken(config);
        if (token != null && token.isNotEmpty) {
          headers['Authorization'] = 'Bearer $token';
        }
        final proj = (config.projectId ?? '').trim();
        if (proj.isNotEmpty) headers['X-Goog-User-Project'] = proj;
      } else {
        final apiKey = _effectiveApiKey(config);
        if (apiKey.isNotEmpty) {
          headers['x-goog-api-key'] = apiKey;
        }
      }
      headers.addAll(_customHeaders(config, modelId));
      if (extraHeaders != null && extraHeaders.isNotEmpty) {
        headers.addAll(extraHeaders);
      }
      request.headers.addAll(headers);
      final extra = _customBody(config, modelId);
      if (extra.isNotEmpty) (body as Map<String, dynamic>).addAll(extra);
      if (extraBody != null && extraBody.isNotEmpty) {
        extraBody.forEach((k, v) {
          (body as Map<String, dynamic>)[k] = (v is String)
              ? _parseOverrideValue(v)
              : v;
        });
      }
      final bodyBytes = ApiRequestEncoding.encodeJsonBody(body);
      request.bodyBytes = bodyBytes;

      // NB3 can take minutes; the other families keep the existing behaviour.
      final imageRequestTimeout =
          geminiImageModel && geminiImageFamily == GeminiImageFamily.nanoBanana3
          ? GeminiImageGeneration.nanoBanana3Timeout
          : null;
      final resp = imageRequestTimeout == null
          ? await client.send(request)
          : await client.send(request).timeout(imageRequestTimeout);
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        final errorBody = await resp.stream.bytesToString();
        _logFailedRequestSummary(
          debugRequestId: debugRequestId,
          label: 'gemini streamGenerateContent',
          statusCode: resp.statusCode,
          bodyBytes: bodyBytes.length,
          target: visionTarget,
          profile: visionImageProfile,
          visionPlan: visionPlan,
          imagePlan: imagePlan,
        );
        throw ApiHttpException(
          resp.statusCode,
          errorBody,
          headers: resp.headers,
        );
      }

      // Keep the NB3 budget alive for the streamed body as well (idle timeout:
      // the timer resets on every SSE event).
      final imageStream = imageRequestTimeout == null
          ? resp.stream
          : resp.stream.timeout(imageRequestTimeout);
      final sse = imageStream.transform(utf8.decoder);
      String buffer = '';
      // True when this round surfaced a function call: the round then ends
      // WITHOUT a trailing isDone chunk (the kernel / driver synthesizes the
      // terminal chunk), matching the other providers' single-round contract.
      bool toolCallsSurfaced = false;

      // Track thought signature across chunks (Gemini 3 requirement)
      String? persistentThoughtSigKey;
      dynamic persistentThoughtSigVal;
      // Capture thought signatures for history (Gemini 3 image/editing)
      String? responseTextThoughtSigKey;
      dynamic responseTextThoughtSigVal;
      final List<Map<String, dynamic>> responseImageThoughtSigs =
          <Map<String, dynamic>>[];

      // Track a streaming inline image; buffer chunks and emit only the latest frame once finished
      String _imageMime = 'image/png';
      String _pendingImageData = '';
      String _pendingImageTrailingText = '';
      bool _bufferingInlineImage = false;

      bool _looksLikeImageStart(String data) {
        const prefixes = <String>[
          '/9j/', // jpeg
          'iVBOR', // png
          'R0lGOD', // gif
          'UklGR', // webp
          'Qk', // bmp variants
          'SUkq', // tiff
        ];
        for (final p in prefixes) {
          if (data.startsWith(p)) return true;
        }
        return false;
      }

      Future<String> _sanitizeTextIfNeeded(String input) async {
        if (input.isEmpty) return input;
        if (input.contains('data:image') && input.contains('base64,')) {
          try {
            return await MarkdownMediaSanitizer.replaceInlineBase64Images(
              input,
            );
          } catch (_) {
            return input;
          }
        }
        return input;
      }

      void _bufferInlineImageChunk(String mime, String data) {
        _imageMime = mime.isNotEmpty ? mime : 'image/png';
        final hasExisting = _pendingImageData.isNotEmpty;
        // Gemini image-preview streams often send full preview frames instead of deltas.
        // If the previous chunk already looks complete (padding) or a new frame header appears, replace it.
        final prevLooksComplete =
            hasExisting && _pendingImageData.endsWith('=');
        final newFrame = hasExisting && _looksLikeImageStart(data);
        if (prevLooksComplete || newFrame) {
          _pendingImageData = data;
        } else {
          _pendingImageData += data;
        }
        _bufferingInlineImage = true;
        _receivedImage = true;
      }

      Future<String> _takeBufferedImageMarkdown() async {
        if (!_bufferingInlineImage || _pendingImageData.isEmpty) return '';
        final trailing = _pendingImageTrailingText;
        final path = await _saveInlineImageToFile(
          _imageMime,
          _pendingImageData,
        );
        _bufferingInlineImage = false;
        _pendingImageData = '';
        _pendingImageTrailingText = '';
        if (path == null || path.isEmpty) {
          // The stream must say why the image is missing instead of dropping it
          // silently; the trailing text (if any) belongs after the notice.
          return '\n\n[image omitted: could not be saved]'
              '${trailing.isEmpty ? '' : trailing}';
        }
        final sb = StringBuffer()
          ..write('\n\n![image](')
          ..write(path)
          ..write(')');
        if (trailing.isNotEmpty) {
          sb.write(trailing);
        }
        return sb.toString();
      }

      await for (final chunk in sse) {
        buffer += chunk;
        final lines = buffer.split('\n');
        buffer = lines.last; // keep incomplete line

        for (int i = 0; i < lines.length - 1; i++) {
          final line = lines[i].trim();
          if (line.isEmpty) continue;
          if (!line.startsWith('data:')) continue;
          final data = line.substring(5).trim(); // after 'data:'
          if (data.isEmpty) continue;
          try {
            final obj = jsonDecode(data) as Map<String, dynamic>;
            _throwIfGeminiPromptBlocked(obj);
            final um = obj['usageMetadata'];
            if (um is Map) {
              final parsed = _parseUsage(
                config: config,
                modelId: modelId,
                rawUsage: um,
                wire: UsageWire.gemini,
                upstreamModelId: upstreamModelId,
              );
              if (parsed != null) {
                usage = (usage ?? const TokenUsage()).merge(parsed);
                totalTokens = usage!.totalTokens;
              }
            }

            final candidates = obj['candidates'];
            if (candidates is List && candidates.isNotEmpty) {
              String textDelta = '';
              String reasoningDelta = '';
              String? finishReason; // detect stream completion from server
              for (final cand in candidates) {
                if (cand is! Map) continue;
                _throwIfGeminiCandidateFailed(cand);
                final content = cand['content'];
                if (content is! Map) continue;
                final parts = content['parts'];
                if (parts is! List) continue;
                for (final p in parts) {
                  if (p is! Map) continue;
                  String? partThoughtSigKey;
                  dynamic partThoughtSigVal;
                  if (p.containsKey('thoughtSignature')) {
                    partThoughtSigKey = 'thoughtSignature';
                    partThoughtSigVal = p['thoughtSignature'];
                  } else if (p.containsKey('thought_signature')) {
                    partThoughtSigKey = 'thought_signature';
                    partThoughtSigVal = p['thought_signature'];
                  }
                  final t = (p['text'] ?? '') as String? ?? '';
                  final thought = p['thought'] as bool? ?? false;

                  // Check for thought signature in this part and update persistence
                  if (partThoughtSigKey != null) {
                    persistentThoughtSigKey = partThoughtSigKey;
                    persistentThoughtSigVal = partThoughtSigVal;
                  }

                  // Capture thought signature for text part (Gemini 3 image/editing)
                  if (_persistGeminiThoughtSigs &&
                      !thought &&
                      partThoughtSigKey != null &&
                      partThoughtSigVal != null) {
                    if (t.isNotEmpty && responseTextThoughtSigKey == null) {
                      responseTextThoughtSigKey = partThoughtSigKey;
                      responseTextThoughtSigVal = partThoughtSigVal;
                    }
                  }

                  if (t.isNotEmpty) {
                    if (thought) {
                      reasoningDelta += t;
                    } else if (_bufferingInlineImage) {
                      _pendingImageTrailingText += t;
                    } else {
                      textDelta += t;
                    }
                  }
                  // Parse inline image data from Gemini (inlineData)
                  // Response shape: { inlineData: { mimeType: 'image/png', data: '...base64...' } }
                  final inline = (p['inlineData'] ?? p['inline_data']);
                  if (inline is Map) {
                    final mime =
                        (inline['mimeType'] ??
                                inline['mime_type'] ??
                                'image/png')
                            .toString();
                    final data = (inline['data'] ?? '').toString();
                    if (data.isNotEmpty) {
                      if (_persistGeminiThoughtSigs &&
                          partThoughtSigKey != null &&
                          partThoughtSigVal != null) {
                        final exists = responseImageThoughtSigs.any(
                          (e) =>
                              e['k'] == partThoughtSigKey &&
                              e['v'] == partThoughtSigVal,
                        );
                        if (!exists) {
                          responseImageThoughtSigs.add({
                            'k': partThoughtSigKey,
                            'v': partThoughtSigVal,
                          });
                        }
                      }
                      _bufferInlineImageChunk(mime, data);
                    }
                  }
                  // Parse fileData: { fileUri: 'https://...', mimeType: 'image/png' }
                  final fileData = (p['fileData'] ?? p['file_data']);
                  if (fileData is Map) {
                    final mime =
                        (fileData['mimeType'] ??
                                fileData['mime_type'] ??
                                'image/png')
                            .toString();
                    final uri =
                        (fileData['fileUri'] ??
                                fileData['file_uri'] ??
                                fileData['uri'] ??
                                '')
                            .toString();
                    if (uri.startsWith('http')) {
                      try {
                        final b64 = await _downloadRemoteAsBase64(
                          client,
                          config,
                          uri,
                        );
                        if (_persistGeminiThoughtSigs &&
                            partThoughtSigKey != null &&
                            partThoughtSigVal != null) {
                          final exists = responseImageThoughtSigs.any(
                            (e) =>
                                e['k'] == partThoughtSigKey &&
                                e['v'] == partThoughtSigVal,
                          );
                          if (!exists) {
                            responseImageThoughtSigs.add({
                              'k': partThoughtSigKey,
                              'v': partThoughtSigVal,
                            });
                          }
                        }
                        _bufferInlineImageChunk(mime, b64);
                      } catch (_) {}
                    }
                  }
                  final fc = p['functionCall'];
                  if (fc is Map) {
                    final name = (fc['name'] ?? '').toString();
                    final parsedArgs = _decodeToolArguments(fc['args'], name);
                    final args = parsedArgs.arguments;
                    // Prefer the API-provided functionCall id so multi-round
                    // tool loops stay stable; fall back to a synthetic id.
                    final vendorCallId = (fc['id'] ?? '').toString().trim();
                    final id = vendorCallId.isNotEmpty
                        ? vendorCallId
                        : 'call_${DateTime.now().microsecondsSinceEpoch}';

                    // Capture thought signature (Gemini 3 Pro requirement)
                    // Preserve exact key/value as received
                    String? thoughtSigKey;
                    dynamic thoughtSigVal;
                    if (p.containsKey('thoughtSignature')) {
                      thoughtSigKey = 'thoughtSignature';
                      thoughtSigVal = p['thoughtSignature'];
                    } else if (p.containsKey('thought_signature')) {
                      thoughtSigKey = 'thought_signature';
                      thoughtSigVal = p['thought_signature'];
                    }

                    // Fallback to persistent signature if not found in this part
                    if (thoughtSigKey == null &&
                        persistentThoughtSigKey != null) {
                      thoughtSigKey = persistentThoughtSigKey;
                      thoughtSigVal = persistentThoughtSigVal;
                    }

                    // Emit placeholder immediately
                    yield ChatStreamChunk(
                      content: '',
                      isDone: false,
                      totalTokens: totalTokens,
                      usage: usage,
                      toolCalls: [
                        ToolCallInfo(
                          id: id,
                          name: name,
                          arguments: args,
                          argumentsError: parsedArgs.error,
                        ),
                      ],
                      // P0-3: carry the per-call thought signature (Gemini 3)
                      // so the kernel can echo it on the follow-up
                      // functionCall part.
                      assistantExtras: thoughtSigKey == null
                          ? null
                          : <String, dynamic>{
                              'gemini_thought_sigs': <String, dynamic>{
                                id: <String, dynamic>{
                                  'key': thoughtSigKey,
                                  'value': thoughtSigVal,
                                },
                              },
                            },
                    );
                    // Single-round: the call was surfaced above; the kernel
                    // executes it and composes the functionResponse turn.
                    toolCallsSurfaced = true;
                  }
                }
                // Capture explicit finish reason if present
                final fr = cand['finishReason'];
                if (fr is String && fr.isNotEmpty) {
                  finishReason = fr;
                  flags?.finishReason = fr;
                }

                // Parse grounding metadata for citations if present
                final gm =
                    cand['groundingMetadata'] ?? obj['groundingMetadata'];
                final cite = _parseCitations(gm);
                if (cite.isNotEmpty) {
                  // merge unique by url
                  final existingUrls = _builtinCitations
                      .map((e) => e['url']?.toString() ?? '')
                      .toSet();
                  for (final it in cite) {
                    final u = it['url']?.toString() ?? '';
                    if (u.isEmpty || existingUrls.contains(u)) continue;
                    _builtinCitations.add(it);
                    existingUrls.add(u);
                  }
                  // emit a tool result chunk so UI can render citations card
                  final payload = jsonEncode({'items': _builtinCitations});
                  yield ChatStreamChunk(
                    content: '',
                    isDone: false,
                    totalTokens: totalTokens,
                    usage: usage,
                    toolResults: [
                      ToolResultInfo(
                        id: 'builtin_search',
                        name: 'builtin_search',
                        arguments: const <String, dynamic>{},
                        content: payload,
                      ),
                    ],
                  );
                }

                // Gemini url_context metadata: keep successes and failures
                // (a failed retrieval is useful feedback, not noise).
                final ucm =
                    cand['urlContextMetadata'] ?? cand['url_context_metadata'];
                if (ucm is Map) {
                  final entries = ucm['urlMetadata'] ?? ucm['url_metadata'];
                  if (entries is List) {
                    final existingUrls = _urlContextCitations
                        .map((e) => e['url']?.toString() ?? '')
                        .toSet();
                    var added = false;
                    for (final entry in entries) {
                      if (entry is! Map) continue;
                      final url =
                          (entry['retrievedUrl'] ??
                                  entry['retrieved_url'] ??
                                  '')
                              .toString()
                              .trim();
                      if (url.isEmpty || !existingUrls.add(url)) continue;
                      _urlContextCitations.add({
                        'url': url,
                        'status':
                            (entry['urlRetrievalStatus'] ??
                                    entry['url_retrieval_status'] ??
                                    '')
                                .toString(),
                      });
                      added = true;
                    }
                    if (added) {
                      final payload = _urlContextCitations
                          .map(
                            (item) =>
                                'URL: ${item['url'] ?? ''}\n'
                                'Status: ${item['status'] ?? ''}',
                          )
                          .join('\n\n');
                      yield ChatStreamChunk(
                        content: '',
                        isDone: false,
                        totalTokens: totalTokens,
                        usage: usage,
                        toolResults: [
                          ToolResultInfo(
                            id: 'builtin_web_fetch',
                            name: 'web_fetch',
                            arguments: const <String, dynamic>{},
                            content: payload,
                          ),
                        ],
                      );
                    }
                  }
                }
              }

              // When finishing, emit any buffered inline image (and trailing text) in one batch to avoid partial base64 during streaming.
              if (finishReason != null) {
                final pendingImage = await _takeBufferedImageMarkdown();
                if (pendingImage.isNotEmpty) {
                  textDelta += pendingImage;
                }
              }

              if (reasoningDelta.isNotEmpty) {
                yield ChatStreamChunk(
                  content: '',
                  reasoning: reasoningDelta,
                  isDone: false,
                  totalTokens: totalTokens,
                  usage: usage,
                );
              }
              if (textDelta.isNotEmpty) {
                textDelta = await _sanitizeTextIfNeeded(textDelta);
                yield ChatStreamChunk(
                  content: textDelta,
                  isDone: false,
                  totalTokens: totalTokens,
                  usage: usage,
                );
              }

              // If server signaled finish, end stream immediately (unless
              // this round already surfaced tool calls — the kernel owns the
              // terminal chunk there).
              if (finishReason != null &&
                  !toolCallsSurfaced &&
                  (!_expectImage || _receivedImage)) {
                // Emit final citations if any not emitted
                if (_builtinCitations.isNotEmpty) {
                  final payload = jsonEncode({'items': _builtinCitations});
                  yield ChatStreamChunk(
                    content: '',
                    isDone: false,
                    totalTokens: totalTokens,
                    usage: usage,
                    toolResults: [
                      ToolResultInfo(
                        id: 'builtin_search',
                        name: 'builtin_search',
                        arguments: const <String, dynamic>{},
                        content: payload,
                      ),
                    ],
                  );
                }
                if (_urlContextCitations.isNotEmpty) {
                  final payload = _urlContextCitations
                      .map(
                        (item) =>
                            'URL: ${item['url'] ?? ''}\n'
                            'Status: ${item['status'] ?? ''}',
                      )
                      .join('\n\n');
                  yield ChatStreamChunk(
                    content: '',
                    isDone: false,
                    totalTokens: totalTokens,
                    usage: usage,
                    toolResults: [
                      ToolResultInfo(
                        id: 'builtin_web_fetch',
                        name: 'web_fetch',
                        arguments: const <String, dynamic>{},
                        content: payload,
                      ),
                    ],
                  );
                }
                if (_persistGeminiThoughtSigs) {
                  final metaComment = _buildGeminiThoughtSigComment(
                    textKey: responseTextThoughtSigKey,
                    textValue: responseTextThoughtSigVal,
                    imageSigs: responseImageThoughtSigs,
                    providerScope: geminiScope,
                  );
                  if (metaComment.isNotEmpty) {
                    yield ChatStreamChunk(
                      content: metaComment,
                      isDone: false,
                      totalTokens: totalTokens,
                      usage: usage,
                    );
                  }
                }
                yield ChatStreamChunk(
                  content: '',
                  isDone: true,
                  totalTokens: totalTokens,
                  usage: usage,
                );
                return;
              }
            }
          } on HttpException {
            rethrow;
          } catch (_) {
            // ignore malformed chunk
          }
        }
      }

      // Flush any buffered inline image (e.g., when stream ends without explicit finishReason)
      final pendingImage = await _takeBufferedImageMarkdown();
      if (pendingImage.isNotEmpty) {
        final sanitized = await _sanitizeTextIfNeeded(pendingImage);
        yield ChatStreamChunk(
          content: sanitized,
          isDone: false,
          totalTokens: totalTokens,
          usage: usage,
        );
      }

      if (toolCallsSurfaced) {
        // The tool calls were already surfaced as chunks above; end the round
        // without a terminal chunk (the kernel / driver synthesizes it). Sync
        // the L1 silent-interruption detector: when the vendor never sent an
        // explicit `finishReason`, the surface itself is a definitive round
        // end — never re-request the cancelled round.
        if (flags != null) {
          flags.finishReason ??= 'STOP';
          flags.hasUsage = flags.hasUsage || usage != null;
        }
        return;
      }
      // No tool calls; this round finished
      if (_persistGeminiThoughtSigs) {
        final metaComment = _buildGeminiThoughtSigComment(
          textKey: responseTextThoughtSigKey,
          textValue: responseTextThoughtSigVal,
          imageSigs: responseImageThoughtSigs,
          providerScope: geminiScope,
        );
        if (metaComment.isNotEmpty) {
          yield ChatStreamChunk(
            content: metaComment,
            isDone: false,
            totalTokens: totalTokens,
            usage: usage,
          );
        }
      }
      // Surface the usage presence to the L1 retry loop. [finishReason]
      // is synced inline at the capture site (Gemini's `fr` is declared
      // inside the per-chunk scope, not visible here).
      if (flags != null) {
        flags.hasUsage = usage != null;
      }
      yield ChatStreamChunk(
        content: '',
        isDone: true,
        totalTokens: totalTokens,
        usage: usage,
        hasUsage: usage != null,
      );
      return;
    }
  }

  static Future<String> _downloadRemoteAsBase64(
    http.Client client,
    ProviderConfig config,
    String url,
  ) async {
    final req = http.Request('GET', Uri.parse(url));
    // Add Vertex auth if enabled
    if (config.vertexAI == true) {
      try {
        final token = await _maybeVertexAccessToken(config);
        if (token != null && token.isNotEmpty) {
          req.headers['Authorization'] = 'Bearer $token';
        }
      } catch (_) {}
      final proj = (config.projectId ?? '').trim();
      if (proj.isNotEmpty) req.headers['X-Goog-User-Project'] = proj;
    }
    final resp = await client.send(req);
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      final err = await resp.stream.bytesToString();
      throw ApiHttpException(resp.statusCode, err, headers: resp.headers);
    }
    final bytes = await resp.stream.fold<List<int>>(<int>[], (acc, b) {
      acc.addAll(b);
      return acc;
    });
    return base64Encode(bytes);
  }

  // Returns OAuth token for Vertex AI when serviceAccountJson is configured; otherwise null.
  static Future<String?> _maybeVertexAccessToken(ProviderConfig cfg) async {
    if (cfg.vertexAI == true) {
      final jsonStr = (cfg.serviceAccountJson ?? '').trim();
      if (jsonStr.isEmpty) {
        // Fallback: some users may paste a temporary OAuth token into apiKey
        if (cfg.apiKey.isNotEmpty) return cfg.apiKey;
        return null;
      }
      try {
        return await GoogleServiceAccountAuth.getAccessTokenFromJson(jsonStr);
      } catch (_) {
        // On failure, do not crash streaming; let server return 401 and surface error upstream
        return null;
      }
    }
    return null;
  }

  // ============================================================================
  // OpenAI Images API (ported from kelivo upstream `providers/openai_images.dart`)
  //
  // Routes image-output models (effective output modality includes image, set in
  // the model basic-settings page) on OpenAI-compatible providers to the
  // standalone /images/generations and /images/edits endpoints instead of chat
  // completions.
  // ============================================================================

  /// Whether the model is an **image-output model** on an OpenAI-compatible
  /// provider (kind openai, including neuralwatt): effective output modality
  /// includes image (configured in the model basic-settings page; falls back to
  /// [ModelRegistry.infer]). This is the single judgment standard for
  /// "is this an image model" — used by the input-bar ratio button and the
  /// generateText/OCR/translation misuse guards. It is independent of the
  /// "Use Images API" toggle: an image-output model with the toggle off still
  /// produces images (via chat completions) and still shows the ratio button.
  static bool isOpenAIImageOutputModel(ProviderConfig cfg, String modelId) {
    if (_apiKind(cfg) != ProviderKind.openai) return false;
    return _effectiveModelInfo(cfg, modelId).output.contains(Modality.image);
  }

  /// Route decision shared by [sendMessageStream]: whether to send the request
  /// to the standalone OpenAI Images API (/images/generations + /images/edits)
  /// instead of chat completions.
  ///
  /// Image-output models (see [isOpenAIImageOutputModel]) **default to the
  /// Images API**, unless the tools-page "Use Images API" toggle (visible only
  /// for image-output models) is turned off (`useImagesApi == false`) — e.g.
  /// hybrid models or providers that serve image output through chat
  /// completions. Non-image-output models never route via the Images API (no
  /// opt-in), and non-OpenAI providers (e.g. Gemini embedded image generation)
  /// never do either.
  static bool shouldUseOpenAIImagesApi(ProviderConfig cfg, String modelId) {
    if (!isOpenAIImageOutputModel(cfg, modelId)) return false;
    final ov = _modelOverride(cfg, modelId);
    return ov['useImagesApi'] != false;
  }

  /// Whether the model supports image-to-image editing via /images/edits:
  /// effective input **and** output modality both include image (configured in
  /// the model basic-settings page; falls back to [ModelRegistry.infer]).
  ///
  /// Text-to-image-only models (e.g. dall-e-3, sensenova-u1-fast) have a
  /// text-only input, so they fail fast instead of sending an unsupported
  /// edit request. No id whitelist — the user-configured modalities are the
  /// single source of truth.
  static bool isOpenAIImageEditModel(ProviderConfig cfg, String modelId) {
    if (_apiKind(cfg) != ProviderKind.openai) return false;
    final info = _effectiveModelInfo(cfg, modelId);
    return info.input.contains(Modality.image) &&
        info.output.contains(Modality.image);
  }

  /// Whether the model is a verified Gemini image family (Nano Banana).
  ///
  /// Only Google providers qualify: an OpenAI-compatible relay serving the same
  /// id stays on the `/images` path and never receives a `generateContent`
  /// image body.
  static bool isGeminiImageModel(ProviderConfig config, String modelId) {
    if (_apiKind(config) != ProviderKind.google) return false;
    return GeminiImageGeneration.isGeminiImageId(_apiModelId(config, modelId));
  }

  /// Capability helper for the built-in `generate_image` tool: the model can
  /// produce images through the OpenAI-compatible Images API **or** is a
  /// verified Gemini image family.
  static bool isToolImageModel(ProviderConfig config, String modelId) {
    if (isGeminiImageModel(config, modelId)) return true;
    return shouldUseOpenAIImagesApi(config, modelId);
  }

  /// Capability helper for `generate_image` with source images: input **and**
  /// output include image, and either the family supports editing or the
  /// Images API is enabled.
  static bool isToolImageEditModel(ProviderConfig config, String modelId) {
    if (isGeminiImageModel(config, modelId)) {
      final family = GeminiImageGeneration.familyOf(
        _apiModelId(config, modelId),
      );
      if (!GeminiImageGeneration.capabilitiesOf(family).supportsEditing) {
        return false;
      }
      final info = _effectiveModelInfo(config, modelId);
      return info.input.contains(Modality.image) &&
          info.output.contains(Modality.image);
    }
    return isOpenAIImageEditModel(config, modelId) &&
        shouldUseOpenAIImagesApi(config, modelId);
  }

  /// Structured image generation used by the local `generate_image` tool.
  ///
  /// Reuses the verified `/images/generations`, `/images/edits` and Agnes
  /// paths instead of duplicating the request/body/size logic. Prefer
  /// [isToolImageModel] / [isToolImageEditModel] before calling so the tool can
  /// return an actionable error instead of a provider 400.
  static Future<GeneratedImagePayload> generateImageForTool(
    http.Client client,
    ProviderConfig config,
    String modelId,
    String prompt, {
    List<String> imagePaths = const <String>[],
    String? aspectRatio,
    String? imageSize,
    String? background,
    String? outputFormat,
    Map<String, dynamic>? extraBody,
    Map<String, String>? extraHeaders,
  }) async {
    final cancelToken = _imageCancelToken(client);
    if (isGeminiImageModel(config, modelId)) {
      return _generateGeminiImageForTool(
        client,
        config,
        modelId,
        prompt,
        imagePaths: imagePaths,
        aspectRatio: aspectRatio,
        imageSize: imageSize,
        background: background,
        outputFormat: outputFormat,
        extraBody: extraBody,
        extraHeaders: extraHeaders,
      );
    }
    if (imagePaths.isEmpty) {
      if (!isOpenAIImageOutputModel(config, modelId)) {
        throw const ImageToolException('image_model_not_image_output');
      }
      if (!shouldUseOpenAIImagesApi(config, modelId)) {
        throw const ImageToolException('image_api_disabled');
      }
      return _sendImageForTool(
        () => _sendOpenAIImageGeneration(
          client,
          config,
          modelId,
          prompt,
          extraBody: extraBody,
          extraHeaders: extraHeaders,
          imageAspectRatio: aspectRatio,
        ),
        config,
        modelId,
        cancelToken: cancelToken,
      );
    }

    if (!isOpenAIImageEditModel(config, modelId)) {
      throw const ImageToolException('image_to_image_not_supported');
    }
    if (!shouldUseOpenAIImagesApi(config, modelId)) {
      throw const ImageToolException('image_api_disabled');
    }
    if (imagePaths.length > 4) {
      throw const ImageToolException('invalid_arguments');
    }
    final byteSizes = <int>[];
    for (final path in imagePaths) {
      final file = File(path);
      if (!await file.exists()) {
        throw const ImageToolException('image_source_not_found');
      }
      byteSizes.add(await file.length());
    }
    if (_isAgnesHost(config)) {
      // Agnes attaches source images as Data URIs inside `extra_body.image`
      // (no multipart streaming), so its budget is stricter than the general
      // 20 MB per-file cap.
      ensureAgnesSourceLimits(byteSizes);
    }

    final refs = <_ImageRef>[
      for (final path in imagePaths) _ImageRef('path', path),
    ];
    return _sendImageForTool(
      () => _isAgnesHost(config)
          ? _sendAgnesImageEdit(
              client,
              config,
              modelId,
              prompt,
              refs,
              extraHeaders: extraHeaders,
              extraBody: extraBody,
              imageAspectRatio: aspectRatio,
            )
          : _sendOpenAIImageEdit(
              client,
              config,
              modelId,
              prompt,
              refs,
              extraHeaders: extraHeaders,
              extraBody: extraBody,
              imageAspectRatio: aspectRatio,
              cancelToken: cancelToken,
            ),
      config,
      modelId,
      cancelToken: cancelToken,
    );
  }

  /// Sends one request for the `generate_image` tool and maps provider
  /// failures onto the tool's readable codes (auth / quota / timeout).
  ///
  /// 5xx / 429 stay [ApiHttpException]: the tool already reports them as
  /// `image_generation_failed`, and the chat transport keeps deciding L1
  /// retryability there.
  static Future<GeneratedImagePayload> _sendImageForTool(
    Future<Map<String, dynamic>> Function() send,
    ProviderConfig config,
    String modelId, {
    CancelToken? cancelToken,
  }) async {
    try {
      return await _decodeToolImageResponse(
        await send(),
        config,
        modelId,
        cancelToken: cancelToken,
      );
    } on ImageToolException {
      rethrow;
    } catch (e) {
      final mapped = ImageGenerationWire.toolErrorFor(e);
      if (mapped != null) throw mapped;
      rethrow;
    }
  }

  static CancelToken? _imageCancelToken(http.Client? client) =>
      client is _CancelOnCloseClient ? client.cancelToken : null;

  static Future<T> _withImageRequestTimeout<T>(Future<T> future) async {
    try {
      return await future.timeout(ImageGenerationWire.requestTimeout);
    } on TimeoutException {
      throw const ImageToolException(
        'image_task_timeout',
        'The provider did not return the image before the request timed out.',
      );
    }
  }

  /// Gemini reference images travel as base64 inline parts, so the combined
  /// payload is bounded separately from the per-file 20 MB source cap.
  static const int _geminiReferenceTotalBytes = 40 * 1024 * 1024;

  /// Gemini `generateContent` adapter for the built-in `generate_image` tool.
  ///
  /// Source paths were already validated by `ImageToolSourcePolicy`; this layer
  /// re-bounds size/MIME because the family limits differ and the request will
  /// inline every byte.
  static Future<GeneratedImagePayload> _generateGeminiImageForTool(
    http.Client client,
    ProviderConfig config,
    String modelId,
    String prompt, {
    required List<String> imagePaths,
    String? aspectRatio,
    String? imageSize,
    String? background,
    String? outputFormat,
    Map<String, dynamic>? extraBody,
    Map<String, String>? extraHeaders,
  }) async {
    final apiModelId = _apiModelId(config, modelId);
    final family = GeminiImageGeneration.familyOf(apiModelId);
    final caps = GeminiImageGeneration.capabilitiesOf(family);
    if (imagePaths.isNotEmpty &&
        (!caps.supportsEditing || !isToolImageEditModel(config, modelId))) {
      throw const ImageToolException('image_to_image_not_supported');
    }
    if (imagePaths.length > caps.maxReferenceImages) {
      throw ImageToolException(
        'invalid_arguments',
        'The selected image model accepts at most '
            '${caps.maxReferenceImages} reference images.',
      );
    }
    final sources = <GeminiImageSource>[];
    var totalBytes = 0;
    for (final path in imagePaths) {
      final file = File(path);
      if (!await file.exists()) {
        throw const ImageToolException('image_source_not_found');
      }
      final bytes = await file.readAsBytes();
      if (bytes.length > GeneratedImageStore.maxBytes) {
        throw const ImageToolException('image_source_too_large');
      }
      final mime = detectImageMime(bytes);
      if (mime == null) {
        throw const ImageToolException('image_source_unsupported');
      }
      totalBytes += bytes.length;
      if (totalBytes > _geminiReferenceTotalBytes) {
        throw const ImageToolException(
          'image_source_too_large',
          'The combined reference images exceed 40 MB.',
        );
      }
      sources.add(GeminiImageSource(bytes: bytes, mime: mime));
    }
    final result = await GeminiImageGeneration.generate(
      client,
      config,
      modelId,
      GeminiImageRequest(
        prompt: prompt,
        images: sources,
        aspectRatio: aspectRatio,
        imageSize: imageSize,
        background: background,
        outputFormat: outputFormat,
        extraBody: extraBody,
        extraHeaders: extraHeaders,
      ),
    );
    return GeneratedImagePayload(
      bytes: result.bytes,
      mime: result.mime,
      providerModelId: result.modelName,
    );
  }

  /// Agnes data-URI limits (plan §9.7): sources travel inside the JSON body,
  /// so 4×20 MB would blow past any provider request limit.
  static const int agnesSourceMaxSingleBytes = 10 * 1024 * 1024;
  static const int agnesSourceMaxTotalBytes = 20 * 1024 * 1024;

  /// Throws `image_source_too_large` when an Agnes edit would exceed the
  /// data-URI budget. Public for tests; the tool pre-validates file sizes.
  static void ensureAgnesSourceLimits(List<int> byteSizes) {
    var total = 0;
    for (final size in byteSizes) {
      if (size > agnesSourceMaxSingleBytes) {
        throw const ImageToolException(
          'image_source_too_large',
          'A source image exceeds the 10 MB limit for this provider.',
        );
      }
      total += size;
    }
    if (total > agnesSourceMaxTotalBytes) {
      throw const ImageToolException(
        'image_source_too_large',
        'The combined source images exceed the 20 MB limit for this provider.',
      );
    }
  }

  /// Extracts the first image of an image-generation response as raw bytes.
  ///
  /// Base64 payloads decode locally; URL payloads download through the
  /// isolated [ImageResultFetcher] transport (never the provider client), so
  /// an OAuth bearer token cannot leak to a result CDN.
  static Future<GeneratedImagePayload> _decodeToolImageResponse(
    Map<String, dynamic> response,
    ProviderConfig config,
    String modelId, {
    CancelToken? cancelToken,
  }) async {
    if (cancelToken?.isCancelled == true) {
      throw const StreamCancelledException();
    }
    final parsed = ImageGenerationWire.parse(response);
    final validItems = parsed.items
        .where((item) => item.hasImage)
        .toList(growable: false);
    if (validItems.isEmpty) {
      final errors = parsed.items
          .map((item) => item.error)
          .where((error) => error.isNotEmpty)
          .toList(growable: false);
      if (errors.isNotEmpty) {
        throw ImageToolException('image_task_failed', errors.join('; '));
      }
      throw const ImageToolException('image_generation_failed');
    }
    final item = validItems.first;
    if (cancelToken?.isCancelled == true) {
      throw const StreamCancelledException();
    }
    final b64 = item.base64Data;
    if (b64 != null && b64.isNotEmpty) {
      Uint8List bytes;
      try {
        bytes = base64Decode(b64.replaceAll(RegExp(r'\s'), ''));
      } catch (_) {
        throw const ImageToolException('image_decode_failed');
      }
      if (bytes.length > GeneratedImageStore.maxOutputBytes) {
        throw const ImageToolException('image_too_large');
      }
      final validated = ImageResultFetcher.validateOutputBytes(bytes);
      if (cancelToken?.isCancelled == true) {
        throw const StreamCancelledException();
      }
      return GeneratedImagePayload(
        bytes: validated.bytes,
        mime: validated.mime,
        providerModelId: item.model,
      );
    }

    final url = item.url;
    if (url == null || url.isEmpty) {
      throw const ImageToolException('image_generation_failed');
    }
    final fetched = await ImageResultFetcher.fetch(
      url,
      cfg: config,
      sameOriginBearer: await _sameOriginDownloadBearer(config, modelId, url),
      cancelToken: cancelToken,
    );
    if (cancelToken?.isCancelled == true) {
      throw const StreamCancelledException();
    }
    return GeneratedImagePayload(
      bytes: fetched.bytes,
      mime: fetched.mime,
      providerModelId: item.model,
    );
  }

  static Uri _openAIImagesUrl(ProviderConfig config, String path) {
    final rawBase = config.baseUrl.endsWith('/')
        ? config.baseUrl.substring(0, config.baseUrl.length - 1)
        : config.baseUrl;
    return Uri.parse('$rawBase$path');
  }

  /// Whether the provider is an Agnes (agnes-ai.com) gateway.
  ///
  /// Agnes has no `/images/edits` endpoint: image-to-image goes through
  /// `/images/generations` with the input images placed in `extra_body.image`
  /// (URL or Data URI strings in the JSON body, not multipart).
  static bool _isAgnesHost(ProviderConfig cfg) {
    return cfg.baseUrl.toLowerCase().contains('agnes');
  }

  /// Convert an input image to the string form Agnes' `extra_body.image` accepts
  /// (remote URL / Data URI pass through; local files become Data URIs).
  static Future<String> _imageRefToAgnesImage(_ImageRef ref) async {
    if (ref.kind == 'url' || ref.kind == 'data') return ref.src;
    return _encodeBase64File(ref.src, withPrefix: true);
  }

  /// Convert a reference to the `ImageWireSource` shape every native edit
  /// endpoint accepts: a validated base64 Data URI.
  ///
  /// Remote URLs and existing `data:` URIs are resolved through the isolated
  /// [ImageResultFetcher] transport (SSRF/caps/cancellation), local files are
  /// validated with source caps, and the exact decoded size is returned so the
  /// caller can enforce the JSON single/combined budget.
  static Future<({String src, int bytes})> _imageRefToWireSource(
    _ImageRef ref, {
    required ProviderConfig config,
    CancelToken? cancelToken,
  }) async {
    if (ref.kind == 'url' || ref.kind == 'data') {
      final fetched = await ImageResultFetcher.fetchSource(
        ref.src,
        cfg: config,
        cancelToken: cancelToken,
      );
      final src = 'data:${fetched.mime};base64,${base64Encode(fetched.bytes)}';
      return (src: src, bytes: fetched.bytes.length);
    }
    final fixed = SandboxPathResolver.fix(ref.src);
    final file = File(fixed);
    if (!await file.exists()) {
      throw const ImageToolException('image_source_not_found');
    }
    final size = await file.length();
    if (size > ImageResultFetcher.maxSourceBytes) {
      throw const ImageToolException(
        'image_source_too_large',
        'A source image exceeds the 10 MB limit for this provider.',
      );
    }
    final bytes = await file.readAsBytes();
    final validated = ImageResultFetcher.validateSourceBytes(bytes);
    final src =
        'data:${validated.mime};base64,${base64Encode(validated.bytes)}';
    return (src: src, bytes: validated.bytes.length);
  }

  @visibleForTesting
  static Future<({String src, int bytes})> debugImageRefToWireSource(
    String kind,
    String src,
    ProviderConfig config, {
    CancelToken? cancelToken,
  }) => _imageRefToWireSource(
    _ImageRef(kind, src),
    config: config,
    cancelToken: cancelToken,
  );

  static Stream<ChatStreamChunk> _sendOpenAIImagesStream(
    http.Client client,
    ProviderConfig config,
    String modelId,
    List<Map<String, dynamic>> messages, {
    List<String>? userImagePaths,
    Map<String, String>? extraHeaders,
    Map<String, dynamic>? extraBody,
    String? imageAspectRatio,
    StreamAttemptFlags? flags,
    CancelToken? downloadCancelToken,
    CancelToken? requestCancelToken,
  }) async* {
    final input = await _openAIImagesInput(messages, userImagePaths);
    final outputMime = _openAIImagesOutputMime(config, modelId, extraBody);
    final upstreamModelId = _apiModelId(config, modelId);
    if (input.imageRefs.isNotEmpty &&
        !isOpenAIImageEditModel(config, modelId)) {
      throw UnsupportedError(
        'OpenAI Images API model $upstreamModelId does not support image edits with input images (its input modality is text-only).',
      );
    }
    final Map<String, dynamic> response;
    try {
      response = input.imageRefs.isEmpty
          ? await _sendOpenAIImageGeneration(
              client,
              config,
              modelId,
              input.prompt,
              extraHeaders: extraHeaders,
              extraBody: extraBody,
              imageAspectRatio: imageAspectRatio,
            )
          : _isAgnesHost(config)
          ? await _sendAgnesImageEdit(
              client,
              config,
              modelId,
              input.prompt,
              input.imageRefs,
              extraHeaders: extraHeaders,
              extraBody: extraBody,
              imageAspectRatio: imageAspectRatio,
            )
          : await _sendOpenAIImageEdit(
              client,
              config,
              modelId,
              input.prompt,
              input.imageRefs,
              extraHeaders: extraHeaders,
              extraBody: extraBody,
              imageAspectRatio: imageAspectRatio,
              cancelToken: downloadCancelToken,
            );
    } on ImageToolException catch (e) {
      // Future.timeout only stops waiting; cancel the transport token so the
      // underlying Dio request is actually aborted (and does not keep billing)
      // without turning a provider timeout into a user-visible Stop.
      if (e.code == 'image_task_timeout' &&
          requestCancelToken != null &&
          !requestCancelToken.isCancelled) {
        requestCancelToken.cancel('image_timeout');
      }
      rethrow;
    }
    var markdown = await _openAIImagesResponseToMarkdown(
      response,
      outputMime: outputMime,
      config: config,
      modelId: modelId,
      cancelToken: downloadCancelToken,
    );
    final ratioNote = _openAIImagesRatioFallbackNote(
      config,
      modelId,
      extraBody,
      imageAspectRatio,
    );
    if (ratioNote != null) markdown = '$markdown\n\n$ratioNote';
    final usage = _openAIImagesUsage(
      response,
      config: config,
      modelId: modelId,
    );
    // A successful single-shot image response is by definition a complete
    // turn — sync the L1 retry loop's silent-interruption detector.
    if (flags != null) {
      flags.finishReason = 'stop';
      flags.hasUsage = usage != null;
    }
    yield ChatStreamChunk(
      content: markdown,
      isDone: true,
      totalTokens: usage?.totalTokens ?? 0,
      usage: usage,
    );
  }

  static Future<Map<String, dynamic>> _sendOpenAIImageGeneration(
    http.Client client,
    ProviderConfig config,
    String modelId,
    String prompt, {
    Map<String, String>? extraHeaders,
    Map<String, dynamic>? extraBody,
    String? imageAspectRatio,
  }) async {
    if (ImageGenerationWire.usesNativeWire(config, modelId)) {
      return ImageGenerationWire.send(
        client,
        config,
        modelId,
        prompt,
        headers: _openAIImagesJsonHeaders(
          config,
          modelId,
          extraHeaders: extraHeaders,
        ),
        extraBody: extraBody,
        aspectRatio: imageAspectRatio,
      );
    }
    final body = <String, dynamic>{
      'model': _apiModelId(config, modelId),
      'prompt': prompt,
    };
    _applyOpenAIImagesExtraBody(body, config, modelId, extraBody);
    _applyOpenAIImagesSize(body, config, modelId, imageAspectRatio);
    final response = await _withImageRequestTimeout(
      client.post(
        _openAIImagesUrl(config, '/images/generations'),
        headers: _openAIImagesJsonHeaders(
          config,
          modelId,
          extraHeaders: extraHeaders,
        ),
        body: ApiRequestEncoding.encodeJsonBody(body),
      ),
    );
    return _decodeOpenAIImagesResponse(response);
  }

  static Future<Map<String, dynamic>> _sendOpenAIImageEdit(
    http.Client client,
    ProviderConfig config,
    String modelId,
    String prompt,
    List<_ImageRef> imageRefs, {
    Map<String, String>? extraHeaders,
    Map<String, dynamic>? extraBody,
    String? imageAspectRatio,
    CancelToken? cancelToken,
  }) async {
    if (ImageGenerationWire.usesNativeWire(config, modelId)) {
      final sources = <ImageWireSource>[];
      final byteSizes = <int>[];
      for (final ref in imageRefs) {
        final source = await _imageRefToWireSource(
          ref,
          config: config,
          cancelToken: cancelToken,
        );
        sources.add(ImageWireSource(source.src));
        byteSizes.add(source.bytes);
        ImageGenerationWire.ensureJsonSourceLimits(byteSizes);
      }
      return ImageGenerationWire.send(
        client,
        config,
        modelId,
        prompt,
        headers: _openAIImagesJsonHeaders(
          config,
          modelId,
          extraHeaders: extraHeaders,
        ),
        sources: sources,
        extraBody: extraBody,
        aspectRatio: imageAspectRatio,
      );
    }
    final allRemote = imageRefs.every((ref) => ref.kind == 'url');
    if (allRemote) {
      final body = <String, dynamic>{
        'model': _apiModelId(config, modelId),
        'prompt': prompt,
        'images': [
          for (final ref in imageRefs) {'image_url': ref.src},
        ],
      };
      _applyOpenAIImagesExtraBody(body, config, modelId, extraBody);
      _applyOpenAIImagesSize(body, config, modelId, imageAspectRatio);
      final response = await _withImageRequestTimeout(
        client.post(
          _openAIImagesUrl(config, '/images/edits'),
          headers: _openAIImagesJsonHeaders(
            config,
            modelId,
            extraHeaders: extraHeaders,
          ),
          body: ApiRequestEncoding.encodeJsonBody(body),
        ),
      );
      return _decodeOpenAIImagesResponse(response);
    }

    if (imageRefs.any((ref) => ref.kind == 'url')) {
      throw const FormatException(
        'OpenAI image edits cannot mix remote image URLs with local image files.',
      );
    }

    final request = http.MultipartRequest(
      'POST',
      _openAIImagesUrl(config, '/images/edits'),
    );
    request.headers.addAll(
      _openAIImagesMultipartHeaders(
        config,
        modelId,
        extraHeaders: extraHeaders,
      ),
    );
    request.fields['model'] = _apiModelId(config, modelId);
    request.fields['prompt'] = prompt;
    final body = <String, dynamic>{};
    _applyOpenAIImagesExtraBody(body, config, modelId, extraBody);
    _applyOpenAIImagesSize(body, config, modelId, imageAspectRatio);
    for (final entry in body.entries) {
      if (entry.value == null) continue;
      request.fields[entry.key] = entry.value.toString();
    }
    for (final ref in imageRefs) {
      request.files.add(await _openAIImageMultipartFile(ref));
    }
    final response = await _withImageRequestTimeout(() async {
      final streamed = await client.send(request);
      return http.Response.fromStream(streamed);
    }());
    return _decodeOpenAIImagesResponse(response);
  }

  /// Agnes image-to-image: no `/images/edits` endpoint, so input images are
  /// attached to `/images/generations` as `extra_body.image` (Data URI/URL
  /// strings). A custom `extra_body.image` from the model config still wins.
  static Future<Map<String, dynamic>> _sendAgnesImageEdit(
    http.Client client,
    ProviderConfig config,
    String modelId,
    String prompt,
    List<_ImageRef> imageRefs, {
    Map<String, String>? extraHeaders,
    Map<String, dynamic>? extraBody,
    String? imageAspectRatio,
  }) async {
    final body = <String, dynamic>{
      'model': _apiModelId(config, modelId),
      'prompt': prompt,
    };
    _applyOpenAIImagesExtraBody(body, config, modelId, extraBody);
    _applyOpenAIImagesSize(body, config, modelId, imageAspectRatio);
    if (body['extra_body'] is! Map) {
      body['extra_body'] = <String, dynamic>{};
    }
    final extra = body['extra_body'] as Map<String, dynamic>;
    if (!extra.containsKey('image')) {
      extra['image'] = [
        for (final ref in imageRefs) await _imageRefToAgnesImage(ref),
      ];
    }
    final response = await _withImageRequestTimeout(
      client.post(
        _openAIImagesUrl(config, '/images/generations'),
        headers: _openAIImagesJsonHeaders(
          config,
          modelId,
          extraHeaders: extraHeaders,
        ),
        body: ApiRequestEncoding.encodeJsonBody(body),
      ),
    );
    return _decodeOpenAIImagesResponse(response);
  }

  static Future<String> _lastOpenAIImagePrompt(
    List<Map<String, dynamic>> messages,
  ) async {
    for (int i = messages.length - 1; i >= 0; i--) {
      if ((messages[i]['role'] ?? '').toString() != 'user') continue;
      final content = messages[i]['content'];
      if (content is List) {
        final buffer = StringBuffer();
        for (final part in content) {
          if (part is! Map) continue;
          final type = (part['type'] ?? '').toString();
          if (type == 'text' || type == 'input_text') {
            final text = (part['text'] ?? part['content'] ?? '').toString();
            if (text.trim().isNotEmpty) {
              if (buffer.isNotEmpty) buffer.writeln();
              buffer.write(text.trim());
            }
          }
        }
        final prompt = buffer.toString().trim();
        if (prompt.isNotEmpty) return prompt;
        continue;
      }
      final parsed = await _parseTextAndImages(
        (content ?? '').toString(),
        allowRemoteImages: true,
        allowLocalImages: true,
        keepRemoteMarkdownText: false,
      );
      final prompt = parsed.text.trim();
      if (prompt.isNotEmpty) return prompt;
    }
    return '';
  }

  static Future<_OpenAIImagesInput> _openAIImagesInput(
    List<Map<String, dynamic>> messages,
    List<String>? userImagePaths,
  ) async {
    final prompt = await _lastOpenAIImagePrompt(messages);
    final explicitPaths = (userImagePaths ?? const <String>[])
        .map((path) => path.trim())
        .where((path) => path.isNotEmpty)
        .toList(growable: false);
    if (explicitPaths.isNotEmpty) {
      return _OpenAIImagesInput(
        prompt: prompt,
        imageRefs: [
          for (final path in explicitPaths) _imageRefFromSource(path),
        ],
      );
    }

    for (int i = messages.length - 1; i >= 0; i--) {
      if ((messages[i]['role'] ?? '').toString() != 'user') continue;
      final content = messages[i]['content'];
      if (content is List) {
        final structuredImages = _extractOpenAIImageRefs(content);
        if (structuredImages.isNotEmpty) {
          return _OpenAIImagesInput(
            prompt: prompt,
            imageRefs: structuredImages,
          );
        }
      }

      final parsed = await _parseTextAndImages(
        (content ?? '').toString(),
        allowRemoteImages: true,
        allowLocalImages: true,
        keepRemoteMarkdownText: false,
      );
      if (parsed.images.isNotEmpty) {
        return _OpenAIImagesInput(prompt: prompt, imageRefs: parsed.images);
      }

      final previousAssistantImage = _lastAssistantImageBefore(messages, i);
      if (previousAssistantImage == null) {
        return _OpenAIImagesInput(prompt: prompt);
      }

      return _OpenAIImagesInput(
        prompt: prompt,
        imageRefs: [previousAssistantImage],
      );
    }
    return _OpenAIImagesInput(prompt: prompt);
  }

  static _ImageRef? _lastAssistantImageBefore(
    List<Map<String, dynamic>> messages,
    int beforeIndex,
  ) {
    for (int i = beforeIndex - 1; i >= 0; i--) {
      if ((messages[i]['role'] ?? '').toString() != 'assistant') continue;
      final images = _extractOpenAIImageRefs(messages[i]['content']);
      if (images.isNotEmpty) return images.last;
    }
    return null;
  }

  static List<_ImageRef> _extractOpenAIImageRefs(dynamic content) {
    if (content is List) {
      final refs = <_ImageRef>[];
      for (final part in content) {
        if (part is! Map) continue;
        final type = (part['type'] ?? '').toString();
        if (type == 'image_url') {
          _addOpenAIStructuredImageRefs(refs, part['image_url']);
        } else if (type == 'input_image' || type == 'image') {
          _addOpenAIStructuredImageRefs(refs, part['image_url']);
          _addOpenAIStructuredImageRefs(refs, part['input_image']);
        }
      }
      return refs;
    }

    final raw = (content ?? '').toString();
    if (raw.isEmpty) return const <_ImageRef>[];
    final refs = <_ImageRef>[];
    final markdownImage = RegExp(r'!\[[^\]]*\]\(([^)]+)\)');
    final customImage = RegExp(r'\[image:(.+?)\]');
    for (final match in markdownImage.allMatches(raw)) {
      final source = (match.group(1) ?? '').trim();
      if (source.isNotEmpty) refs.add(_imageRefFromSource(source));
    }
    for (final match in customImage.allMatches(raw)) {
      final source = (match.group(1) ?? '').trim();
      if (source.isNotEmpty) refs.add(_imageRefFromSource(source));
    }
    return refs;
  }

  static void _addOpenAIStructuredImageRefs(
    List<_ImageRef> refs,
    dynamic value,
  ) {
    if (value == null) return;
    if (value is List) {
      for (final item in value) {
        _addOpenAIStructuredImageRefs(refs, item);
      }
      return;
    }
    if (value is Map) {
      _addOpenAIStructuredImageRefs(refs, value['url'] ?? value['image_url']);
      final data = value['data'];
      if (data != null) {
        final type = (value['type'] ?? '').toString().trim().toLowerCase();
        final mime = (value['mime_type'] ?? value['media_type'] ?? 'image/png')
            .toString()
            .trim();
        _addOpenAIStructuredImageData(
          refs,
          data,
          isBase64: type == 'base64',
          mime: mime.isEmpty ? 'image/png' : mime,
        );
      }
      return;
    }
    final source = value.toString().trim();
    if (source.isNotEmpty) refs.add(_imageRefFromSource(source));
  }

  static void _addOpenAIStructuredImageData(
    List<_ImageRef> refs,
    dynamic data, {
    required bool isBase64,
    required String mime,
  }) {
    if (data is List) {
      for (final item in data) {
        _addOpenAIStructuredImageData(
          refs,
          item,
          isBase64: isBase64,
          mime: mime,
        );
      }
      return;
    }
    var source = data.toString().trim();
    if (source.isEmpty) return;
    if (isBase64 && !source.startsWith('data:')) {
      source = 'data:$mime;base64,$source';
    }
    refs.add(_imageRefFromSource(source));
  }

  static _ImageRef _imageRefFromSource(String source) {
    if (source.startsWith('data:')) return _ImageRef('data', source);
    if (source.startsWith('http://') || source.startsWith('https://')) {
      return _ImageRef('url', source);
    }
    return _ImageRef('path', source);
  }

  static Future<http.MultipartFile> _openAIImageMultipartFile(
    _ImageRef ref,
  ) async {
    if (ref.kind == 'data') {
      final mime = _mimeFromDataUrl(ref.src);
      final commaIndex = ref.src.indexOf(',');
      final payload = commaIndex >= 0
          ? ref.src.substring(commaIndex + 1)
          : ref.src;
      return http.MultipartFile.fromBytes(
        'image[]',
        base64Decode(payload.replaceAll(RegExp(r'\s'), '')),
        filename: 'image.${_extFromMime(mime)}',
        contentType: _openAIImageMediaType(mime),
      );
    }
    final fixed = SandboxPathResolver.fix(ref.src);
    final mime = _mimeFromPath(fixed);
    return http.MultipartFile.fromPath(
      'image[]',
      fixed,
      contentType: _openAIImageMediaType(mime),
    );
  }

  static MediaType _openAIImageMediaType(String mime) {
    final normalized = mime.trim().toLowerCase();
    if (normalized == 'image/jpeg' ||
        normalized == 'image/png' ||
        normalized == 'image/webp') {
      return MediaType.parse(normalized);
    }
    throw FormatException(
      'OpenAI image edits only support image/jpeg, image/png, and image/webp; got $mime.',
    );
  }

  static Map<String, String> _openAIImagesJsonHeaders(
    ProviderConfig config,
    String modelId, {
    Map<String, String>? extraHeaders,
  }) {
    return <String, String>{
      'Authorization': 'Bearer ${_apiKeyForRequest(config, modelId)}',
      'Content-Type': 'application/json',
      ..._customHeaders(config, modelId),
      if (extraHeaders != null) ...extraHeaders,
    };
  }

  static Map<String, String> _openAIImagesMultipartHeaders(
    ProviderConfig config,
    String modelId, {
    Map<String, String>? extraHeaders,
  }) {
    final headers = <String, String>{
      'Authorization': 'Bearer ${_apiKeyForRequest(config, modelId)}',
      ..._customHeaders(config, modelId),
      if (extraHeaders != null) ...extraHeaders,
    };
    headers.removeWhere((key, _) => key.toLowerCase() == 'content-type');
    return headers;
  }

  static void _applyOpenAIImagesExtraBody(
    Map<String, dynamic> body,
    ProviderConfig config,
    String modelId,
    Map<String, dynamic>? extraBody,
  ) {
    final custom = _customBody(config, modelId);
    if (custom.isNotEmpty) body.addAll(custom);
    if (extraBody != null && extraBody.isNotEmpty) {
      extraBody.forEach((key, value) {
        body[key] = value is String ? _parseOverrideValue(value) : value;
      });
    }
  }

  /// Inject the aspect-ratio selector value into the request body.
  ///
  /// Priority (per plan 7d): custom body keys (`size`/`image_size`/`aspect_ratio`)
  /// win over the automatic conversion; `auto` (follow source) either sends
  /// `size: "auto"` (gpt-image-*) or omits injection entirely; `useAspectRatioParam`
  /// override passes the ratio string through; otherwise the OpenAI size table
  /// is used (with the dall-e-3 fallback handled inside [_imageApiSizeParam]).
  static void _applyOpenAIImagesSize(
    Map<String, dynamic> body,
    ProviderConfig cfg,
    String modelId,
    String? imageAspectRatio,
  ) {
    if (imageAspectRatio == null || imageAspectRatio.isEmpty) return;
    final hasManual = body.keys.any(
      (key) => key == 'size' || key == 'image_size' || key == 'aspect_ratio',
    );
    if (hasManual) return;
    body.addAll(_imageApiSizeParam(imageAspectRatio, modelId, cfg));
  }

  /// Map a user-chosen aspect ratio to Images API params.
  ///
  /// `auto` (follow the source image): gpt-image-* models send `size: "auto"`
  /// (the API picks the allowed size closest to the input); every other model
  /// omits size/ratio entirely so the provider applies its own default — for
  /// Gemini / Nano Banana image editing this preserves the input's ratio.
  /// Otherwise `useAspectRatioParam` override -> `aspect_ratio` pass-through,
  /// and the default -> `size` table (dall-e-3 falls back 3:4/2:3 -> 1024x1792
  /// and 4:3/3:2 -> 1792x1024 to its supported fixed sizes).
  static Map<String, String> _imageApiSizeParam(
    String ratio,
    String modelId,
    ProviderConfig cfg,
  ) {
    if (ratio == 'auto') {
      final upstream = _apiModelId(cfg, modelId).toLowerCase();
      final isGptImage =
          upstream.startsWith('gpt-image-') ||
          upstream.startsWith('chatgpt-image-');
      if (isGptImage) return {'size': 'auto'};
      return const <String, String>{};
    }
    final ov = _modelOverride(cfg, modelId);
    if (ov['useAspectRatioParam'] == true) {
      return {'aspect_ratio': ratio};
    }
    final upstream = _apiModelId(cfg, modelId).toLowerCase();
    final String size;
    switch (ratio) {
      case '3:4':
        size = upstream == 'dall-e-3' ? '1024x1792' : '1024x1360';
        break;
      case '4:3':
        size = upstream == 'dall-e-3' ? '1792x1024' : '1360x1024';
        break;
      case '2:3':
        size = upstream == 'dall-e-3' ? '1024x1792' : '1024x1536';
        break;
      case '3:2':
        size = upstream == 'dall-e-3' ? '1792x1024' : '1536x1024';
        break;
      case '16:9':
        size = '1792x1024';
        break;
      case '9:16':
        size = '1024x1792';
        break;
      default:
        size = '1024x1024';
    }
    return {'size': size};
  }

  /// Returns a markdown note when the chosen ratio had to fall back for dall-e-3
  /// (3:4/4:3 are not supported by dall-e-3). Null otherwise.
  static String? _openAIImagesRatioFallbackNote(
    ProviderConfig cfg,
    String modelId,
    Map<String, dynamic>? extraBody,
    String? imageAspectRatio,
  ) {
    if (imageAspectRatio != '3:4' &&
        imageAspectRatio != '4:3' &&
        imageAspectRatio != '2:3' &&
        imageAspectRatio != '3:2') {
      return null;
    }
    if (_apiModelId(cfg, modelId).toLowerCase() != 'dall-e-3') return null;
    final manual = <String>['size', 'image_size', 'aspect_ratio'].any(
      (key) =>
          _customBody(cfg, modelId).containsKey(key) ||
          (extraBody?.containsKey(key) ?? false),
    );
    if (manual) return null;
    final ov = _modelOverride(cfg, modelId);
    if (ov['useAspectRatioParam'] == true) return null;
    final portrait = imageAspectRatio == '3:4' || imageAspectRatio == '2:3';
    final size = portrait ? '1024x1792' : '1792x1024';
    return '> Note: dall-e-3 does not support $imageAspectRatio; used $size.';
  }

  static String _openAIImagesOutputMime(
    ProviderConfig config,
    String modelId,
    Map<String, dynamic>? extraBody,
  ) {
    final body = <String, dynamic>{};
    _applyOpenAIImagesExtraBody(body, config, modelId, extraBody);
    final format = (body['output_format'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    switch (format) {
      case '':
      case 'png':
        return 'image/png';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'webp':
        return 'image/webp';
      default:
        throw FormatException(
          'OpenAI Images API output_format must be png, jpeg, or webp; got $format.',
        );
    }
  }

  static Map<String, dynamic> _decodeOpenAIImagesResponse(
    http.Response response,
  ) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiHttpException(
        response.statusCode,
        response.body,
        headers: response.headers,
      );
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map) {
      throw const FormatException(
        'OpenAI Images API returned a non-object body.',
      );
    }
    return decoded.cast<String, dynamic>();
  }

  /// Converts an Images API response into chat markdown.
  ///
  /// Every URL result is downloaded to `<appData>/images` and replaced by its
  /// local path: native providers hand out short-lived signed URLs (OpenRouter
  /// 24h, Ark 24h), and keeping a remote link would break the message later
  /// while skipping the SSRF / size / magic-byte checks. A failed download
  /// degrades to an `[image omitted: …]` placeholder instead of failing the
  /// turn.
  static Future<String> _openAIImagesResponseToMarkdown(
    Map<String, dynamic> response, {
    required String outputMime,
    ProviderConfig? config,
    String? modelId,
    CancelToken? cancelToken,
  }) async {
    final parsed = ImageGenerationWire.parse(response);
    final validItems = parsed.items
        .where((item) => item.hasImage)
        .toList(growable: false);
    final errorItems = parsed.items
        .where((item) => item.error.isNotEmpty)
        .toList(growable: false);
    if (validItems.isEmpty && errorItems.isEmpty) return '';
    if (validItems.isEmpty) {
      throw ImageToolException(
        'image_task_failed',
        errorItems.map((item) => item.error).join('; '),
      );
    }
    final lines = <String>[];
    for (final item in parsed.items) {
      if (item.error.isNotEmpty) {
        lines.add('[image omitted: ${item.error}]');
        continue;
      }
      final b64 = item.base64Data;
      if (b64 != null && b64.isNotEmpty) {
        final path = await _saveInlineImageToFile(item.mime ?? outputMime, b64);
        if (path == null || path.isEmpty) {
          throw const FileSystemException(
            'Failed to save OpenAI Images API base64 image.',
          );
        }
        lines.add('![image]($path)');
        continue;
      }
      final url = item.url;
      if (url == null || url.isEmpty) continue;
      if (config == null) {
        lines.add('![image]($url)');
        continue;
      }
      lines.add(
        await _chatImageMarkdown(
          config,
          modelId ?? '',
          url,
          cancelToken: cancelToken,
        ),
      );
    }
    return lines.join('\n\n');
  }

  static TokenUsage? _openAIImagesUsage(
    Map<String, dynamic> response, {
    required ProviderConfig config,
    required String modelId,
  }) {
    final raw = response['usage'];
    if (raw is! Map) return null;
    return _parseUsage(
      config: config,
      modelId: modelId,
      rawUsage: raw,
      wire: UsageWire.openaiImages,
      allowPricing: false,
    );
  }
}

class _OpenAIImagesInput {
  const _OpenAIImagesInput({required this.prompt, this.imageRefs = const []});

  final String prompt;
  final List<_ImageRef> imageRefs;
}

class _ImageRef {
  final String kind; // 'data' | 'path' | 'url'
  final String src;
  const _ImageRef(this.kind, this.src);
}

class _ParsedTextAndImages {
  final String text;
  final List<_ImageRef> images;
  const _ParsedTextAndImages(this.text, this.images);
}

class _GeminiSignatureMeta {
  final String cleanedText;
  final String? textKey;
  final dynamic textValue;
  final List<Map<String, dynamic>> images;

  /// Provider + endpoint + model that produced the signature. Null on legacy
  /// comments written before provenance was persisted.
  final String? providerScope;

  const _GeminiSignatureMeta({
    required this.cleanedText,
    this.textKey,
    this.textValue,
    this.images = const <Map<String, dynamic>>[],
    this.providerScope,
  });

  bool get hasText => (textKey ?? '').isNotEmpty && textValue != null;
  bool get hasImages => images.isNotEmpty;
  bool get hasAny => hasText || hasImages;
}

/// Mutable flags accumulated during a single LLM stream attempt. Used by
/// the L1 retry loop in [ChatApiService.sendMessageStream] to detect
/// silent stream interruptions: the parser fills in [finishReason] /
/// [hasUsage] as it consumes SSE, and `_trackYielded` fills in the
/// yielded flags as visible chunks pass through. The loop calls
/// [classifyStreamEndRecovery] after the parser returns.
///
/// Ported from AnyBuff's [StreamAttemptFlags] in sdk/src/impl/llm.ts.
class StreamAttemptFlags {
  String? finishReason;
  bool hasUsage = false;

  /// Whether the parser has yielded any visible text / reasoning / tool
  /// output during this attempt. Fed to [classifyStreamEndRecovery] so
  /// a `length` stop after visible output is treated as a normal
  /// completion ("the answer ran long") instead of a silent interrupt.
  bool yieldedText = false;
  bool yieldedToolCall = false;
  bool receivedReasoning = false;
}

/// `http.Client` wrapper whose [close] aborts in-flight requests.
///
/// `DioHttpClient.close()` intentionally only performs a graceful close (the
/// chat stream may still be consuming the response), so the image tool — which
/// owns its client for exactly one call — wraps it to cancel the CancelToken
/// first. That is what makes the Stop button abort a generation instead of
/// leaving it billing in the background.
class _CancelOnCloseClient extends http.BaseClient {
  _CancelOnCloseClient(this._inner, this._cancelToken);

  final http.Client _inner;
  final CancelToken _cancelToken;
  bool _closed = false;

  CancelToken get cancelToken => _cancelToken;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (_closed) {
      throw http.ClientException('Client is closed', request.url);
    }
    return _inner.send(request);
  }

  @override
  void close() {
    if (_closed) return;
    _closed = true;
    try {
      if (!_cancelToken.isCancelled) _cancelToken.cancel('closed');
    } catch (_) {}
    _inner.close();
  }
}
