// Export: Markdown / TXT output must render a readable video summary for a
// `video_generation` turn instead of an empty bubble or raw JSON.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:OmniChat/core/models/chat_message.dart';
import 'package:OmniChat/core/models/conversation.dart';
import 'package:OmniChat/core/providers/assistant_provider.dart';
import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/providers/user_provider.dart';
import 'package:OmniChat/core/services/chat/chat_service.dart';
import 'package:OmniChat/core/services/chat/storage/message_part_codec.dart';
import 'package:OmniChat/core/services/chat/storage/sqlite_chat_storage.dart';
import 'package:OmniChat/core/services/video/video_model_capabilities.dart';
import 'package:OmniChat/features/chat/widgets/message_export_sheet.dart';
import 'package:OmniChat/l10n/app_localizations.dart';

class _FakeFilePicker extends FilePicker {
  _FakeFilePicker(this.savePaths);

  final List<String> savePaths;
  int saveCalls = 0;
  final List<String?> capturedBytes = <String?>[];

  @override
  Future<String?> saveFile({
    String? dialogTitle,
    String? fileName,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Uint8List? bytes,
    bool lockParentWindow = false,
  }) async {
    final index = saveCalls < savePaths.length
        ? saveCalls
        : savePaths.length - 1;
    saveCalls++;
    if (bytes != null) capturedBytes.add(utf8.decode(bytes));
    return savePaths[index];
  }

  @override
  Future<String?> getDirectoryPath({
    String? dialogTitle,
    bool lockParentWindow = false,
    String? initialDirectory,
  }) async => savePaths.isEmpty ? null : p.dirname(savePaths.first);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late SqliteChatStorage storage;
  late ChatService chatService;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tempDir = await Directory.systemTemp.createTemp('omnichat_video_export_');
    storage = SqliteChatStorage(
      directory: Directory(p.join(tempDir.path, 'chat'))..createSync(),
      appVersion: 'test',
      background: false,
    );
    chatService = ChatService(storage: storage);
    await chatService.init();
  });

  tearDown(() async {
    await chatService.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<
    ({
      Conversation conversation,
      ChatMessage userMessage,
      ChatMessage assistantMessage,
    })
  >
  seedVideoTurn() async {
    final conversation = await chatService.createConversation(
      title: 'Video Chat',
    );
    final user = await chatService.addMessage(
      conversationId: conversation.id,
      role: 'user',
      content: 'a red fox in snow',
    );
    final assistant = await chatService.addMessage(
      conversationId: conversation.id,
      role: 'assistant',
      content: '',
      modelId: 'doubao-seedance-2-5-260628',
      providerId: 'ark',
    );
    await chatService.upsertVideoGenerationPart(
      assistantMessageId: assistant.id,
      argumentsJson: encodeVideoGenerationArguments(
        prompt: 'a red fox in snow',
        providerKey: 'ark',
        modelId: 'doubao-seedance-2-5-260628',
        options: const VideoGenerationOptions(
          aspectRatio: '16:9',
          durationSec: 10,
          resolution: '1080p',
          mode: 'text',
          modelName: 'seedance-2-5',
        ),
      ),
      metadataJson: jsonEncode(
        VideoGenerationJobMetadata(
          jobId: 'job-1',
          jobState: VideoJobState.succeeded,
          providerKey: 'ark',
          modelId: 'doubao-seedance-2-5-260628',
          userMessageId: user.id,
          assistantMessageId: assistant.id,
          createdAtMs: 1000,
          updatedAtMs: 2000,
          resultPath: '/videos/vid_done.mp4',
          posterPath: '/videos/vid_done.poster.jpg',
          modelName: 'seedance-2-5',
        ).toJson(),
      ),
      status: kPartStatusCompleted,
      content: jsonEncode(<String, dynamic>{
        'path': '/videos/vid_done.mp4',
        'posterPath': '/videos/vid_done.poster.jpg',
        'mime': 'video/mp4',
      }),
    );
    return (
      conversation: conversation,
      userMessage: user,
      assistantMessage: assistant,
    );
  }

  Future<void> pumpHost(
    WidgetTester tester, {
    required ChatMessage exportMessage,
    bool batch = false,
    ChatExportBundle? bundle,
  }) async {
    tester.view.physicalSize = const Size(1000, 1100);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final settings = SettingsProvider();
    final assistant = AssistantProvider();
    final user = UserProvider();
    addTearDown(settings.dispose);
    addTearDown(assistant.dispose);
    addTearDown(user.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ChatService>.value(value: chatService),
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
          ChangeNotifierProvider<AssistantProvider>.value(value: assistant),
          ChangeNotifierProvider<UserProvider>.value(value: user),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () {
                    if (batch) {
                      showConversationsExportSheet(
                        context,
                        bundles: <ChatExportBundle>[bundle!],
                      );
                    } else {
                      showMessageExportSheet(context, exportMessage);
                    }
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> settleIo(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pumpAndSettle();
    }
  }

  Future<void> drainSnackBar(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'single message Markdown and TXT exports contain a readable video summary',
    (tester) async {
      final mdPath = p.join(tempDir.path, 'single.md');
      final txtPath = p.join(tempDir.path, 'single.txt');
      FilePicker.platform = _FakeFilePicker(<String>[mdPath, txtPath]);
      final seed = await seedVideoTurn();
      await pumpHost(tester, exportMessage: seed.assistantMessage);

      expect(find.text('Markdown'), findsOneWidget);
      await tester.tap(find.text('Markdown'));
      await settleIo(tester);
      final md = await tester.runAsync(() => File(mdPath).readAsString());
      expect(md, isNotNull);
      expect(md, contains('Video'));
      expect(md, contains('Model: seedance-2-5'));
      expect(md, contains('Video ready'));
      expect(md, contains('Prompt: a red fox in snow'));
      expect(md, contains('Aspect ratio: 16:9'));
      expect(md, contains('Duration: 10s'));
      expect(md, contains('Resolution: 1080p'));
      expect(md, contains('/videos/vid_done.mp4'));
      expect(md, isNot(contains('{"path"')));
      expect(md, isNot(contains('base64')));
      await drainSnackBar(tester);

      // Open again and export plain text.
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Text'), findsOneWidget);
      await tester.tap(find.text('Text'));
      await settleIo(tester);
      final txt = await tester.runAsync(() => File(txtPath).readAsString());
      expect(txt, isNotNull);
      expect(txt, contains('Video ready'));
      expect(txt, contains('Prompt: a red fox in snow'));
      expect(txt, contains('/videos/vid_done.mp4'));
      expect(txt, isNot(contains('{"path"')));
      await drainSnackBar(tester);
    },
  );

  testWidgets('conversation batch export includes the video summary', (
    tester,
  ) async {
    final mdPath = p.join(tempDir.path, 'batch.md');
    final picker = _FakeFilePicker(<String>[mdPath]);
    FilePicker.platform = picker;
    final seed = await seedVideoTurn();
    final messages = chatService.getMessages(seed.conversation.id);
    await pumpHost(
      tester,
      exportMessage: seed.assistantMessage,
      batch: true,
      bundle: ChatExportBundle(
        conversation: seed.conversation,
        messages: messages,
      ),
    );
    expect(find.text('Batch Markdown'), findsOneWidget);
    await tester.tap(find.text('Batch Markdown'));
    await settleIo(tester);
    // Desktop batch export asks for a directory, then writes the markdown.
    final files = Directory(tempDir.path)
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.md'))
        .toList();
    final content = files.isNotEmpty
        ? await tester.runAsync(() => files.first.readAsString())
        : picker.capturedBytes.isNotEmpty
        ? picker.capturedBytes.last
        : null;
    expect(content, isNotNull);
    expect(content, contains('Video ready'));
    expect(content, contains('Prompt: a red fox in snow'));
    expect(content, isNot(contains('{"path"')));
    await drainSnackBar(tester);
  });
}
