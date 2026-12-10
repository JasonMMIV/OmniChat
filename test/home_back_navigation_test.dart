import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/features/home/utils/home_back_navigation.dart';

/// Android back on the home route is two levels: a conversation returns to a
/// fresh new chat, and only the new-chat page leaves the app. The drawer and
/// selection mode are transient layers dismissed first.
void main() {
  HomeBackAction resolve({
    bool drawerVisible = false,
    bool selecting = false,
    bool newChatSurface = false,
  }) {
    return resolveHomeBackAction(
      drawerVisible: drawerVisible,
      selecting: selecting,
      newChatSurface: newChatSurface,
    );
  }

  group('resolveHomeBackAction', () {
    test('an open drawer wins over every other layer', () {
      expect(resolve(drawerVisible: true), HomeBackAction.closeDrawer);
      expect(
        resolve(drawerVisible: true, selecting: true, newChatSurface: true),
        HomeBackAction.closeDrawer,
      );
    });

    test('selection mode is cancelled before navigating', () {
      expect(resolve(selecting: true), HomeBackAction.cancelSelection);
      expect(
        resolve(selecting: true, newChatSurface: true),
        HomeBackAction.cancelSelection,
      );
    });

    test('an open conversation returns to a new chat', () {
      expect(resolve(), HomeBackAction.openNewChat);
    });

    test('the new-chat page leaves the app', () {
      expect(resolve(newChatSurface: true), HomeBackAction.exitApp);
    });
  });

  group('isHomeNewChatSurface', () {
    bool isNewChat({
      String? currentConversationId = 'c1',
      String? newChatConversationId = 'c1',
      int currentMessageCount = 0,
      int baseMessageCount = 0,
    }) {
      return isHomeNewChatSurface(
        currentConversationId: currentConversationId,
        newChatConversationId: newChatConversationId,
        currentMessageCount: currentMessageCount,
        baseMessageCount: baseMessageCount,
      );
    }

    test('no conversation selected is the new-chat page', () {
      expect(isNewChat(currentConversationId: null), isTrue);
      expect(
        isNewChat(currentConversationId: null, currentMessageCount: 12),
        isTrue,
      );
    });

    test('a conversation opened from history is not the new-chat page', () {
      expect(
        isNewChat(currentConversationId: 'other', newChatConversationId: 'c1'),
        isFalse,
      );
      expect(
        isNewChat(currentConversationId: 'other', newChatConversationId: null),
        isFalse,
      );
    });

    test('the recorded new chat starts as the new-chat page', () {
      expect(isNewChat(), isTrue);
      // Preset messages raise both counts together.
      expect(isNewChat(currentMessageCount: 3, baseMessageCount: 3), isTrue);
    });

    test('any turn added after creation leaves the new-chat page', () {
      // Also covers turns appended outside the composer (voice chat / AI
      // Team), which the page's cached message list can miss.
      expect(isNewChat(currentMessageCount: 4, baseMessageCount: 3), isFalse);
    });

    test('an emptied conversation looks like a new chat again', () {
      // Deleting the only sent message leaves an empty page (the empty state
      // is what the user sees), so back exits instead of opening another one.
      expect(isNewChat(currentMessageCount: 0, baseMessageCount: 0), isTrue);
    });
  });
}
