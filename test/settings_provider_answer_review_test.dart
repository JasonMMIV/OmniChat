// Answer Review v1 — settings tests (docs/answer_review_plan.md §11.4).
import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:OmniChat/core/models/answer_review.dart';
import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/agent/answer_review.dart';
import 'package:OmniChat/core/services/backup/backup_preferences.dart'
    as backup;

/// 建立已載入完成的真實 SettingsProvider（_load 完成後會 notifyListeners）。
Future<SettingsProvider> _loadedProvider() async {
  final sp = SettingsProvider();
  final done = Completer<void>();
  void listener() {
    if (!done.isCompleted) done.complete();
  }

  sp.addListener(listener);
  await done.future.timeout(const Duration(seconds: 10));
  sp.removeListener(listener);
  return sp;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  test('defaults to off', () async {
    final sp = await _loadedProvider();
    expect(sp.answerReviewMode, AnswerReviewMode.off);
  });

  test('invalid persisted value falls back to off', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'answer_review_v1': 'bogus',
    });
    final sp = await _loadedProvider();
    expect(sp.answerReviewMode, AnswerReviewMode.off);
  });

  test('setter persists across provider instances', () async {
    final sp = await _loadedProvider();
    await sp.setAnswerReviewMode(AnswerReviewMode.smart);
    expect(sp.answerReviewMode, AnswerReviewMode.smart);

    final sp2 = await _loadedProvider();
    expect(sp2.answerReviewMode, AnswerReviewMode.smart);

    await sp2.setAnswerReviewMode(AnswerReviewMode.always);
    final sp3 = await _loadedProvider();
    expect(sp3.answerReviewMode, AnswerReviewMode.always);
  });

  test('setAnswerReviewMode with the same value is a no-op', () async {
    final sp = await _loadedProvider();
    var notifications = 0;
    void listener() => notifications++;
    sp.addListener(listener);
    await sp.setAnswerReviewMode(AnswerReviewMode.off);
    sp.removeListener(listener);
    expect(notifications, 0);
  });

  test('copyWith overrides and preserves the mode', () async {
    final sp = await _loadedProvider();
    final copy = sp.copyWith(answerReviewMode: AnswerReviewMode.always);
    expect(copy.answerReviewMode, AnswerReviewMode.always);
    expect(sp.answerReviewMode, AnswerReviewMode.off);

    final keep = sp.copyWith();
    expect(keep.answerReviewMode, AnswerReviewMode.off);
  });

  test(
    'answer_review_v1 is NOT device-local: it travels with backups',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'answer_review_v1': 'always',
      });
      final async = await backup.SharedPreferencesAsync.instance;
      final snapshot = await async.snapshot();
      expect(snapshot['answer_review_v1'], 'always');
    },
  );

  group('Answer Review v2 model / prompt / thinking settings', () {
    test(
      'defaults: model null, prompt default, thinking enabled true',
      () async {
        final sp = await _loadedProvider();
        expect(sp.answerReviewModelProvider, isNull);
        expect(sp.answerReviewModelId, isNull);
        expect(
          sp.answerReviewPrompt,
          SettingsProvider.defaultAnswerReviewPrompt,
        );
        expect(sp.answerReviewThinkingEnabled, isTrue);
        expect(sp.answerReviewThinkingBudgetFor(32000), 32000);
      },
    );

    test('setters persist, reset restores defaults, and thinking toggle controls budget', () async {
      final sp = await _loadedProvider();
      await sp.setAnswerReviewModel('p1', 'claude-sonnet');
      await sp.setAnswerReviewPrompt('Custom review prompt {{draft}}');
      await sp.setAnswerReviewThinkingEnabled(false);

      final sp2 = await _loadedProvider();
      expect(sp2.answerReviewModelProvider, 'p1');
      expect(sp2.answerReviewModelId, 'claude-sonnet');
      expect(sp2.answerReviewPrompt, 'Custom review prompt {{draft}}');
      expect(sp2.answerReviewThinkingEnabled, isFalse);
      expect(sp2.answerReviewThinkingBudgetFor(32000), 0);

      await sp2.resetAnswerReviewModel();
      await sp2.resetAnswerReviewPrompt();
      await sp2.resetAnswerReviewThinkingEnabled();

      final sp3 = await _loadedProvider();
      expect(sp3.answerReviewModelProvider, isNull);
      expect(sp3.answerReviewModelId, isNull);
      expect(
        sp3.answerReviewPrompt,
        SettingsProvider.defaultAnswerReviewPrompt,
      );
      expect(sp3.answerReviewThinkingEnabled, isTrue);
      expect(sp3.answerReviewThinkingBudgetFor(16000), 16000);
    });

    test('clearSelectionsForModel / clearSelectionsForProvider / removeProviderConfig clear reviewer model', () async {
      final sp = await _loadedProvider();
      await sp.setProviderConfig(
        'p1',
        ProviderConfig(
          id: 'p1',
          enabled: true,
          name: 'P1',
          apiKey: 'k',
          baseUrl: 'https://example.com',
          models: const ['m1', 'm2'],
        ),
      );
      await sp.setAnswerReviewModel('p1', 'm1');
      await sp.clearSelectionsForModel('p1', 'm1');
      expect(sp.answerReviewModelProvider, isNull);
      expect(sp.answerReviewModelId, isNull);

      await sp.setAnswerReviewModel('p1', 'm2');
      await sp.clearSelectionsForProvider('p1');
      expect(sp.answerReviewModelProvider, isNull);
      expect(sp.answerReviewModelId, isNull);

      await sp.setAnswerReviewModel('p1', 'm2');
      await sp.removeProviderConfig('p1');
      expect(sp.answerReviewModelProvider, isNull);
      expect(sp.answerReviewModelId, isNull);
    });

    test('copyWith and backups include all v2 answer review keys', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'answer_review_v1': 'smart',
        'answer_review_model_v1': 'p1::m1',
        'answer_review_prompt_v1': 'Custom prompt',
        'answer_review_thinking_enabled_v1': false,
      });
      final async = await backup.SharedPreferencesAsync.instance;
      final snapshot = await async.snapshot();
      expect(snapshot['answer_review_model_v1'], 'p1::m1');
      expect(snapshot['answer_review_prompt_v1'], 'Custom prompt');
      expect(snapshot['answer_review_thinking_enabled_v1'], isFalse);

      final sp = await _loadedProvider();
      final copy = sp.copyWith(
        answerReviewModelProvider: 'p2',
        answerReviewModelId: 'm2',
        answerReviewPrompt: 'Override',
        answerReviewThinkingEnabled: true,
      );
      expect(copy.answerReviewModelProvider, 'p2');
      expect(copy.answerReviewModelId, 'm2');
      expect(copy.answerReviewPrompt, 'Override');
      expect(copy.answerReviewThinkingEnabled, isTrue);
    });

    test('resolveAnswerReviewConfig handles mode=off, fallbacks, same-model fast path, and reviewThinkingBudget', () async {
      final sp = await _loadedProvider();
      await sp.setProviderConfig(
        'main-p',
        ProviderConfig(
          id: 'main-p',
          enabled: true,
          name: 'Main',
          apiKey: 'k1',
          baseUrl: 'https://example.invalid',
          providerType: ProviderKind.openai,
          models: const ['m1'],
        ),
      );
      await sp.setProviderConfig(
        'rev-p',
        ProviderConfig(
          id: 'rev-p',
          enabled: true,
          name: 'Reviewer',
          apiKey: 'k2',
          baseUrl: 'https://example.invalid',
          providerType: ProviderKind.openai,
          models: const ['r1'],
        ),
      );
      await sp.setAnswerReviewModel('rev-p', 'r1');

      var windowLookups = 0;
      var unavailableCalls = 0;

      // 1. mode == off skips window lookup and fallback warning completely.
      await sp.setAnswerReviewMode(AnswerReviewMode.off);
      final offCfg = await resolveAnswerReviewConfig(
        settings: sp,
        enableAnswerReview: true,
        streamOutput: true,
        mainProviderKey: 'main-p',
        mainModelId: 'm1',
        resolveContextWindow: (_, __) async {
          windowLookups++;
          return 128000;
        },
        onReviewerUnavailable: (_, __) => unavailableCalls++,
      );
      expect(offCfg.enabled, isFalse);
      expect(windowLookups, 0);
      expect(unavailableCalls, 0);

      // 2. Non-streaming or enableAnswerReview=false also skips resolution.
      await sp.setAnswerReviewMode(AnswerReviewMode.smart);
      final nonStream = await resolveAnswerReviewConfig(
        settings: sp,
        enableAnswerReview: true,
        streamOutput: false,
        mainProviderKey: 'main-p',
        mainModelId: 'm1',
        resolveContextWindow: (_, __) async {
          windowLookups++;
          return 128000;
        },
        onReviewerUnavailable: (_, __) => unavailableCalls++,
      );
      expect(nonStream.enabled, isFalse);
      expect(windowLookups, 0);

      // 3. Cross-model enabled: resolves window & reviewThinkingBudget (single source of truth).
      await sp.setAnswerReviewThinkingEnabled(false);
      final crossCfg = await resolveAnswerReviewConfig(
        settings: sp,
        enableAnswerReview: true,
        streamOutput: true,
        mainProviderKey: 'main-p',
        mainModelId: 'm1',
        assistantThinkingBudget: 16000,
        resolveContextWindow: (_, __) async {
          windowLookups++;
          return 64000;
        },
        onReviewerUnavailable: (_, __) => unavailableCalls++,
      );
      expect(crossCfg.enabled, isTrue);
      expect(crossCfg.reviewerConfig?.id, 'rev-p');
      expect(crossCfg.reviewerModelId, 'r1');
      expect(crossCfg.reviewerContextWindowTokens, 64000);
      expect(crossCfg.reviewThinkingBudget, 0);
      expect(windowLookups, 1);

      // Re-enable thinking -> follows assistant budget.
      await sp.setAnswerReviewThinkingEnabled(true);
      final crossThinkingOn = await resolveAnswerReviewConfig(
        settings: sp,
        enableAnswerReview: true,
        streamOutput: true,
        mainProviderKey: 'main-p',
        mainModelId: 'm1',
        assistantThinkingBudget: 24576,
        resolveContextWindow: (_, __) async => 64000,
      );
      expect(crossThinkingOn.reviewThinkingBudget, 24576);

      // 4. Same provider+model fast path skips window lookup & leaves reviewerConfig null.
      await sp.setAnswerReviewModel('main-p', 'm1');
      windowLookups = 0;
      final sameCfg = await resolveAnswerReviewConfig(
        settings: sp,
        enableAnswerReview: true,
        streamOutput: true,
        mainProviderKey: 'main-p',
        mainModelId: 'm1',
        resolveContextWindow: (_, __) async {
          windowLookups++;
          return 128000;
        },
      );
      expect(sameCfg.reviewerConfig, isNull);
      expect(sameCfg.reviewerModelId, isNull);
      expect(windowLookups, 0);

      // 5. Disabled reviewer model falls back to same-model and fires onReviewerUnavailable.
      await sp.setAnswerReviewModel('rev-p', 'missing-model');
      final fallbackCfg = await resolveAnswerReviewConfig(
        settings: sp,
        enableAnswerReview: true,
        streamOutput: true,
        mainProviderKey: 'main-p',
        mainModelId: 'm1',
        resolveContextWindow: (_, __) async {
          windowLookups++;
          return 128000;
        },
        onReviewerUnavailable: (_, __) => unavailableCalls++,
      );
      expect(fallbackCfg.reviewerConfig, isNull);
      expect(unavailableCalls, 1);
      expect(windowLookups, 0);
    });
  });
}
