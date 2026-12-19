// Typed media error → localized user message mapping (OmniChat plan §5.6.2).

import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/services/api/inline_media_budget.dart';
import 'package:OmniChat/core/services/api/responses_media.dart';
import 'package:OmniChat/features/home/controllers/chat_actions.dart';

void main() {
  test('every Responses media error code maps to a user-facing message', () {
    const codes = <String>[
      ResponsesMediaError.unsupportedVideoConnection,
      ResponsesMediaError.unsupportedAudioConnection,
      ResponsesMediaError.videoRequiresOpenAiKey,
      ResponsesMediaError.audioEnableInput,
      ResponsesMediaError.videoEnableInput,
      ResponsesMediaError.inlineMediaTooLarge,
      ResponsesMediaError.inlineAudioTooLarge,
      ResponsesMediaError.videoTooLarge,
      ResponsesMediaError.audioTooLarge,
      ResponsesMediaError.unsupportedAudioFormat,
      ResponsesMediaError.customOverrideConflict,
      ResponsesMediaError.videoToolsConflict,
      ResponsesMediaError.conversationUnsupported,
      ResponsesMediaError.toolChoiceConflict,
      ResponsesMediaError.fileUnreadable,
      ResponsesMediaError.filesUploadFailed,
    ];
    for (final code in codes) {
      final text = responsesMediaErrorText(null, ResponsesMediaError(code));
      expect(text, isNotNull, reason: code);
      expect(text!.trim(), isNotEmpty, reason: code);
      // Never surface the raw wire code.
      expect(text, isNot(contains(code)), reason: code);
    }
  });

  test('planner media errors and unrelated errors', () {
    expect(
      responsesMediaErrorText(
        null,
        const InlineMediaBudgetExceededException(
          requiredBytes: 10,
          budgetBytes: 5,
        ),
      ),
      contains('24 MB'),
    );
    expect(
      responsesMediaErrorText(
        null,
        const InlineMediaUnreadableException('cl.mp4'),
      ),
      isNotEmpty,
    );
    expect(responsesMediaErrorText(null, StateError('unrelated')), isNull);
  });
}
