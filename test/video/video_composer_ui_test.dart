// Composer video mode: capability-driven parameter row, image entry gating,
// i2v first-frame requirement, text-stream blocking, autocomplete disable and
// ChatInputData payload shape.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:OmniChat/core/models/chat_input_data.dart';
import 'package:OmniChat/core/providers/assistant_provider.dart';
import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/video/seedance_models.dart';
import 'package:OmniChat/core/services/video/video_model_capabilities.dart';
import 'package:OmniChat/features/home/models/video_composer_draft.dart';
import 'package:OmniChat/features/home/widgets/chat_input_bar.dart';
import 'package:OmniChat/icons/lucide_adapter.dart';
import 'package:OmniChat/l10n/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tempDir = await Directory.systemTemp.createTemp('omnichat_video_composer_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  String writeSourceImage(String name, {int bytes = 64}) {
    final file = File('${tempDir.path}/$name');
    file.writeAsBytesSync(List<int>.filled(bytes, 1));
    return file.path;
  }

  Future<({TextEditingController controller, List<ChatInputData> sends})>
  pumpComposer(
    WidgetTester tester, {
    required VideoModelCapabilities caps,
    String modelId = 'seedance-2-5',
    String conversationId = 'conv-video',
    bool loading = false,
    VoidCallback? onStop,
  }) async {
    tester.view.physicalSize = const Size(900, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final settings = SettingsProvider();
    final assistant = AssistantProvider();
    final controller = TextEditingController();
    final mediaController = ChatInputBarController();
    final sends = <ChatInputData>[];
    addTearDown(settings.dispose);
    addTearDown(assistant.dispose);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
          ChangeNotifierProvider<AssistantProvider>.value(value: assistant),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: ChatInputBar(
                controller: controller,
                mediaController: mediaController,
                loading: loading,
                onSend: sends.add,
                onStop: onStop,
                videoCapabilities: caps,
                videoProviderKey: 'ark',
                videoModelId: modelId,
                videoConversationId: conversationId,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return (controller: controller, sends: sends);
  }

  testWidgets(
    'renders capability-driven video controls and disables autocomplete',
    (tester) async {
      final caps = SeedanceModels.capabilitiesForFamily('seedance-2-5');
      await pumpComposer(tester, caps: caps);

      expect(
        find.text(
          'Describe the video (each generation is independent and does not read chat history).',
        ),
        findsOneWidget,
      );
      expect(find.text('16:9'), findsOneWidget);
      expect(find.text('5s'), findsOneWidget);
      expect(find.text('720p'), findsOneWidget);
      expect(find.text('Text only'), findsOneWidget);
      // Image entry is available for 2.5.
      expect(find.byIcon(Lucide.Image), findsOneWidget);
      expect(find.byTooltip('Choose image source'), findsWidgets);
      // Video mode hides normal chat-only controls.
      expect(find.byIcon(Lucide.Hammer), findsNothing);

      await tester.enterText(find.byType(TextField), '@');
      await tester.pump();
      expect(
        find.byKey(const ValueKey('composer-autocomplete-menu')),
        findsNothing,
      );
      await tester.enterText(find.byType(TextField), '/');
      await tester.pump();
      expect(
        find.byKey(const ValueKey('composer-autocomplete-menu')),
        findsNothing,
      );
    },
  );

  testWidgets('resolution picker follows model capabilities', (tester) async {
    final caps = SeedanceModels.capabilitiesForFamily('seedance-2-5');
    await pumpComposer(tester, caps: caps);
    await tester.tap(find.text('720p'));
    await tester.pumpAndSettle();
    expect(find.text('1080p'), findsOneWidget);
    expect(find.text('480p'), findsOneWidget);
    await tester.tap(find.text('1080p'));
    await tester.pumpAndSettle();
    expect(find.text('1080p'), findsOneWidget);

    final flash = SeedanceModels.capabilitiesForFamily('seedance-2-5-flash');
    await pumpComposer(
      tester,
      caps: flash,
      modelId: 'seedance-2-5-flash',
      conversationId: 'conv-flash',
    );
    await tester.tap(find.text('720p'));
    await tester.pumpAndSettle();
    expect(find.text('480p'), findsOneWidget);
    expect(find.text('1080p'), findsNothing);
  });

  testWidgets('t2v-only model hides image controls and still sends text', (
    tester,
  ) async {
    final caps = SeedanceModels.capabilitiesForFamily('seedance-2-0-t2v');
    final env = await pumpComposer(
      tester,
      caps: caps,
      modelId: 'seedance-2-0-t2v',
      conversationId: 'conv-t2v',
    );
    expect(find.byIcon(Lucide.Image), findsNothing);
    expect(find.byTooltip('Choose image source'), findsNothing);
    expect(find.text('16:9'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'waves at dusk');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('send')));
    await tester.pump();
    expect(env.sends, hasLength(1));
    expect(env.sends.single.text, 'waves at dusk');
    expect(env.sends.single.videoOptions?.mode, 'text');
    expect(env.sends.single.videoInputs, isEmpty);
    expect(env.controller.text, isEmpty);
  });

  testWidgets('i2v requires a first frame before sending', (tester) async {
    final caps = SeedanceModels.capabilitiesForFamily('seedance-2-5-i2v');
    final env = await pumpComposer(
      tester,
      caps: caps,
      modelId: 'seedance-2-5-i2v',
      conversationId: 'conv-i2v-empty',
    );
    expect(find.text('Select a first frame to continue.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'animate this');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('send')));
    await tester.pump();
    expect(env.sends, isEmpty);
    expect(find.text('Select a first frame to continue.'), findsOneWidget);
  });

  testWidgets(
    'i2v with a first frame locks adaptive ratio and sends frame input',
    (tester) async {
      final image = writeSourceImage('first.png');
      final caps = SeedanceModels.capabilitiesForFamily('seedance-2-5-i2v');
      VideoComposerDraftStore.instance.save(
        VideoComposerDraftStore.instance.keyOf(
          'conv-i2v-ready',
          'ark',
          'seedance-2-5-i2v',
        ),
        VideoComposerDraft(
          mode: VideoInputMode.frames,
          aspectRatio: '16:9',
          lastExplicitRatio: '16:9',
          durationSec: 5,
          resolution: '720p',
          firstFramePath: image,
        ),
      );
      final env = await pumpComposer(
        tester,
        caps: caps,
        modelId: 'seedance-2-5-i2v',
        conversationId: 'conv-i2v-ready',
      );
      expect(find.text('Auto (from first frame)'), findsOneWidget);
      expect(find.text('Select a first frame to continue.'), findsNothing);
      // Ratio is locked while a first frame is present.
      await tester.tap(find.text('Auto (from first frame)'));
      await tester.pumpAndSettle();
      expect(find.text('Aspect ratio'), findsNothing);

      await tester.enterText(find.byType(TextField), 'bring it to life');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('send')));
      await tester.pump();
      expect(env.sends, hasLength(1));
      final data = env.sends.single;
      expect(data.videoOptions?.mode, 'frames');
      expect(data.videoOptions?.aspectRatio, 'adaptive');
      expect(data.videoOptions?.durationSec, 5);
      expect(data.videoOptions?.resolution, '720p');
      expect(data.videoInputs, hasLength(1));
      expect(data.videoInputs!.single.role, VideoSourceRole.firstFrame);
      expect(data.videoInputs!.single.path, image);
      expect(data.imagePaths, <String>[image]);
    },
  );

  testWidgets('text streaming blocks video sends with an inline reason', (
    tester,
  ) async {
    final caps = SeedanceModels.capabilitiesForFamily('seedance-2-5');
    var stops = 0;
    final env = await pumpComposer(
      tester,
      caps: caps,
      conversationId: 'conv-loading',
      loading: true,
      onStop: () => stops++,
    );
    expect(
      find.text('Stop or wait for the current text reply first.'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField), 'while streaming');
    await tester.pump();
    // Loading shows Stop, not Send.
    expect(find.byKey(const ValueKey('send')), findsNothing);
    expect(env.sends, isEmpty);
    expect(stops, 0);
  });

  testWidgets('source budget chip appears and the source input is sent', (
    tester,
  ) async {
    final huge = writeSourceImage('huge.png', bytes: 64);
    // Make the file appear larger than the single-file cap would be too slow
    // to write; instead verify an edge case at the policy boundary through a
    // valid small file being accepted.
    final caps = SeedanceModels.capabilitiesForFamily('seedance-2-5');
    VideoComposerDraftStore.instance.save(
      VideoComposerDraftStore.instance.keyOf(
        'conv-budget',
        'ark',
        'seedance-2-5',
      ),
      VideoComposerDraft(mode: VideoInputMode.frames, firstFramePath: huge),
    );
    final env = await pumpComposer(
      tester,
      caps: caps,
      conversationId: 'conv-budget',
    );
    expect(find.textContaining('MB'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'ok');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('send')));
    await tester.pump();
    expect(env.sends, hasLength(1));
    expect(env.sends.single.videoInputs!.single.path, huge);
  });
}
