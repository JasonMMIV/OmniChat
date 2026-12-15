// 過程收褶 (process folding, 2026-10-05) regression test:
//
// `handleToolResultsChunk` must update the in-memory tool parts BEFORE it
// stamps the process-group end (`processFinishedAt`). `_stampProcessFinished`
// reads `_groupIsLive`, which inspects `_toolParts[messageId]` — if the stamp
// ran first, the just-completed tools would still look `loading` and the end
// stamp would be skipped until the turn-end write repaired it (the header
// timer kept ticking through the idle window).

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/models/chat_message.dart';
import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/api/chat_stream_chunk.dart';
import 'package:OmniChat/core/services/chat/chat_service.dart';
import 'package:OmniChat/features/home/controllers/stream_controller.dart';

class _StubChatService extends ChangeNotifier implements ChatService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubSettings extends ChangeNotifier implements SettingsProvider {
  @override
  bool get autoCollapseThinking => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

GenerationContext _ctx() {
  return GenerationContext(
    assistantMessage: ChatMessage(
      id: 'a1',
      role: 'assistant',
      content: '',
      conversationId: 'c1',
    ),
    apiMessages: const <Map<String, dynamic>>[],
    userImagePaths: const <String>[],
    providerKey: 'openai',
    modelId: 'deepseek-v4.1-flash',
    assistant: null,
    settings: _StubSettings(),
    config: ProviderConfig.defaultsFor('openai'),
    toolDefs: const <Map<String, dynamic>>[],
    supportsReasoning: true,
    enableReasoning: true,
    streamOutput: true,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('handleToolResultsChunk stamps processFinishedAt as soon as the last '
      'tool result arrives', () async {
    final controller = StreamController(
      chatService: _StubChatService(),
      onStateChanged: () {},
      getSettingsProvider: () => _StubSettings(),
      getCurrentConversationId: () => 'c1',
    );
    addTearDown(controller.dispose);

    final state = StreamingState(_ctx());
    state.fullContentRaw = 'Here is the picture.';

    final finishedStamps = <DateTime?>[];

    Future<void> updateReasoningInDb(
      String messageId, {
      DateTime? processStartedAt,
      DateTime? processFinishedAt,
    }) async {
      if (processFinishedAt != null) {
        finishedStamps.add(processFinishedAt);
      }
    }

    await controller.handleToolCallsChunk(
      ChatStreamChunk(
        content: '',
        isDone: false,
        totalTokens: 0,
        toolCalls: [
          ToolCallInfo(
            id: 'call_img',
            name: 'generate_image',
            arguments: const <String, dynamic>{'prompt': 'a cat'},
          ),
        ],
      ),
      state,
      updateReasoningSegmentsInDb: (String messageId, String json) async {},
      setToolEventsInDb: (
        String messageId,
        List<Map<String, dynamic>> events,
      ) async {},
      getToolEventsFromDb: (String messageId) => const <Map<String, dynamic>>[],
      updateReasoningInDb: updateReasoningInDb,
    );

    expect(
      finishedStamps,
      isEmpty,
      reason: 'the round has not finished until the tool result arrives',
    );

    await controller.handleToolResultsChunk(
      ChatStreamChunk(
        content: '',
        isDone: false,
        totalTokens: 0,
        toolResults: [
          ToolResultInfo(
            id: 'call_img',
            name: 'generate_image',
            arguments: const <String, dynamic>{'prompt': 'a cat'},
            content: '{"type":"image_generation","status":"ok"}',
          ),
        ],
      ),
      state,
      upsertToolEventInDb: (
        String messageId, {
        required String id,
        required String name,
        required Map<String, dynamic> arguments,
        String? content,
      }) async {},
      updateReasoningInDb: updateReasoningInDb,
      getToolEventsFromDb: (String messageId) => const <Map<String, dynamic>>[],
    );

    expect(
      finishedStamps,
      isNotEmpty,
      reason:
          'the last tool result of the round must stamp processFinishedAt '
          'immediately (parts updated before the stamp)',
    );
  });
}
