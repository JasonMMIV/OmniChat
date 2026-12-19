// VideoGenerationCard: state labels, progress, elapsed timer, actions
// (cancel / retry download / regenerate / delete / load prompt / copy) and the
// missing-file state.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/video/video_model_capabilities.dart';
import 'package:OmniChat/features/chat/widgets/video_generation_card.dart';
import 'package:OmniChat/l10n/app_localizations.dart';

class _CardSettings extends ChangeNotifier implements SettingsProvider {
  @override
  bool get hapticsOnCardTap => false;

  @override
  ProviderConfig getProviderConfig(String key, {String? defaultName}) =>
      throw StateError('no provider in card test');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

VideoGenerationUIPart _part({
  VideoJobState state = VideoJobState.running,
  String? resultPath,
  String? posterPath,
  String? taskId,
  int? progress,
  VideoGenerationError? error,
  int? createdAtMs,
  List<VideoGenerationInput> inputRoles = const <VideoGenerationInput>[],
  String prompt = 'a red fox in snow',
  VideoGenerationOptions options = const VideoGenerationOptions(
    aspectRatio: '16:9',
    durationSec: 5,
    resolution: '720p',
    mode: 'text',
    modelName: 'seedance-2-5',
  ),
}) => VideoGenerationUIPart(
  messageId: 'a1',
  jobId: 'job-1',
  status: videoPartStatusForState(state),
  jobState: state,
  userMessageId: 'u1',
  prompt: prompt,
  modelId: 'doubao-seedance-2-5-260628',
  providerKey: 'ark',
  options: options,
  inputRoles: inputRoles,
  resultPath: resultPath,
  posterPath: posterPath,
  error: error,
  progress: progress,
  taskId: taskId,
  createdAtMs: createdAtMs,
  updatedAtMs: createdAtMs,
  modelName: 'seedance-2-5',
);

Future<void> _pumpCard(
  WidgetTester tester,
  VideoGenerationUIPart part, {
  VoidCallback? onCancel,
  VoidCallback? onRetryDownload,
  VoidCallback? onRegenerate,
  VoidCallback? onDelete,
  VoidCallback? onLoadPrompt,
  Future<bool> Function(String path)? fileExists,
}) async {
  final settings = _CardSettings();
  addTearDown(settings.dispose);
  await tester.pumpWidget(
    ChangeNotifierProvider<SettingsProvider>.value(
      value: settings,
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: VideoGenerationCard(
              part: part,
              onCancel: onCancel,
              onRetryDownload: onRetryDownload,
              onRegenerate: onRegenerate,
              onDelete: onDelete,
              onLoadPrompt: onLoadPrompt,
              fileExists: fileExists,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('shows the normalized label for every job state', (tester) async {
    const expected = <VideoJobState, String>{
      VideoJobState.localQueued: 'Queued on this device',
      VideoJobState.submitting: 'Submitting…',
      VideoJobState.remoteQueued: 'Queued in the cloud',
      VideoJobState.running: 'Generating video…',
      VideoJobState.downloading: 'Downloading video…',
      VideoJobState.succeeded: 'Video ready',
      VideoJobState.failed: 'Generation failed',
      VideoJobState.cancelled: 'Generation cancelled',
      VideoJobState.interrupted: 'Generation interrupted',
    };
    for (final entry in expected.entries) {
      final part = entry.key == VideoJobState.succeeded
          ? _part(
              state: entry.key,
              resultPath: p.join(
                Directory.systemTemp.path,
                'omnichat_missing_video_${entry.key.name}.mp4',
              ),
            )
          : _part(state: entry.key);
      await _pumpCard(tester, part);
      if (entry.key == VideoJobState.cancelled) {
        // Cancelled appears twice: the status line and the error line.
        expect(find.text(entry.value), findsWidgets);
      } else {
        expect(find.text(entry.value), findsOneWidget, reason: entry.key.name);
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }
  });

  testWidgets('separates local and remote queue labels', (tester) async {
    await _pumpCard(tester, _part(state: VideoJobState.localQueued));
    expect(find.text('Queued on this device'), findsOneWidget);
    expect(find.text('Queued in the cloud'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await _pumpCard(tester, _part(state: VideoJobState.remoteQueued));
    expect(find.text('Queued in the cloud'), findsOneWidget);
  });

  testWidgets('shows a determinate progress bar only for valid progress', (
    tester,
  ) async {
    await _pumpCard(tester, _part(state: VideoJobState.running, progress: 42));
    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, closeTo(0.42, 0.001));
    await tester.pumpWidget(const SizedBox.shrink());

    await _pumpCard(tester, _part(state: VideoJobState.running));
    expect(find.byType(LinearProgressIndicator), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());

    await _pumpCard(tester, _part(state: VideoJobState.running, progress: 150));
    expect(find.byType(LinearProgressIndicator), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('cancel is offered only while active and calls the callback', (
    tester,
  ) async {
    var cancelled = 0;
    await _pumpCard(
      tester,
      _part(state: VideoJobState.running),
      onCancel: () => cancelled++,
    );
    await tester.tap(find.text('Cancel'));
    expect(cancelled, 1);
    await tester.pumpWidget(const SizedBox.shrink());

    await _pumpCard(
      tester,
      _part(state: VideoJobState.cancelled),
      onCancel: () => cancelled++,
    );
    expect(find.text('Cancel'), findsNothing);
  });

  testWidgets('shows elapsed seconds for active jobs only', (tester) async {
    final createdAt = DateTime.now().millisecondsSinceEpoch - 3200;
    await _pumpCard(
      tester,
      _part(state: VideoJobState.running, createdAtMs: createdAt),
    );
    expect(find.text('3s'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());

    await _pumpCard(
      tester,
      _part(state: VideoJobState.cancelled, createdAtMs: createdAt),
    );
    expect(find.text('3s'), findsNothing);
  });

  testWidgets('retry download requires a saved taskId and calls back', (
    tester,
  ) async {
    var retried = 0;
    await _pumpCard(
      tester,
      _part(
        state: VideoJobState.failed,
        taskId: 'task-1',
        error: const VideoGenerationError(code: 'video_timeout'),
      ),
      onRetryDownload: () => retried++,
      onRegenerate: () {},
    );
    expect(find.text('Retry download'), findsOneWidget);
    await tester.tap(find.text('Retry download'));
    expect(retried, 1);
    await tester.pumpWidget(const SizedBox.shrink());

    await _pumpCard(
      tester,
      _part(state: VideoJobState.failed),
      onRetryDownload: () => retried++,
    );
    expect(find.text('Retry download'), findsNothing);
  });

  testWidgets('regenerate confirms billing before calling back', (
    tester,
  ) async {
    var regenerated = 0;
    await _pumpCard(
      tester,
      _part(state: VideoJobState.failed),
      onRegenerate: () => regenerated++,
    );
    await tester.tap(find.text('Generate again'));
    await tester.pumpAndSettle();
    expect(
      find.text('Generating again starts a new job and may be billed again.'),
      findsOneWidget,
    );
    expect(regenerated, 0);
    await tester.tap(find.widgetWithText(FilledButton, 'Generate again'));
    await tester.pumpAndSettle();
    expect(regenerated, 1);
  });

  testWidgets('maps error codes to friendly copy', (tester) async {
    const cases = <String, String>{
      'video_auth': 'Video authentication failed. Check the provider API key.',
      'video_quota': 'Video quota or balance is insufficient.',
      'video_rate_limit':
          'Video rate limit reached. Wait a moment and try again.',
      'video_provider_failed': 'Video generation failed.',
      'model_unavailable':
          'This video model is unavailable. Check provider settings.',
      'task_expired': 'The remote video task has expired.',
    };
    for (final entry in cases.entries) {
      await _pumpCard(
        tester,
        _part(
          state: VideoJobState.failed,
          error: VideoGenerationError(code: entry.key),
        ),
      );
      expect(find.text(entry.value), findsOneWidget, reason: entry.key);
    }
    await _pumpCard(
      tester,
      _part(
        state: VideoJobState.interrupted,
        error: const VideoGenerationError(code: 'restored_interrupted'),
      ),
    );
    expect(
      find.text(
        'This generation was interrupted when the app closed. Generate again to retry.',
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'succeeded card with local files shows desktop actions and the More sheet',
    (tester) async {
      const videoPath = '/virtual/videos/vid_1.mp4';
      late String? copiedText;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copiedText = ((call.arguments as Map)['text'] ?? '').toString();
        }
        return null;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(SystemChannels.platform, null);
      });

      var loadPrompt = 0;
      var deleted = 0;
      await _pumpCard(
        tester,
        _part(
          state: VideoJobState.succeeded,
          resultPath: videoPath,
          taskId: 'task-1',
        ),
        onLoadPrompt: () => loadPrompt++,
        onDelete: () => deleted++,
        fileExists: (path) async => true,
      );
      expect(
        find.text('The local video file is no longer available.'),
        findsNothing,
      );
      expect(find.text('Play'), findsOneWidget);
      expect(find.text('Save as…'), findsOneWidget);
      expect(find.text('Show in folder'), findsOneWidget);
      expect(find.text('More'), findsOneWidget);

      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      expect(find.text('Copy prompt'), findsOneWidget);
      expect(find.text('Load prompt to edit'), findsOneWidget);
      expect(find.text('Generate again'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);

      await tester.tap(find.text('Copy prompt'));
      await tester.pumpAndSettle();
      expect(copiedText, 'a red fox in snow');

      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Load prompt to edit'));
      await tester.pumpAndSettle();
      expect(loadPrompt, 1);

      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Delete video?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(deleted, 1);
      // Drain the copy-prompt snackbar timer and its exit animation.
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'succeeded card with a missing file shows the missing notice instead of a broken player',
    (tester) async {
      final missingPath = p.join(
        Directory.systemTemp.path,
        'omnichat_definitely_missing_${DateTime.now().microsecondsSinceEpoch}.mp4',
      );
      await _pumpCard(
        tester,
        _part(state: VideoJobState.succeeded, resultPath: missingPath),
        fileExists: (path) async => false,
      );
      expect(
        find.text('The local video file is no longer available.'),
        findsOneWidget,
      );
      expect(find.text('Play'), findsNothing);
      expect(find.text('Save as…'), findsNothing);
    },
  );

  testWidgets('expanded prompt shows source roles and budget chip', (
    tester,
  ) async {
    await _pumpCard(
      tester,
      _part(
        state: VideoJobState.running,
        inputRoles: const <VideoGenerationInput>[
          VideoGenerationInput(
            role: VideoSourceRole.firstFrame,
            path: '/tmp/first.png',
            sizeBytes: 2 * 1024 * 1024,
          ),
        ],
        options: const VideoGenerationOptions(
          aspectRatio: 'adaptive',
          durationSec: 5,
          resolution: '720p',
          mode: 'frames',
        ),
      ),
    );
    expect(find.text('First/last frames'), findsOneWidget);
    expect(find.text('Auto'), findsOneWidget);
    expect(find.text('2.0 / 20.0 MB'), findsOneWidget);
    expect(find.text('First frame · first.png'), findsNothing);
    await tester.tap(find.text('Prompt'));
    await tester.pump();
    expect(find.text('First frame · first.png'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
