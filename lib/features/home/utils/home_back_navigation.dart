/// What the Android system back gesture should do on the home chat route.
///
/// The home route is two levels deep for back navigation:
/// - an open conversation is one level above the new-chat page, so back opens
///   a fresh new chat in the same project instead of leaving the app;
/// - only the new-chat page lets the system back leave the app.
///
/// The drawer and message-selection mode are transient layers handled first,
/// exactly like a modal surface on top of the page.
enum HomeBackAction {
  /// Close the slide-out drawer. The drawer owns its animation.
  closeDrawer,

  /// Leave message-selection mode.
  cancelSelection,

  /// Return from the open conversation to a fresh new chat.
  openNewChat,

  /// Leave the app (only allowed on the new-chat page).
  exitApp,
}

/// Single source of truth for the Android back gesture on the home route.
HomeBackAction resolveHomeBackAction({
  required bool drawerVisible,
  required bool selecting,
  required bool newChatSurface,
}) {
  if (drawerVisible) return HomeBackAction.closeDrawer;
  if (selecting) return HomeBackAction.cancelSelection;
  if (newChatSurface) return HomeBackAction.exitApp;
  return HomeBackAction.openNewChat;
}

/// Whether the home page is still on the fresh new-chat page.
///
/// A new chat is identified by the conversation recorded by the latest
/// "new chat" action plus the message count it started with (project preset
/// messages included). Comparing counts instead of keeping a cleared flag
/// means any path that adds a turn — including the voice-chat and AI Team
/// paths that bypass the composer — leaves the page without every entry point
/// having to remember to clear it.
///
/// [currentMessageCount] must come from the chat store (not the page's cached
/// message list) so turns added outside the composer are visible immediately.
bool isHomeNewChatSurface({
  required String? currentConversationId,
  required String? newChatConversationId,
  required int currentMessageCount,
  required int baseMessageCount,
}) {
  if (currentConversationId == null) return true;
  if (currentConversationId != newChatConversationId) return false;
  return currentMessageCount <= baseMessageCount;
}
