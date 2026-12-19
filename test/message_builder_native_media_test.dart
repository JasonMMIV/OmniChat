// Message builder: Responses `_native_media` descriptors, last-only contract
// and planner-video path filtering (OmniChat plan §5.3.2 / §5.8.1).

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:OmniChat/core/models/provider_oauth.dart';
import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/api/native_input_policy.dart';
import 'package:OmniChat/core/services/chat/chat_service.dart';
import 'package:OmniChat/features/home/services/message_builder_service.dart';

class _StubChatService extends ChangeNotifier implements ChatService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<BuildContext> _pumpContext(WidgetTester tester) async {
  late BuildContext captured;
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) {
          captured = context;
          return const SizedBox.shrink();
        },
      ),
    ),
  );
  return captured;
}

ProviderConfig _responsesAstraConfig() => ProviderConfig(
  id: 'openai',
  enabled: true,
  name: 'openai',
  apiKey: 'sk-test',
  baseUrl: 'https://api.openai.com/v1',
  providerType: ProviderKind.openai,
  useResponseApi: true,
  models: const ['gpt-6.3-astra'],
  modelOverrides: const {
    'gpt-6.3-astra': {
      'input': ['text', 'audio', 'video', 'pdf'],
      'output': ['text'],
      'inputV': 2,
    },
  },
);

ProviderConfig _geminiOfficialConfig() => ProviderConfig(
  id: 'google',
  enabled: true,
  name: 'google',
  apiKey: 'test-key',
  baseUrl: 'https://generativelanguage.googleapis.com/v1beta',
  providerType: ProviderKind.google,
  models: const ['gemini-2.5-flash'],
  modelOverrides: const {
    'gemini-2.5-flash': {
      'input': ['text', 'audio', 'video', 'pdf'],
      'output': ['text'],
      'inputV': 2,
    },
  },
);

ProviderConfig _claudeOfficialConfig() => ProviderConfig(
  id: 'claude',
  enabled: true,
  name: 'claude',
  apiKey: 'test-key',
  baseUrl: 'https://api.anthropic.com/v1',
  providerType: ProviderKind.claude,
  models: const ['claude-sonnet-4-5'],
  modelOverrides: const {
    'claude-sonnet-4-5': {
      'input': ['text', 'audio', 'video', 'pdf'],
      'output': ['text'],
      'inputV': 2,
    },
  },
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Responses Astra emits _native_media on the last user only', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final context = await _pumpContext(tester);
    await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('omnichat_builder_');
      addTearDown(() async {
        if (await dir.exists()) await dir.delete(recursive: true);
      });
      final audio = File('${dir.path}${Platform.pathSeparator}audio.wav');
      final video = File('${dir.path}${Platform.pathSeparator}clip.mp4');
      final pdf = File('${dir.path}${Platform.pathSeparator}brief.pdf');
      await audio.writeAsBytes([1, 2, 3, 4]);
      await video.writeAsBytes([5, 6, 7, 8]);
      await pdf.writeAsBytes('%PDF-1.7 fake'.codeUnits);

      final service = MessageBuilderService(
        chatService: _StubChatService(),
        contextProvider: context,
      );
      final settings = SettingsProvider();
      final policy = resolveNativeInputPolicyForConfig(
        _responsesAstraConfig(),
        'gpt-6.3-astra',
      );
      expect(policy.nativeAudio, isTrue);
      expect(policy.nativeVideo, isTrue);

      final apiMessages = <Map<String, dynamic>>[
        <String, dynamic>{
          'role': 'user',
          'content': 'older [file:${audio.path}|audio.wav|audio/wav]',
        },
        <String, dynamic>{'role': 'assistant', 'content': 'ok'},
        <String, dynamic>{
          'role': 'user',
          'content':
              'listen [file:${audio.path}|audio.wav|audio/wav] '
              '[file:${video.path}|clip.mp4|video/mp4] '
              '[file:${pdf.path}|brief.pdf|application/pdf]',
        },
      ];

      final paths = await service.processUserMessagesForApi(
        apiMessages,
        settings,
        null,
        nativePolicy: policy,
      );

      // Historical user never carries _native_media (last-only contract).
      expect(apiMessages[0].containsKey('_native_media'), isFalse);
      final media = apiMessages[2]['_native_media'] as List;
      expect(media, <Map<String, dynamic>>[
        <String, dynamic>{
          'path': audio.path,
          'name': 'audio.wav',
          'mime': 'audio/wav',
          'kind': 'audio',
        },
        <String, dynamic>{
          'path': video.path,
          'name': 'clip.mp4',
          'mime': 'video/mp4',
          'kind': 'video',
        },
      ]);
      // Responses audio/PDF: PDF stays in `_native_input`, audio does NOT.
      final nativeInput = apiMessages[2]['_native_input'] as Map;
      expect(nativeInput['protocol'], 'responses');
      final parts = (nativeInput['parts'] as List).cast<Map>();
      expect(parts.any((p) => p['type'] == 'input_file'), isTrue);
      expect(parts.any((p) => p['type'] == 'input_audio'), isFalse);
      final attachments = (apiMessages[2]['_attachments'] as List).cast<Map>();
      expect(attachments.map((a) => a['type']).toList(), [
        'pdf',
        'audio',
        'video',
      ]);
      // Responses hosted video must not leak into the planner path.
      expect(paths, isNot(contains(video.path)));
      expect(apiMessages[2]['content'], contains('listen'));
    });
  });

  testWidgets(
    'native-only Responses turn keeps an empty body (no placeholder)',
    (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final context = await _pumpContext(tester);
      await tester.runAsync(() async {
        final dir = await Directory.systemTemp.createTemp('omnichat_builder_');
        addTearDown(() async {
          if (await dir.exists()) await dir.delete(recursive: true);
        });
        final audio = File('${dir.path}${Platform.pathSeparator}only.wav');
        await audio.writeAsBytes([1, 2, 3, 4]);
        final service = MessageBuilderService(
          chatService: _StubChatService(),
          contextProvider: context,
        );
        final settings = SettingsProvider();
        final policy = resolveNativeInputPolicyForConfig(
          _responsesAstraConfig(),
          'gpt-6.3-astra',
        );
        final apiMessages = <Map<String, dynamic>>[
          <String, dynamic>{
            'role': 'user',
            'content': '[file:${audio.path}|only.wav|audio/wav]',
          },
        ];
        await service.processUserMessagesForApi(
          apiMessages,
          settings,
          null,
          nativePolicy: policy,
        );
        expect(apiMessages[0]['content'], '');
        expect((apiMessages[0]['_native_media'] as List), hasLength(1));
      });
    },
  );

  testWidgets('Gemini native video keeps the video path for the planner', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final context = await _pumpContext(tester);
    await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('omnichat_builder_');
      addTearDown(() async {
        if (await dir.exists()) await dir.delete(recursive: true);
      });
      final video = File('${dir.path}${Platform.pathSeparator}clip.mp4');
      await video.writeAsBytes([1, 2, 3, 4]);
      final service = MessageBuilderService(
        chatService: _StubChatService(),
        contextProvider: context,
      );
      final settings = SettingsProvider();
      final policy = resolveNativeInputPolicyForConfig(
        _geminiOfficialConfig(),
        'gemini-2.5-flash',
      );
      expect(policy.nativeVideo, isTrue);
      final apiMessages = <Map<String, dynamic>>[
        <String, dynamic>{
          'role': 'user',
          'content': 'watch [file:${video.path}|clip.mp4|video/mp4]',
        },
      ];
      final paths = await service.processUserMessagesForApi(
        apiMessages,
        settings,
        null,
        nativePolicy: policy,
      );
      expect(paths, contains(video.path));
      expect(apiMessages[0].containsKey('_native_media'), isFalse);
    });
  });

  testWidgets('unsupported policy removes video paths from the planner', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final context = await _pumpContext(tester);
    await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('omnichat_builder_');
      addTearDown(() async {
        if (await dir.exists()) await dir.delete(recursive: true);
      });
      final video = File('${dir.path}${Platform.pathSeparator}clip.mp4');
      await video.writeAsBytes([1, 2, 3, 4]);
      final service = MessageBuilderService(
        chatService: _StubChatService(),
        contextProvider: context,
      );
      final settings = SettingsProvider();
      final claudePolicy = resolveNativeInputPolicyForConfig(
        _claudeOfficialConfig(),
        'claude-sonnet-4-5',
      );
      expect(claudePolicy.nativeVideo, isFalse);
      final apiMessages = <Map<String, dynamic>>[
        <String, dynamic>{
          'role': 'user',
          'content': 'watch [file:${video.path}|clip.mp4|video/mp4]',
        },
      ];
      final claudePaths = await service.processUserMessagesForApi(
        apiMessages,
        settings,
        null,
        nativePolicy: claudePolicy,
      );
      expect(claudePaths, isEmpty);

      // AI Team disabled policy (nativeInputsEnabled false) also drops video.
      final aiTeamMessages = <Map<String, dynamic>>[
        <String, dynamic>{
          'role': 'user',
          'content': 'watch [file:${video.path}|clip.mp4|video/mp4]',
        },
      ];
      final teamPaths = await service.processUserMessagesForApi(
        aiTeamMessages,
        settings,
        null,
        nativePolicy: NativeInputPolicy.disabled,
      );
      expect(teamPaths, isEmpty);
    });
  });

  testWidgets('Responses OAuth policy (audio only) rejects video descriptors', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final context = await _pumpContext(tester);
    await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('omnichat_builder_');
      addTearDown(() async {
        if (await dir.exists()) await dir.delete(recursive: true);
      });
      final audio = File('${dir.path}${Platform.pathSeparator}audio.wav');
      final video = File('${dir.path}${Platform.pathSeparator}clip.mp4');
      await audio.writeAsBytes([1, 2, 3, 4]);
      await video.writeAsBytes([1, 2, 3, 4]);
      final cfg = ProviderConfig.oauthAccount(
        id: 'ChatGPT',
        name: 'ChatGPT',
        provider: OAuthProvider.chatgpt,
        credentials: const <String, dynamic>{},
        models: const ['gpt-6.3-astra'],
        modelOverrides: const {
          'gpt-6.3-astra': {
            'input': ['text', 'audio', 'video', 'pdf'],
            'output': ['text'],
            'inputV': 2,
          },
        },
      );
      final policy = resolveNativeInputPolicyForConfig(cfg, 'gpt-6.3-astra');
      expect(policy.nativeAudio, isTrue);
      expect(policy.nativeVideo, isFalse);
      final service = MessageBuilderService(
        chatService: _StubChatService(),
        contextProvider: context,
      );
      final apiMessages = <Map<String, dynamic>>[
        <String, dynamic>{
          'role': 'user',
          'content':
              'listen [file:${audio.path}|audio.wav|audio/wav] '
              '[file:${video.path}|clip.mp4|video/mp4]',
        },
      ];
      final paths = await service.processUserMessagesForApi(
        apiMessages,
        SettingsProvider(),
        null,
        nativePolicy: policy,
      );
      final media = (apiMessages[0]['_native_media'] as List).cast<Map>();
      expect(media, hasLength(1));
      expect(media.single['kind'], 'audio');
      expect(paths, isEmpty);
    });
  });
}
