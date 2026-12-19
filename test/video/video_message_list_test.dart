// MessageListView video-turn wiring: the assistant message renders only the
// video card (no normal actions), and the paired user message hides
// edit/resend/version controls while keeping copy/delete.

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:OmniChat/core/models/chat_message.dart';
import 'package:OmniChat/core/providers/assistant_provider.dart';
import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/providers/user_provider.dart';
import 'package:OmniChat/core/services/chat/chat_service.dart';
import 'package:OmniChat/core/services/video/video_model_capabilities.dart';
import 'package:OmniChat/features/chat/widgets/chat_message_widget.dart';
import 'package:OmniChat/features/chat/widgets/video_generation_card.dart';
import 'package:OmniChat/features/home/widgets/message_list_view.dart';
import 'package:OmniChat/l10n/app_localizations.dart';

VideoGenerationUIPart _part({
  required String assistantMessageId,
  required String userMessageId,
  VideoJobState state = VideoJobState.running,
}) => VideoGenerationUIPart(
  messageId: assistantMessageId,
  jobId: 'job-$assistantMessageId',
  status: videoPartStatusForState(state),
  jobState: state,
  userMessageId: userMessageId,
  prompt: 'a red fox in snow',
  modelId: 'doubao-seedance-2-5-260628',
  providerKey: 'ark',
  options: const VideoGenerationOptions(
    aspectRatio: '16:9',
    durationSec: 5,
    resolution: '720p',
    mode: 'text',
  ),
  inputRoles: const <VideoGenerationInput>[],
  taskId: 'task-1',
  createdAtMs: 1000,
  updatedAtMs: 2000,
  modelName: 'seedance-2-5',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('video turn renders the card and trims message actions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final scrollController = ScrollController();
    addTearDown(scrollController.dispose);
    final settings = SettingsProvider();
    final assistant = AssistantProvider();
    final user = UserProvider();
    final chat = ChatService();
    addTearDown(() {
      settings.dispose();
      assistant.dispose();
      user.dispose();
      chat.dispose();
    });

    final videoUser = ChatMessage(
      id: 'u-video',
      role: 'user',
      content: 'a red fox in snow',
      conversationId: 'c1',
      timestamp: DateTime(2026, 12, 19, 12),
    );
    final videoAssistant = ChatMessage(
      id: 'a-video',
      role: 'assistant',
      content: '',
      conversationId: 'c1',
      timestamp: DateTime(2026, 12, 19, 12, 0, 1),
    );
    final normalUser = ChatMessage(
      id: 'u-text',
      role: 'user',
      content: 'hello text',
      conversationId: 'c1',
      timestamp: DateTime(2026, 12, 19, 12, 1),
    );
    final part = _part(assistantMessageId: 'a-video', userMessageId: 'u-video');

    VideoGenerationUIPart? cancelled;
    var deletedMessages = 0;

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
          ChangeNotifierProvider<AssistantProvider>.value(value: assistant),
          ChangeNotifierProvider<UserProvider>.value(value: user),
          ChangeNotifierProvider<ChatService>.value(value: chat),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: MessageListView(
              scrollController: scrollController,
              messages: <ChatMessage>[videoUser, videoAssistant, normalUser],
              versionSelections: const <String, int>{},
              currentConversation: null,
              messageKeys: <String, GlobalKey>{},
              reasoning: const {},
              reasoningSegments: const {},
              toolParts: const {},
              videoParts: <String, VideoGenerationUIPart>{'a-video': part},
              onVideoCancel: (p) => cancelled = p,
              onVideoDelete: (_) {},
              onVideoRegenerate: (_) {},
              onVideoRetryDownload: (_) {},
              onVideoLoadPrompt: (_) {},
              onDeleteMessage: (message, byGroup) async {
                deletedMessages++;
              },
              onEditMessage: (_) {},
              onResendMessage: (_) {},
              processGroupExplicitOpen: const {},
              translations: const {},
              selecting: false,
              selectedItems: const <String>{},
              dividerPadding: EdgeInsets.zero,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(VideoGenerationCard), findsOneWidget);
    expect(find.text('Generating video…'), findsOneWidget);

    final widgets = tester
        .widgetList<ChatMessageWidget>(find.byType(ChatMessageWidget))
        .toList();
    final videoUserWidget = widgets.firstWhere(
      (w) => w.message.id == 'u-video',
    );
    final videoAssistantWidget = widgets.firstWhere(
      (w) => w.message.id == 'a-video',
    );
    final normalUserWidget = widgets.firstWhere(
      (w) => w.message.id == 'u-text',
    );

    // Video user message: no edit/resend/more; delete stays.
    expect(videoUserWidget.isVideoUserMessage, isTrue);
    expect(videoUserWidget.onEdit, isNull);
    expect(videoUserWidget.onResend, isNull);
    expect(videoUserWidget.onMore, isNull);
    expect(videoUserWidget.onDelete, isNotNull);

    // Video assistant message: card only, no generic actions.
    expect(videoAssistantWidget.videoPart, isNotNull);
    expect(videoAssistantWidget.onEdit, isNull);
    expect(videoAssistantWidget.onMore, isNull);

    // Regular user message keeps normal actions.
    expect(normalUserWidget.isVideoUserMessage, isFalse);
    expect(normalUserWidget.onEdit, isNotNull);
    expect(normalUserWidget.onResend, isNotNull);
    expect(normalUserWidget.onMore, isNotNull);

    // Card cancel is wired through the list callback with the part.
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    expect(cancelled?.messageId, 'a-video');

    // Delete from the video user message routes to the paired-delete handler.
    videoUserWidget.onDelete!.call();
    expect(deletedMessages, 1);
    expect(videoUserWidget.onDelete, isNotNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
