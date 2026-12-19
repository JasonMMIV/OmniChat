// Composer video chip gate (OmniChat plan §5.6.3 / §5.8.1): controller video
// detection (including pending files), warning chip, and the four-locale ARB
// keys added with the media feature.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:OmniChat/core/models/chat_input_data.dart';
import 'package:OmniChat/core/providers/assistant_provider.dart';
import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/features/home/widgets/chat_input_bar.dart';
import 'package:OmniChat/l10n/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('controller detects video docs including pending files', () {
    final controller = ChatInputBarController();
    expect(controller.hasVideoAttachments, isFalse);
    expect(controller.hasAudioAttachments, isFalse);

    final temp = Directory.systemTemp.createTempSync('omnichat_video_chip_');
    addTearDown(() {
      try {
        temp.deleteSync(recursive: true);
      } catch (_) {}
    });
    final video = File('${temp.path}/clip.mp4')..writeAsBytesSync([1, 2, 3]);
    controller.addFiles(<DocumentAttachment>[
      DocumentAttachment(
        path: video.path,
        fileName: 'clip.mp4',
        mime: 'video/mp4',
      ),
    ]);
    expect(controller.hasVideoAttachments, isTrue);
    expect(controller.hasAudioAttachments, isFalse);
    controller.clearFiles();
    expect(controller.hasVideoAttachments, isFalse);
  });

  Future<void> pumpBar(
    WidgetTester tester, {
    required ChatInputBarController controller,
    required bool videoInputSupported,
  }) async {
    final text = TextEditingController();
    addTearDown(text.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => SettingsProvider()),
          ChangeNotifierProvider(create: (_) => AssistantProvider()),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ChatInputBar(
              controller: text,
              mediaController: controller,
              loading: false,
              videoInputSupported: videoInputSupported,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('video chip shows a warning tooltip when unsupported', (
    tester,
  ) async {
    final temp = Directory.systemTemp.createTempSync('omnichat_video_chip_');
    addTearDown(() {
      try {
        temp.deleteSync(recursive: true);
      } catch (_) {}
    });
    final video = File('${temp.path}/clip.mp4')..writeAsBytesSync([1, 2, 3]);
    final controller = ChatInputBarController();
    await pumpBar(tester, controller: controller, videoInputSupported: false);
    controller.addFiles(<DocumentAttachment>[
      DocumentAttachment(
        path: video.path,
        fileName: 'clip.mp4',
        mime: 'video/mp4',
      ),
    ]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('clip.mp4'), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
    expect(
      find.byTooltip(
        'This model or provider cannot receive video attachments.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('supported video chip renders without a warning', (tester) async {
    final temp = Directory.systemTemp.createTempSync('omnichat_video_chip_');
    addTearDown(() {
      try {
        temp.deleteSync(recursive: true);
      } catch (_) {}
    });
    final video = File('${temp.path}/clip.mp4')..writeAsBytesSync([1, 2, 3]);
    final controller = ChatInputBarController();
    await pumpBar(tester, controller: controller, videoInputSupported: true);
    controller.addFiles(<DocumentAttachment>[
      DocumentAttachment(
        path: video.path,
        fileName: 'clip.mp4',
        mime: 'video/mp4',
      ),
    ]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('clip.mp4'), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber_rounded), findsNothing);
  });

  test('new media l10n keys exist in every supported locale', () async {
    for (final locale in AppLocalizations.supportedLocales) {
      final l10n = await AppLocalizations.delegate.load(locale);
      final values = <String>[
        l10n.modelDetailSheetNativeVideoTool,
        l10n.modelDetailSheetNativeVideoToolDescription,
        l10n.attachmentVideoNotSupportedByModel,
        l10n.unsupportedVideoInputBlocked,
        l10n.attachmentErrorVideoTooLarge,
        l10n.attachmentErrorInlineMediaTooLarge,
        l10n.attachmentErrorVideoUnsupportedFormat,
        l10n.attachmentErrorInlineAudioTooLarge,
        l10n.attachmentErrorAudioTooLarge,
        l10n.attachmentErrorUploadFailed,
        l10n.videoRequiresOpenAiKeyNotice,
        l10n.videoToolsConflictNotice,
        l10n.responsesMediaCustomOverrideConflict,
        l10n.videoAttachmentLabel,
      ];
      for (final value in values) {
        expect(value.trim(), isNotEmpty, reason: locale.toString());
      }
      expect(l10n.unsupportedVideoInputBlocked, isNot(contains('{')));
    }
  });
}
