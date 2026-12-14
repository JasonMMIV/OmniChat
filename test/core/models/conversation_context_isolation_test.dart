// Conversation.isContextIsolated — the toggle-state predicate the
// context-management UI uses to name the next action (隔離上下文 vs 解除隔離).
//
// It is exactly `ChatService.toggleTruncateAtTail`'s own condition
// (`truncateIndex == messageIds.length`): true means the next tap restores,
// false means it isolates.

import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/models/conversation.dart';

Conversation _convo({
  List<String> messageIds = const <String>[],
  int truncateIndex = -1,
}) => Conversation(
  id: 'c1',
  title: 'Chat',
  createdAt: DateTime(2026),
  messageIds: messageIds,
  truncateIndex: truncateIndex,
);

void main() {
  test('no boundary (truncateIndex == -1) is not isolated', () {
    expect(_convo(messageIds: const ['m1', 'm2']).isContextIsolated, isFalse);
  });

  test('boundary at the tail means every message is isolated', () {
    expect(
      _convo(
        messageIds: const ['m1', 'm2'],
        truncateIndex: 2,
      ).isContextIsolated,
      isTrue,
    );
  });

  test('an empty conversation is isolated only once a boundary is stored', () {
    // Fresh conversation: -1 = no boundary.
    expect(_convo().isContextIsolated, isFalse);
    // Toggling on an empty chat stores 0 at the (empty) tail, so the next tap
    // restores — the label must name that action.
    expect(_convo(truncateIndex: 0).isContextIsolated, isTrue);
  });

  test('a mid-history boundary is not "at the tail"', () {
    expect(
      _convo(
        messageIds: const ['m1', 'm2', 'm3'],
        truncateIndex: 1,
      ).isContextIsolated,
      isFalse,
    );
  });

  test('an out-of-range boundary is not isolated', () {
    expect(
      _convo(messageIds: const ['m1'], truncateIndex: 5).isContextIsolated,
      isFalse,
    );
  });
}
