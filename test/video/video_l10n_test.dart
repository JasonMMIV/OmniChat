// All four ARB files must carry the same video-generation keys with non-empty
// copy; the generated English strings must include the documented labels.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:OmniChat/l10n/app_localizations_en.dart';

Map<String, dynamic> _arb(String name) {
  final file = File('lib/l10n/$name');
  expect(file.existsSync(), isTrue, reason: name);
  return (jsonDecode(file.readAsStringSync()) as Map).cast<String, dynamic>();
}

void main() {
  const files = <String>[
    'app_en.arb',
    'app_zh.arb',
    'app_zh_Hans.arb',
    'app_zh_Hant.arb',
  ];

  const requiredVideoKeys = <String>[
    'videoModelBadge',
    'videoComposerHintNoContext',
    'videoOptionAspectRatio',
    'videoOptionDuration',
    'videoOptionResolution',
    'videoOptionAuto',
    'videoOptionAutoFromFirstFrame',
    'videoInputModeTitle',
    'videoInputModeText',
    'videoInputModeFrames',
    'videoInputModeReferences',
    'videoFirstFrame',
    'videoLastFrame',
    'videoJobLocalQueued',
    'videoJobRemoteQueued',
    'videoJobGenerating',
    'videoJobSucceeded',
    'videoJobFailed',
    'videoJobCancelled',
    'videoJobInterrupted',
    'videoJobCancel',
    'videoJobRetryDownload',
    'videoJobRegenerate',
    'videoJobDelete',
    'videoJobPlay',
    'videoJobShare',
    'videoJobMore',
    'videoErrorAuth',
    'videoErrorQuota',
    'videoErrorRateLimit',
    'videoErrorFailed',
    'videoErrorRestoredInterrupted',
    'videoErrorTaskExpired',
    'videoProtocolLabel',
    'videoProtocolAuto',
    'videoProtocolArk',
    'videoProtocolRelayHint',
    'videoSaveAs',
    'videoShowInFolder',
    'videoLoadPrompt',
    'videoSendBlockedTextStreaming',
    'videoDocumentNotSupported',
    'videoFirstFrameRequired',
    'videoSourceTooLarge',
    'videoModelUnavailable',
    'videoImageNotSupported',
    'videoImageSlotFull',
    'videoReferenceLimit',
    'videoJobFileMissing',
    'videoConversationGenerating',
    'videoConversationDone',
  ];

  test(
    'every ARB file defines the required video keys with non-empty copy',
    () {
      final maps = <String, Map<String, dynamic>>{
        for (final name in files) name: _arb(name),
      };
      for (final name in files) {
        final map = maps[name]!;
        for (final key in requiredVideoKeys) {
          expect(map.containsKey(key), isTrue, reason: '$name missing $key');
          final value = map[key];
          expect(value, isA<String>(), reason: '$name $key is not a string');
          expect(
            (value as String).trim(),
            isNotEmpty,
            reason: '$name $key is empty',
          );
        }
      }
    },
  );

  test(
    'video keys are at parity across all locales (no english-only keys)',
    () {
      final english = _arb('app_en.arb');
      final englishVideoKeys = english.keys
          .where((key) => key.startsWith('video') && !key.startsWith('@'))
          .toSet();
      expect(englishVideoKeys, isNotEmpty);
      for (final name in files.skip(1)) {
        final map = _arb(name);
        final missing = englishVideoKeys
            .where((key) => !map.containsKey(key))
            .toList();
        expect(missing, isEmpty, reason: '$name missing video keys: $missing');
        final empty = englishVideoKeys
            .where((key) => (map[key]?.toString() ?? '').trim().isEmpty)
            .toList();
        expect(empty, isEmpty, reason: '$name has empty values: $empty');
      }
    },
  );

  test('generated English localization contains the video strings', () {
    final l10n = AppLocalizationsEn();
    expect(l10n.videoModelBadge, 'Video');
    expect(l10n.videoProtocolArk, 'Ark Video');
    expect(l10n.videoProtocolAuto, 'Auto');
    expect(l10n.videoJobRetryDownload, 'Retry download');
    expect(l10n.videoJobLocalQueued, 'Queued on this device');
    expect(l10n.videoJobRemoteQueued, 'Queued in the cloud');
    expect(l10n.videoOptionAutoFromFirstFrame, 'Auto (from first frame)');
    expect(l10n.videoErrorRestoredInterrupted, contains('interrupted'));
  });
}
