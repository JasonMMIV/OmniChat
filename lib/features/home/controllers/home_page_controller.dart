import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:permission_handler/permission_handler.dart';

import '../../../core/models/answer_review.dart';
import '../../../core/models/chat_input_data.dart';
import '../../../core/services/chat/turn_queue/turn_queue.dart';
import '../../../core/models/chat_message.dart';
import '../../../core/models/context_checkpoint.dart';
import '../../../core/models/conversation.dart';
import '../../../core/models/quick_phrase.dart';
import '../../../core/models/assistant_regex.dart';
import '../../../core/providers/assistant_provider.dart';
import '../../../core/providers/ai_team_provider.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/providers/model_provider.dart';
import '../../../core/providers/mcp_provider.dart';
import '../../../core/providers/tts_provider.dart';
import '../../../core/services/tts/tts_text_selection.dart';
import '../../../core/providers/quick_phrase_provider.dart';
import '../../../core/providers/instruction_injection_provider.dart';
import '../../../core/services/chat/chat_service.dart';
import '../../../core/services/chat/storage/chat_storage_gate.dart';
import '../../../core/services/chat/todo_models.dart';
import '../../../core/services/api/learned_context_windows.dart';
import '../../../core/services/agent/compaction/context_trim.dart';
import '../../../core/services/agent/compaction/history_compactor.dart';
import '../../../core/services/api/opencode.dart';
import '../../../core/services/model_catalog/model_catalog.dart';
import '../../../core/services/model_catalog/model_catalog_service.dart';
import '../../../core/services/pricing/pricing_service.dart';
import '../../../core/services/haptics.dart';
import '../../../core/services/screen_wakelock.dart';
import '../../../core/services/video/video_job_manager.dart';
import '../../../core/services/video/video_model_capabilities.dart';
import '../../../core/services/file/generated_video_store.dart';
import '../../../core/services/stt/network_dictation_session.dart';
import '../../../core/services/stt/network_stt.dart';
import '../../voice_chat/services/platform_audio_setup.dart';
import '../../voice_chat/services/stt_locale_resolver.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/snackbar.dart';
import '../../../utils/platform_utils.dart';
import '../../../utils/assistant_regex.dart';
import '../../chat/models/message_edit_result.dart';
import '../../chat/widgets/chat_message_widget.dart' show ToolUIPart;
import '../../chat/widgets/message_edit_sheet.dart';
import '../../chat/widgets/message_export_sheet.dart';
import '../../../desktop/message_edit_dialog.dart';
import '../../../desktop/hotkeys/chat_action_bus.dart';
import '../../../desktop/hotkeys/sidebar_tab_bus.dart';
import 'chat_controller.dart';
import 'stream_controller.dart' as stream_ctrl;
import 'generation_controller.dart';
import 'scroll_controller.dart' as scroll_ctrl;
import 'home_view_model.dart';
import '../services/compression_service.dart';
import '../services/context_usage_service.dart';
import '../../../core/services/pricing/conversation_cost_summary.dart';
import '../services/message_builder_service.dart';
import '../services/message_generation_service.dart';
import '../services/ocr_service.dart';
import '../services/translation_service.dart';
import '../services/file_upload_service.dart';
import '../utils/home_back_navigation.dart';
import '../widgets/chat_input_bar.dart';
import '../../sketch/models/sketch_request.dart';
import '../../sketch/services/sketch_flow.dart';
import '../../model/widgets/model_select_sheet.dart';

/// Translation data for UI state (expanded/collapsed).
class TranslationData {
  bool expanded = true; // default to expanded when translation is added
}

/// Controller that manages all state and service wiring for HomePage.
///
/// This controller extracts the non-UI logic from _HomePageState to:
/// - Centralize state management
/// - Make the code more testable
/// - Allow reuse across different page layouts (mobile/tablet/desktop)
/// - Reduce the complexity of the State class
///
/// The HomePage widget now only manages:
/// - Lifecycle (initState, dispose)
/// - Layout selection (mobile vs tablet)
/// - Building the UI tree
class HomePageController extends ChangeNotifier {
  HomePageController({
    required BuildContext context,
    required TickerProvider vsync,
    required GlobalKey<ScaffoldState> scaffoldKey,
    required GlobalKey inputBarKey,
    required FocusNode inputFocus,
    required TextEditingController inputController,
    required ChatInputBarController mediaController,
    required ScrollController scrollController,
  }) : _context = context,
       _vsync = vsync,
       _scaffoldKey = scaffoldKey,
       _inputBarKey = inputBarKey,
       _inputFocus = inputFocus,
       _inputController = inputController,
       _mediaController = mediaController,
       _scrollController = scrollController {
    _initialize();
  }

  // ============================================================================
  // Dependencies (injected)
  // ============================================================================

  final BuildContext _context;
  final TickerProvider _vsync;
  final GlobalKey<ScaffoldState> _scaffoldKey;
  final GlobalKey _inputBarKey;
  final FocusNode _inputFocus;
  final TextEditingController _inputController;
  final ChatInputBarController _mediaController;
  final ScrollController _scrollController;

  // ============================================================================
  // Services & Controllers (created internally)
  // ============================================================================

  late ChatService _chatService;
  ChatService get chatService => _chatService;
  late ChatController _chatController;
  late stream_ctrl.StreamController _streamController;
  late GenerationController _generationController;
  late MessageBuilderService _messageBuilderService;
  late MessageGenerationService _messageGenerationService;
  late HomeViewModel _viewModel;
  late OcrService _ocrService;
  late TranslationService _translationService;
  late FileUploadService _fileUploadService;
  late scroll_ctrl.ChatScrollController _scrollCtrl;
  late VideoJobManager _videoJobManager;
  VideoJobManager get videoJobManager => _videoJobManager;

  McpProvider? _mcpProvider;
  StreamSubscription<ChatAction>? _chatActionSub;

  // ============================================================================
  // Animation Controllers
  // ============================================================================

  late AnimationController _convoFadeController;
  late Animation<double> _convoFade;

  // ============================================================================
  // State Fields
  // ============================================================================

  // Context usage ring (docs/context_usage_ring_plan.md v2)
  final ValueNotifier<ContextUsageSnapshot?> contextUsage =
      ValueNotifier<ContextUsageSnapshot?>(null);
  final ValueNotifier<ConversationCostSummary?> conversationCost =
      ValueNotifier<ConversationCostSummary?>(null);
  Timer? _contextUsageDebounce;
  int _contextUsageEpoch = 0;
  bool _contextUsageReady = false;
  bool _usageListenersAttached = false;
  ({String providerKey, String modelId})? _lastUsageModelKey;
  int? _lastUsageUserWindow;
  int? _lastUsageCatalogWindow;

  // Translations UI state
  final Map<String, TranslationData> _translations =
      <String, TranslationData>{};

  // Message widget keys for navigation
  final Map<String, GlobalKey> _messageKeys = <String, GlobalKey>{};

  // Selection mode for sharing
  bool _selecting = false;
  final Set<String> _selectedItems = <String>{};

  // Desktop drag-and-drop
  bool _isDragHovering = false;

  // Android back navigation: the conversation created by the latest "new
  // chat" action and how many messages it started with (project preset
  // messages included). Back from any other conversation returns to a fresh
  // new chat (same project); back on that page leaves the app.
  String? _newChatConversationId;
  int _newChatBaseMessageCount = 0;

  // App lifecycle (currently unused but kept for future notification logic)
  // ignore: unused_field
  bool _appInForeground = true;

  // Sidebar state (tablet/desktop)
  bool _tabletSidebarOpen = true;
  bool _rightSidebarOpen = true;
  double _embeddedSidebarWidth = 300;
  double _rightSidebarWidth = 300;
  bool _desktopUiInited = false;

  // Drawer state
  double _lastDrawerValue = 0.0;

  // Inline Dictation State
  bool _isDictating = false;
  bool get isDictating => _isDictating;
  // 權限請求／引擎初始化等 async gap 期間的重入鎖（連點麥克風不會建兩個 session）。
  bool _dictationStarting = false;
  // 暫停狀態：系統語音引擎靜默結束聆聽（無新結果通知）時切為 true，
  // UI 顯示「播放」按鈕，按下後 resumeDictation() 重新開啟聆聽。
  bool _dictationPaused = false;
  bool get dictationPaused => _dictationPaused;
  // 靜音看門狗：每次收到辨識結果即重置；超過平台靜音上限仍無新結果
  // 視為聆聽已靜默結束，自動進入暫停狀態。
  Timer? _dictationWatchdogTimer;
  // Android/iOS 約 7 秒、桌面（Windows/macOS/Linux）約 60 秒。
  static const Duration _dictationSilenceTimeoutMobile = Duration(seconds: 7);
  static const Duration _dictationSilenceTimeoutDesktop = Duration(seconds: 60);
  stt.SpeechToText? _speechToText;
  SttLocaleResolver? _dictationSttLocaleResolver;
  String _preDictationText = '';
  // 每句話（final result）後重開 session 的進行中旗標（防止重入）。
  bool _dictationRestarting = false;
  // dispose 後到達的異步回調（如重啟中的 await）防護。
  bool _disposed = false;
  // 停止引擎的 in-flight future（去重，供暫停恢復/每句話重啟共用）。
  Future<void>? _dictationStopFuture;

  // 網路（批次）聽寫狀態。選定第三方服務時，文字由 final（+ partial）重算，
  // 不在目前文字上 append。系統 STT 路徑完全不受影響。
  bool _isTranscribing = false;
  bool get isTranscribing => _isTranscribing;
  bool _networkDictationPreferred = false;
  NetworkDictationSession? _networkDictation;
  StreamSubscription<NetworkDictationUpdate>? _networkDictationSub;
  String _networkBaseText = '';
  String _networkFinalText = '';
  String _networkPartialText = '';
  // 停止／暫停流程互斥（冪等），避免連點造成重複 teardown。
  bool _networkStopping = false;
  // 每次啟動遞增；停止流程 await 回來後若 epoch 已變（背景取消／新 session），
  // 就不可以再把文字寫回輸入框。
  int _networkDictationEpoch = 0;
  // 本次 session 是否收過 provider 錯誤（區分「沒辨識到語音」與「轉錄失敗」）。
  bool _networkHadError = false;

  // Input bar measurement
  double _inputBarHeight = 72;

  // Animation tuning
  static const Duration _postSwitchScrollDelay = Duration(milliseconds: 220);
  static const double _sidebarMinWidth = 200;
  static const double _sidebarMaxWidth = 360;

  // ============================================================================
  // Public API (Getters)
  // ============================================================================

  Future<void> startDictation() async {
    if (_isDictating || _dictationStarting) return;
    _dictationStarting = true;
    try {
      await _startDictationInternal();
    } finally {
      _dictationStarting = false;
    }
  }

  Future<void> _startDictationInternal() async {
    var status = await Permission.microphone.status;
    if (!status.isGranted) {
      status = await Permission.microphone.request();
      if (!status.isGranted) {
        if (_context.mounted) {
          ScaffoldMessenger.of(_context).showSnackBar(
            SnackBar(
              content: Text(
                _localizationsOrNull()?.sttServicesMicrophonePermissionDenied ??
                    'Microphone permission was not granted.',
              ),
            ),
          );
        }
        return;
      }
    }

    // 選定第三方服務 → 批次網路轉錄；未選定時系統 STT 路徑完全不變。
    final sttService = _readSelectedSttService();
    if (sttService != null) {
      if (!isSttServiceAvailable(sttService)) {
        // 舊資料若選到 Qwen realtime，不可默默送批次。
        _showDictationMessage(
          _localizationsOrNull()?.sttServicesRealtimeUnsupported,
          type: NotificationType.warning,
        );
      } else {
        await _startNetworkDictation(sttService);
        return;
      }
    }
    _networkDictationPreferred = false;

    // 使用專屬 SpeechToText 實例，而非 factory singleton：SpeechToText 的
    // initialize() 只在首次成功時註冊 onStatus/onError，語音對話與聽寫各自使用
    // withMethodChannel() 建立獨立實例，避免共用 singleton 時 initialize() 早退
    // 導致 listeners 不註冊、或平台事件導向被另一畫面實例持有（X1 教訓）。
    // ignore: invalid_use_of_visible_for_testing_member
    _speechToText = stt.SpeechToText.withMethodChannel();
    // X1 教訓：聽寫使用專屬 STT 實例，不可與 Voice Chat 共用；locale 解析器
    // 同樣綁定此專屬實例（系統語言列表來自同一引擎）。
    _dictationSttLocaleResolver = SttLocaleResolver(
      speechToText: _speechToText!,
      settings: _context.read<SettingsProvider>(),
    );
    final available = await _speechToText!.initialize(
      onError: (val) {
        debugPrint(
          '[OmniChat Dictation] Speech recognition error: ${val.errorMsg}',
        );
      },
      onStatus: (val) {
        debugPrint('[OmniChat Dictation] Speech recognition status: $val');
      },
    );

    if (available) {
      _isDictating = true;
      _preDictationText = _inputController.text;
      notifyListeners();
      await _startDictationListening();
    } else {
      if (_context.mounted) {
        ScaffoldMessenger.of(_context).showSnackBar(
          const SnackBar(
            content: Text('Speech recognition not available on this device.'),
          ),
        );
      }
    }
  }

  /// 開啟（或重新開啟）聽寫聆聽，並啟動靜音看門狗。
  Future<void> _startDictationListening() async {
    if (_speechToText == null) return;
    _dictationPaused = false;
    // 解析使用者設定的語音辨識語言（顯式指定 > 自動）；解析失敗時回 null
    // （使用平台預設），不阻斷聽寫。
    String? localeId;
    try {
      localeId = await _dictationSttLocaleResolver?.resolve();
    } catch (_) {
      localeId = null;
    }
    // 若在解析期間（async gap）已被暫停或結束，不再啟動聆聽。
    if (!_isDictating || _dictationPaused) return;
    // 看門狗在 listen() 前一刻啟動，避免 async gap 期間誤觸發。
    _restartDictationWatchdog();
    _speechToText!.listen(
      onResult: (val) {
        // 暫停後引擎可能補送 final result（例如 Android stop() 觸發）；
        // 此時文字已完整，忽略以避免重複追加。
        if (_disposed || _dictationPaused) return;
        // 重開 session 的過渡期可能收到舊 session 殘留的 partial，忽略避免疊字。
        if (_dictationRestarting && !val.finalResult) return;
        if (val.recognizedWords.isNotEmpty) {
          final separator =
              (_preDictationText.isNotEmpty &&
                  !_preDictationText.endsWith(' ') &&
                  !_preDictationText.endsWith('\n'))
              ? ' '
              : '';
          final newText = _preDictationText + separator + val.recognizedWords;
          _inputController.value = TextEditingValue(
            text: newText,
            selection: TextSelection.collapsed(offset: newText.length),
          );
          // 所有平台處理「每句話重開 session」：Windows 與 Android 引擎皆
          // 每個 session 只輸出第一句話的結果（Android 已裝置實測確認）。
          if (val.finalResult) {
            // 本句已確定：納入接續基底，下一句才不會覆蓋前文。
            _preDictationText = newText;
            // 引擎的連續辨識 session 只會對第一句話輸出結果：第一次 final
            // 送出後引擎不再辨識（session 仍開啟、不送 notListening、麥克風
            // 持續被佔用——所以 UI 顯示聆聽但後續講話沒有文字）。每次產出
            // 文字後立即重開新 session（與 Voice Chat 每句話重啟的模式一致），
            // 讓後續語句持續被辨識。套件在送出第一個 final 後會忽略後續所有
            // 結果（_notifiedFinal），因此 Android stop() 補送的 final 不會
            // 造成重複文字或重複重啟。
            _restartDictationAfterFinal();
          }
        }
        // 任何新結果（partial 或 final）代表使用者仍在說話，重置看門狗。
        _restartDictationWatchdog();
      },
      cancelOnError: true,
      localeId: localeId,
      // partialResults 開啟：長篇聽寫時持續收到 interim 結果以重置看門狗，
      // 避免講話途中被誤判為靜默結束。
      partialResults: true,
      // 不傳 pauseFor（套件預設即 null）：原生引擎自行判斷語音結束（講完話立即送出），
      // 60 秒 listenFor 作為安全網。
      listenFor: const Duration(seconds: 60),
    );
  }

  /// 每句話（非空 final result）結束後重開聆聽 session。
  ///
  /// 先 stop()（等待 plugin 的 m_isListening 歸零，否則 plugin 會以
  /// 「Already listening」忽略接下來的 listen()），再重新 listen() 開啟
  /// 全新 session，下一句話才能被辨識。重啟失敗不影響已產出的文字。
  void _restartDictationAfterFinal() {
    if (_disposed ||
        _dictationRestarting ||
        _dictationPaused ||
        !_isDictating) {
      return;
    }
    _dictationRestarting = true;
    _restartDictationAfterFinalAsync();
  }

  Future<void> _restartDictationAfterFinalAsync() async {
    try {
      await _stopDictationEngine();
      if (_disposed || _dictationPaused || !_isDictating) return;
      await _startDictationListening();
    } catch (_) {
      // 重啟失敗：不影響已產出文字，看門狗仍會接管。
    } finally {
      _dictationRestarting = false;
    }
  }

  /// 停止 STT 引擎（去重：多次呼叫共用同一個 in-flight future）。
  ///
  /// plugin 的 m_isListening 只有在 StopAsync 完成後才會歸零；若在停止完成
  /// 前就呼叫 listen()，plugin 會以「Already listening」忽略（log 中可見
  /// Listen called 之後沒有 StartListeningAsync——暫停後快速恢復的「沒反應」
  /// 即由此而來）。所有「先停再聽」的路徑（暫停恢復、每句話重啟）都 await
  /// 此 future，確保先停完再聽。
  Future<void> _stopDictationEngine() {
    final inFlight = _dictationStopFuture;
    if (inFlight != null) return inFlight;
    final fut = _speechToText?.stop();
    if (fut == null) return Future.value();
    _dictationStopFuture = fut.whenComplete(() => _dictationStopFuture = null);
    return _dictationStopFuture!;
  }

  /// 靜音看門狗：超過平台靜音上限無新結果，視為聆聽已靜默結束 → 自動暫停。
  void _restartDictationWatchdog() {
    _cancelDictationWatchdog();
    if (!_isDictating || _dictationPaused) return;
    final timeout = isDesktopPlatform
        ? _dictationSilenceTimeoutDesktop
        : _dictationSilenceTimeoutMobile;
    _dictationWatchdogTimer = Timer(timeout, () {
      _dictationWatchdogTimer = null;
      if (!_isDictating || _dictationPaused) return;
      pauseDictation();
    });
  }

  void _cancelDictationWatchdog() {
    _dictationWatchdogTimer?.cancel();
    _dictationWatchdogTimer = null;
  }

  /// 暫停聽寫：停止收音（麥克風釋放），保留已辨識文字，UI 顯示「播放」。
  void pauseDictation() {
    if (!_isDictating || _dictationPaused) return;
    if (_networkDictation != null) {
      unawaited(_pauseNetworkDictation());
      return;
    }
    _cancelDictationWatchdog();
    // 捕捉目前文字作為 resume 後的接續基底，避免新語音覆蓋既有內容。
    _preDictationText = _inputController.text;
    _stopDictationEngine();
    _dictationPaused = true;
    notifyListeners();
  }

  /// 從暫停狀態重新開啟聆聽。
  void resumeDictation() {
    if (!_isDictating || !_dictationPaused) return;
    if (_networkDictationPreferred) {
      unawaited(_resumeNetworkDictation());
      return;
    }
    _resumeDictationAsync();
  }

  Future<void> _resumeDictationAsync() async {
    try {
      // 等上一個 stop() 真正完成（m_isListening 歸零）再 listen()，
      // 避免 plugin 忽略 Listen（「暫停後馬上恢復沒反應」的成因）。
      await _stopDictationEngine();
      if (_disposed || !_isDictating || !_dictationPaused) return;
      await _startDictationListening();
      // 此處才通知 UI（_startDictationListening 已同步把 _dictationPaused
      // 設為 false），避免輸入列按鈕停留在「播放/暫停」狀態。
      notifyListeners();
    } catch (_) {
      // 恢復失敗：維持暫停狀態，使用者可再按播放重試。
    }
  }

  void toggleDictationPause() {
    if (_dictationPaused) {
      resumeDictation();
    } else {
      pauseDictation();
    }
  }

  void stopDictation() {
    if (!_isDictating) return;
    if (_networkDictation != null) {
      unawaited(_stopNetworkDictation());
      return;
    }
    _networkDictationPreferred = false;
    _cancelDictationWatchdog();
    _stopDictationEngine();
    _isDictating = false;
    _dictationPaused = false;
    notifyListeners();
  }

  // ===================== Network (batch) dictation =====================

  SttServiceOptions? _readSelectedSttService() {
    try {
      return _context.read<SettingsProvider>().selectedSttService;
    } catch (_) {
      return null;
    }
  }

  AppLocalizations? _localizationsOrNull() {
    try {
      return AppLocalizations.of(_context);
    } catch (_) {
      return null;
    }
  }

  void _showDictationMessage(
    String? message, {
    NotificationType type = NotificationType.error,
  }) {
    if (message == null || message.isEmpty || _disposed) return;
    if (!_context.mounted) return;
    showAppSnackBar(_context, message: message, type: type);
  }

  Future<void> _startNetworkDictation(SttServiceOptions service) async {
    _networkDictationEpoch++;
    _networkStopping = false;
    _networkHadError = false;
    _networkDictationPreferred = true;
    _networkBaseText = _inputController.text;
    _networkFinalText = '';
    _networkPartialText = '';
    final session = NetworkDictationSession(service: service);
    _networkDictation = session;
    _networkDictationSub = session.updates.listen(_onNetworkDictationUpdate);
    // 先翻成「聽寫中」再 await：session.start() 的 async gap 內第二次點擊
    // 會被 startDictation 的 `_isDictating` 擋下，不會建第二個 session。
    _isDictating = true;
    _dictationPaused = false;
    _isTranscribing = true;
    notifyListeners();
    try {
      // 與 speech_to_text 互斥：先停掉系統引擎，不可同時持有麥克風。
      await _stopDictationEngine();
      await PlatformAudioSetup.beginDictationAudioSession();
      await session.start();
    } catch (e) {
      await _teardownNetworkDictation(cancel: true);
      _networkDictationPreferred = false;
      _networkStopping = false;
      _isDictating = false;
      _isTranscribing = false;
      if (_disposed) return;
      notifyListeners();
      _showDictationMessage(
        e is SttMicrophonePermissionException
            ? (_localizationsOrNull()?.sttServicesMicrophonePermissionDenied ??
                  'Microphone permission was not granted.')
            : (_localizationsOrNull()?.sttServicesTranscriptionFailed('$e') ??
                  'Transcription failed: $e'),
      );
      return;
    }
    if (_disposed) {
      unawaited(session.cancel());
      return;
    }
    notifyListeners();
  }

  void _onNetworkDictationUpdate(NetworkDictationUpdate update) {
    if (_disposed) return;
    final error = update.error;
    if (error != null) {
      _networkHadError = true;
      _showDictationMessage(
        _localizationsOrNull()?.sttServicesTranscriptionFailed('$error') ??
            'Transcription failed: $error',
      );
      // 錯誤不帶文字；不要覆蓋已定稿內容。
      return;
    }
    _networkFinalText = update.finalText;
    _networkPartialText = update.partialText;
    _isTranscribing = update.isTranscribing || _isTranscribing;
    // 停止流程中由 _stopNetworkDictation 統一寫回。若這裡先寫，使用者在等待
    // 最後一段時按送出（輸入框被清空），final update 會把舊文字塞回輸入框。
    if (_networkStopping) {
      notifyListeners();
      return;
    }
    if (!_isDictating || _networkDictation == null) {
      notifyListeners();
      return;
    }
    final text = composeNetworkDictationText(
      base: _networkBaseText,
      finalText: _networkFinalText,
      partialText: _networkPartialText,
    );
    // 一律覆寫（不可 append）：每段 final 不會重複追加。
    _inputController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    notifyListeners();
  }

  Future<void> _stopNetworkDictation() async {
    if (_networkStopping) return;
    _networkStopping = true;
    final epoch = _networkDictationEpoch;
    final session = _networkDictation;
    _cancelDictationWatchdog();
    // 停止後仍在等最後一段：保持「聽寫中」與「轉錄中」指示，避免使用者
    // 以為已完成而提早送出（UI 的停止鈕重複點擊由 _networkStopping 擋下）。
    _isTranscribing = true;
    notifyListeners();
    final entryText = _inputController.text;
    var completed = _networkFinalText;
    if (session != null) {
      try {
        completed = await session.finish();
      } catch (_) {}
    }
    await _teardownNetworkDictation(cancel: false);
    _networkStopping = false;
    if (_disposed || epoch != _networkDictationEpoch) return;
    _networkFinalText = completed;
    // 等待期間輸入框被清空（最常見是按了送出）：不要把轉錄結果塞回去。
    final clearedMeanwhile =
        entryText.trim().isNotEmpty && _inputController.text.trim().isEmpty;
    if (!clearedMeanwhile) {
      final text = composeNetworkDictationText(
        base: _networkBaseText,
        finalText: _networkFinalText,
        partialText: '',
      );
      _inputController.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
      _networkBaseText = text;
    }
    if (!clearedMeanwhile && completed.trim().isEmpty && !_networkHadError) {
      _showDictationMessage(
        _localizationsOrNull()?.sttServicesNoSpeechDetected,
        type: NotificationType.warning,
      );
    }
    _networkFinalText = '';
    _networkPartialText = '';
    _networkDictationPreferred = false;
    _isDictating = false;
    _isTranscribing = false;
    _dictationPaused = false;
    notifyListeners();
  }

  Future<void> _pauseNetworkDictation() async {
    if (_networkStopping) return;
    _networkStopping = true;
    final epoch = _networkDictationEpoch;
    final session = _networkDictation;
    _cancelDictationWatchdog();
    _isDictating = false;
    _isTranscribing = true;
    _dictationPaused = true;
    notifyListeners();
    var completed = _networkFinalText;
    if (session != null) {
      try {
        completed = await session.finish();
      } catch (_) {}
    }
    await _teardownNetworkDictation(cancel: false);
    _networkStopping = false;
    if (_disposed || epoch != _networkDictationEpoch) return;
    _networkFinalText = completed;
    final text = composeNetworkDictationText(
      base: _networkBaseText,
      finalText: completed,
      partialText: '',
    );
    _inputController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _networkBaseText = text;
    _networkFinalText = '';
    _networkPartialText = '';
    // 仍處於聽寫（暫停）狀態，UI 顯示播放鈕。
    _isDictating = true;
    _isTranscribing = false;
    notifyListeners();
  }

  Future<void> _resumeNetworkDictation() async {
    final service = _readSelectedSttService();
    if (service == null || !isSttServiceAvailable(service)) {
      _networkDictationPreferred = false;
      _dictationPaused = false;
      _isDictating = false;
      notifyListeners();
      return;
    }
    _dictationPaused = false;
    _isDictating = false;
    notifyListeners();
    await _startNetworkDictation(service);
  }

  /// 背景／dispose：取消 session、丟棄半段，輸入框還原為進入聽寫前的文字。
  void _cancelNetworkDictation() {
    final base = _networkBaseText;
    // 使任何 in-flight 的 finish() 回來後不再寫回輸入框。
    _networkDictationEpoch++;
    _networkStopping = false;
    _isDictating = false;
    _dictationPaused = false;
    _isTranscribing = false;
    _networkFinalText = '';
    _networkPartialText = '';
    _networkBaseText = '';
    _networkDictationPreferred = false;
    unawaited(_teardownNetworkDictation(cancel: true));
    if (_disposed) return;
    _inputController.value = TextEditingValue(
      text: base,
      selection: TextSelection.collapsed(offset: base.length),
    );
    notifyListeners();
  }

  Future<void> _teardownNetworkDictation({required bool cancel}) async {
    final sub = _networkDictationSub;
    _networkDictationSub = null;
    await sub?.cancel();
    final session = _networkDictation;
    _networkDictation = null;
    await PlatformAudioSetup.endDictationAudioSession();
    if (session == null) return;
    if (cancel) await session.cancel();
    await session.dispose();
  }

  GlobalKey<ScaffoldState> get scaffoldKey => _scaffoldKey;
  GlobalKey get inputBarKey => _inputBarKey;
  FocusNode get inputFocus => _inputFocus;
  TextEditingController get inputController => _inputController;
  ChatInputBarController get mediaController => _mediaController;
  ScrollController get scrollController => _scrollController;
  Animation<double> get convoFade => _convoFade;
  AnimationController get convoFadeController => _convoFadeController;

  ChatMessage? _editingMessage;
  ChatMessage? get editingMessage => _editingMessage;

  Map<String, TranslationData> get translations => _translations;
  Map<String, GlobalKey> get messageKeys => _messageKeys;
  bool get selecting => _selecting;
  Set<String> get selectedItems => _selectedItems;

  /// True while the home page shows the fresh new-chat page — the level the
  /// Android back gesture returns to before it may leave the app.
  ///
  /// The message count comes from the chat store, not the cached page list:
  /// voice chat and AI Team append turns without going through the composer,
  /// so the page list can lag behind. Preset messages are part of the base
  /// count, so a preset-seeded project still starts on the new-chat page.
  ///
  /// Deliberately the raw stored count, not the visible message list: a
  /// conversation whose context was cleared still has history and stays a
  /// conversation page even though the page renders the empty state.
  bool get isNewChatSurface => isHomeNewChatSurface(
    currentConversationId: currentConversation?.id,
    newChatConversationId: _newChatConversationId,
    currentMessageCount: currentConversation == null
        ? 0
        : _chatService.getMessages(currentConversation!.id).length,
    baseMessageCount: _newChatBaseMessageCount,
  );

  bool get isDragHovering => _isDragHovering;

  bool get tabletSidebarOpen => _tabletSidebarOpen;
  bool get rightSidebarOpen => _rightSidebarOpen;
  double get embeddedSidebarWidth => _embeddedSidebarWidth;
  double get rightSidebarWidth => _rightSidebarWidth;
  double get inputBarHeight => _inputBarHeight;
  bool get desktopUiInited => _desktopUiInited;

  static double get sidebarMinWidth => _sidebarMinWidth;
  static double get sidebarMaxWidth => _sidebarMaxWidth;

  // Delegate to ChatController
  Conversation? get currentConversation => _chatController.currentConversation;
  List<ChatMessage> get messages => _chatController.messages;
  Map<String, int> get versionSelections => _chatController.versionSelections;
  Set<String> get loadingConversationIds =>
      _chatController.loadingConversationIds;
  Map<String, StreamSubscription<dynamic>> get conversationStreams =>
      _chatController.conversationStreams;

  // Turn queue (docs/anybuff_queue_sendnow_import_plan.md)
  List<QueuedMessage> queueItemsFor(String? conversationId) =>
      _viewModel.queueItemsFor(conversationId);
  bool queuePausedFor(String? conversationId) =>
      _viewModel.isQueuePausedFor(conversationId);
  bool isAiTeamRunActiveFor(String? conversationId) =>
      conversationId != null && _viewModel.isAiTeamRunActive(conversationId);
  void removeQueuedMessage(String conversationId, String itemId) =>
      _viewModel.removeQueuedMessage(conversationId, itemId);
  void promoteQueuedMessage(String conversationId, String itemId) =>
      _viewModel.promoteQueuedMessage(conversationId, itemId);
  void updateQueuedMessageText(
    String conversationId,
    String itemId,
    String text,
  ) => _viewModel.updateQueuedMessageText(conversationId, itemId, text);
  Future<void> resumeQueue(String conversationId) =>
      _viewModel.resumeQueue(conversationId);
  Future<bool> steerQueuedMessage(String conversationId, String itemId) =>
      _viewModel.steerQueuedMessage(conversationId, itemId);

  // Delegate to StreamController
  Map<String, stream_ctrl.ReasoningData> get reasoning =>
      _streamController.reasoning;
  Map<String, List<stream_ctrl.ReasoningSegmentData>> get reasoningSegments =>
      _streamController.reasoningSegments;
  Map<String, List<ToolUIPart>> get toolParts => _streamController.toolParts;
  Map<String, VideoGenerationUIPart> get videoParts =>
      _streamController.videoParts;
  Map<String, AnswerReviewRecord> get answerReviews =>
      _streamController.answerReviews;

  /// 過程收褶 (process folding): explicit fold pins per assistant message —
  /// null = follow the live verdict, true/false = user-pinned (PLAN
  /// PROCESS_FOLDING.md Phase 3).
  Map<String, bool> get processGroupExplicitOpen =>
      _streamController.processGroupExplicitOpen;

  /// Pin the process group's fold state after a manual header toggle.
  void setProcessGroupOpen(String messageId, bool open) {
    _streamController.setProcessGroupOpen(messageId, open);
  }

  /// Caches a lazily loaded tool detail on the timeline part. Skips the
  /// rebuild when the message has no matching in-memory part (for example a
  /// legacy tool-message row).
  void applyToolDetail(
    String assistantMessageId,
    String toolCallId,
    Map<String, dynamic> detail,
  ) {
    final applied = _streamController.applyToolDetail(
      assistantMessageId,
      toolCallId,
      detail,
    );
    if (applied) notifyListeners();
  }

  /// P1-3: resume generation after the user answers an `ask_user` decision
  /// card (upsert answer JSON into the pending tool event + continue).
  Future<void> submitAskUserAnswer(
    String assistantMessageId,
    String toolCallId,
    Map<String, dynamic> answerPayload,
  ) async {
    final conv = currentConversation;
    if (conv == null) return;
    await _viewModel.chatActions.resumeAfterAskUserAnswer(
      conv.id,
      assistantMessageId,
      toolCallId,
      answerPayload,
    );
  }

  /// P1-1: resolve an approval-pending tool call (approve/deny) and resume
  /// generation from the pending checkpoint.
  Future<void> resolveApproval(
    String assistantMessageId,
    String toolCallId, {
    required bool approve,
  }) async {
    final conv = currentConversation;
    if (conv == null) return;
    await _viewModel.chatActions.resolveApproval(
      conv.id,
      assistantMessageId,
      toolCallId,
      approve: approve,
    );
  }

  /// Lightweight notifier for streaming content updates.
  /// Use this with ValueListenableBuilder in MessageListView to avoid full page rebuilds.
  stream_ctrl.StreamingContentNotifier get streamingContentNotifier =>
      _streamController.streamingContentNotifier;

  // Delegate to scroll controller
  scroll_ctrl.ChatScrollController get scrollCtrl => _scrollCtrl;

  bool get isDesktopPlatform => PlatformUtils.isDesktopTarget;

  bool get isCurrentConversationLoading {
    final cid = currentConversation?.id;
    if (cid == null) return false;
    return loadingConversationIds.contains(cid);
  }

  // ============================================================================
  // Initialization
  // ============================================================================

  void _initialize() {
    _initializeAnimations();
    _initializeScrollController();
    _initializeControllers();
    _initializeServices();
    _initializeViewModel();
    _wireViewModelCallbacks();
    _initializeProviders();
    _setupKeyboardListeners();
    _setupDesktopFeatures();
  }

  void _initializeAnimations() {
    _convoFadeController = AnimationController(
      vsync: _vsync,
      duration: const Duration(milliseconds: 180),
    );
    _convoFade = CurvedAnimation(
      parent: _convoFadeController,
      curve: Curves.easeOutCubic,
    );
    _convoFadeController.value = 1.0;
  }

  void _initializeControllers() {
    _chatService = _context.read<ChatService>();
    _chatController = ChatController(chatService: _chatService);
    _streamController = stream_ctrl.StreamController(
      chatService: _chatService,
      onStateChanged: () => notifyListeners(),
      getSettingsProvider: () => _context.read<SettingsProvider>(),
      getCurrentConversationId: () => currentConversation?.id,
      onStreamTick: () =>
          _scrollCtrl.autoScrollToBottomIfNeeded(streaming: true),
    );
  }

  void _initializeServices() {
    _ocrService = OcrService();
    _translationService = TranslationService(
      chatService: _chatService,
      contextProvider: _context,
    );
    _fileUploadService = FileUploadService(
      mediaController: _mediaController,
      onScrollToBottom: () => _scrollToBottomSoon(),
    );
    _messageBuilderService = MessageBuilderService(
      chatService: _chatService,
      contextProvider: _context,
      ocrHandler: (imagePaths) =>
          _ocrService.getOcrTextForImages(imagePaths, _context),
      geminiThoughtSignatureHandler: _appendGeminiThoughtSignatureForApi,
    );
    _messageBuilderService.ocrTextWrapper = _ocrService.wrapOcrBlock;
    _generationController = GenerationController(
      chatService: _chatService,
      chatController: _chatController,
      streamController: _streamController,
      messageBuilderService: _messageBuilderService,
      contextProvider: _context,
      onStateChanged: () => notifyListeners(),
      getTitleForLocale: _titleForLocale,
    );
    _messageGenerationService = MessageGenerationService(
      chatService: _chatService,
      messageBuilderService: _messageBuilderService,
      generationController: _generationController,
      streamController: _streamController,
      contextProvider: _context,
    );
    _videoJobManager = VideoJobManager(
      chatService: _chatService,
      providerConfigLookup: (key) =>
          _context.read<SettingsProvider>().getProviderConfig(key),
    );
    _videoJobManager.addListener(_onVideoJobChanged);
    unawaited(_videoJobManager.start());
  }

  void _initializeViewModel() {
    _viewModel = HomeViewModel(
      chatService: _chatService,
      messageBuilderService: _messageBuilderService,
      messageGenerationService: _messageGenerationService,
      generationController: _generationController,
      streamController: _streamController,
      chatController: _chatController,
      contextProvider: _context,
      getTitleForLocale: _titleForLocale,
    );
    _contextUsageReady = true;
    // First ring paint: after the first frame, so provider reads are safe
    // even when the controller is constructed from initState.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_disposed) return;
      unawaited(PricingService.instance.ensureLoaded());
      unawaited(refreshContextUsage());
      _runStartupCatalogCheck();
    });
  }

  /// Background catalog freshness after the first frame. Must await the cold
  /// load before refreshing so a slow `_load()` cannot overwrite a fresh
  /// install with the old snapshot/cache. Never throws, never blocks the UI.
  void _runStartupCatalogCheck() {
    SettingsProvider? settings;
    try {
      settings = _context.read<SettingsProvider>();
    } catch (_) {}
    unawaited(
      Future<void>(() async {
        try {
          final service = ModelCatalogService.instance;
          await service.ensureLoaded();
          if (_disposed) return;
          await service.refreshIfStale(days: 30);
          if (_disposed) return;
          final hasOpenCode =
              settings?.providerConfigs.values.any(
                (cfg) => isOpenCodeBaseUrl(cfg.baseUrl),
              ) ??
              false;
          if (hasOpenCode) {
            await service.refreshOpenCodeIfStale(days: 30);
          }
        } catch (_) {
          // Catalog is an enhancement; a failed check is a no-op.
        }
      }),
    );
  }

  void _wireViewModelCallbacks() {
    _viewModel.onMessagesChanged = _scheduleContextUsageRefresh;
    _viewModel.onQueueChanged = notifyListeners;
    _viewModel.onError = (error) {
      final l10n = AppLocalizations.of(_context)!;
      showAppSnackBar(
        _context,
        message: '${l10n.generationInterrupted}: $error',
        type: NotificationType.error,
      );
    };
    _viewModel.onRetry = (attempt, maxAttempts, errorKind, conversationId) {
      // L1 retry in progress. Show a brief info snackbar so the user
      // knows we are reconnecting instead of silently failing.
      //
      // Guard: ignore retries for conversations the user has since
      // navigated away from. The retry chunk may still be in flight
      // after a conversation switch, and we don't want stale snackbars
      // to pop over the new conversation's content.
      if (conversationId.isNotEmpty &&
          currentConversation?.id != conversationId) {
        return;
      }
      final l10n = AppLocalizations.of(_context)!;
      final isSilent = errorKind == 'silent_interrupt_retry';
      final message = isSilent
          ? l10n.streamRetrySilentInProgress(attempt, maxAttempts)
          : l10n.streamRetryInProgress(attempt, maxAttempts);
      showAppSnackBar(
        _context,
        message: message,
        type: NotificationType.info,
        duration: const Duration(seconds: 2),
      );
    };
    _viewModel.onWarning = (warning) {
      final l10n = AppLocalizations.of(_context)!;
      if (warning == 'no_model') {
        showAppSnackBar(
          _context,
          message: l10n.homePagePleaseSelectModel,
          type: NotificationType.warning,
        );
      } else if (warning == 'queue_send_failed') {
        showAppSnackBar(
          _context,
          message: l10n.queueDockSendFailed,
          type: NotificationType.warning,
        );
      } else if (warning == 'subagent_profile_provider_unavailable') {
        showAppSnackBar(
          _context,
          message: l10n.subagentProfileProviderMissing,
          type: NotificationType.warning,
        );
      } else if (warning == 'subagent_profile_model_unavailable') {
        showAppSnackBar(
          _context,
          message: l10n.subagentProfileModelUnavailable,
          type: NotificationType.warning,
        );
      } else if (warning == 'unsupported_video_input') {
        showAppSnackBar(
          _context,
          message: l10n.unsupportedVideoInputBlocked,
          type: NotificationType.warning,
        );
      } else if (warning == 'inline_media_too_large') {
        showAppSnackBar(
          _context,
          message: l10n.attachmentErrorInlineMediaTooLarge,
          type: NotificationType.warning,
        );
      } else if (warning == 'video_document_not_supported') {
        showAppSnackBar(
          _context,
          message: l10n.videoDocumentNotSupported,
          type: NotificationType.warning,
        );
      } else if (warning == 'video_first_frame_required') {
        showAppSnackBar(
          _context,
          message: l10n.videoFirstFrameRequired,
          type: NotificationType.warning,
        );
      } else if (warning == 'video_source_too_large') {
        showAppSnackBar(
          _context,
          message: l10n.videoSourceTooLarge,
          type: NotificationType.warning,
        );
      } else if (warning == 'video_model_unavailable' ||
          warning == 'model_unavailable') {
        showAppSnackBar(
          _context,
          message: l10n.videoModelUnavailable,
          type: NotificationType.warning,
        );
      } else if (warning == 'option_not_supported') {
        showAppSnackBar(
          _context,
          message: l10n.videoOptionNotSupported,
          type: NotificationType.warning,
        );
      }
    };
    _viewModel.onScrollToBottom = () => _scrollToBottomSoon();
    _viewModel.onHapticFeedback = () {
      try {
        final settings = _context.read<SettingsProvider>();
        if (settings.hapticsOnGenerate) Haptics.light();
      } catch (_) {}
    };
    _viewModel.onScheduleImageSanitize =
        (messageId, content, {bool immediate = false}) {
          _scheduleInlineImageSanitize(
            messageId,
            latestContent: content,
            immediate: immediate,
          );
        };
    _viewModel.onConversationSwitched = () {
      _restoreMessageUiState();
      _scrollToBottom(animate: false);
      _scheduleContextUsageRefresh();
    };
    _viewModel.onStreamFinished = () {
      // Trigger UI update when streaming finishes
      notifyListeners();
      // Keep the tail pinned through the finished-widget swap: the reply can
      // shrink by more than a viewport when thinking and tool cards fold.
      _scrollCtrl.stickToBottomAfterGeneration();
      _scheduleContextUsageRefresh();
      try {
        final sp = _context.read<SettingsProvider>();
        if (sp.ttsAutoPlayAssistantReplies && messages.isNotEmpty) {
          final lastMsg = messages.last;
          if (lastMsg.role == 'assistant' &&
              lastMsg.content.trim().isNotEmpty) {
            final tts = _context.read<TtsProvider>();
            final text = TtsTextSelection.apply(
              lastMsg.content,
              mode: sp.ttsTextSelectionMode,
            );
            if (text.isNotEmpty && !tts.isSpeaking) {
              tts.speak(text);
            }
          }
        }
      } catch (_) {}
    };
  }

  void _initializeScrollController() {
    _scrollCtrl = scroll_ctrl.ChatScrollController(
      scrollController: _scrollController,
      onStateChanged: () => notifyListeners(),
      getAutoScrollEnabled: () =>
          _context.read<SettingsProvider>().autoScrollEnabled,
      getAutoScrollIdleSeconds: () =>
          _context.read<SettingsProvider>().autoScrollIdleSeconds,
    );
  }

  void _initializeProviders() {
    Future.microtask(() async {
      try {
        await _context.read<QuickPhraseProvider>().initialize();
      } catch (_) {}
    });
    Future.microtask(() async {
      try {
        await _context.read<InstructionInjectionProvider>().initialize();
      } catch (_) {}
    });
    try {
      _mcpProvider = _context.read<McpProvider>();
      _mcpProvider!.addListener(_onMcpChanged);
    } catch (_) {}
  }

  void _setupKeyboardListeners() {
    _inputFocus.addListener(() {
      if (_inputFocus.hasFocus && !isDesktopPlatform) {
        Future.delayed(const Duration(milliseconds: 300), () {
          _scrollCtrl.scrollToBottom();
        });
      }
    });
  }

  void _setupDesktopFeatures() {
    if (isDesktopPlatform) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _inputFocus.requestFocus();
      });
    }
    _chatActionSub = ChatActionBus.instance.stream.listen((action) async {
      switch (action) {
        case ChatAction.newTopic:
          await createNewConversationAnimated();
          break;
        case ChatAction.toggleLeftPanelTopics:
        case ChatAction.toggleLeftPanelAssistants:
          final sp = _context.read<SettingsProvider>();
          if (sp.desktopTopicPosition != DesktopTopicPosition.left) return;
          final wantAssistants =
              (action == ChatAction.toggleLeftPanelAssistants);
          if (!_tabletSidebarOpen) {
            _tabletSidebarOpen = true;
            notifyListeners();
            try {
              _context.read<SettingsProvider>().setDesktopSidebarOpen(true);
            } catch (_) {}
          }
          if (wantAssistants) {
            DesktopSidebarTabBus.instance.switchToAssistants();
          } else {
            DesktopSidebarTabBus.instance.switchToTopics();
          }
          break;
        case ChatAction.focusInput:
          if (isDesktopPlatform) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _inputFocus.requestFocus();
            });
          }
          break;
        case ChatAction.switchModel:
          await showModelSelectSheet(_context);
          break;
      }
    });
  }

  Future<void> initChat({
    ChatMigrationBackupPrompt? backupPrompt,
    ChatMigrationLifecycleCallback? onMigrationStarted,
    ChatMigrationLifecycleCallback? onMigrationFinished,
  }) async {
    await _chatService.init(
      backupPrompt: backupPrompt,
      onMigrationStarted: onMigrationStarted,
      onMigrationFinished: onMigrationFinished,
    );
    final prefs = _context.read<SettingsProvider>();
    if (prefs.newChatOnLaunch) {
      await _createNewConversation();
    } else {
      final conversations = _chatService.getAllConversations();
      if (conversations.isNotEmpty) {
        final recent = conversations.first;
        if ((recent.assistantId ?? '').isNotEmpty) {
          try {
            await _context.read<AssistantProvider>().setCurrentAssistant(
              recent.assistantId!,
            );
          } catch (_) {}
        }
        await _chatService.ensureConversationLoaded(recent.id);
        _chatService.setCurrentConversation(recent.id);
        _chatController.setCurrentConversation(recent);
        _streamController.clearGeminiThoughtSigs();
        _restoreMessageUiState();
        notifyListeners();
        _scrollToBottomSoon(animate: false);
      }
    }
    // `setCurrentConversation()` does not go through onConversationSwitched;
    // refresh once the initial chat load has a conversation to measure.
    _scheduleContextUsageRefresh();
    // Throttled cross-conversation digest catch-up (evaluation §5.6): only
    // recent conversations whose digest is behind, max 4, abort on 429.
    unawaited(_viewModel.maybeBackfillRecentChatsDigests());
  }

  void initDesktopUi() {
    if (PlatformUtils.isDesktopTarget && !_desktopUiInited) {
      _desktopUiInited = true;
      try {
        final sp = _context.read<SettingsProvider>();
        _embeddedSidebarWidth = sp.desktopSidebarWidth.clamp(
          _sidebarMinWidth,
          _sidebarMaxWidth,
        );
        _tabletSidebarOpen = sp.desktopSidebarOpen;
        _rightSidebarOpen = sp.desktopRightSidebarOpen;
        _rightSidebarWidth = sp.desktopRightSidebarWidth.clamp(
          _sidebarMinWidth,
          _sidebarMaxWidth,
        );
      } catch (_) {}
    }
  }

  // ============================================================================
  // Public Methods - Message Actions
  // ============================================================================

  Future<void> sendMessage(ChatInputData input) async {
    if (_editingMessage != null) {
      final content = input.text.trim();
      if (content.isEmpty &&
          input.imagePaths.isEmpty &&
          input.documents.isEmpty) {
        return;
      }

      final targetMsg = _editingMessage!;
      _editingMessage = null;

      final imageMarkers = input.imagePaths.map((p) => '\n[image:$p]').join();
      final docMarkers = input.documents
          .map((d) => '\n[file:${d.path}|${d.fileName}|${d.mime}]')
          .join();
      final nextContent = content + imageMarkers + docMarkers;

      _inputController.clear();
      _mediaController.clearImages();
      _mediaController.clearFiles();

      final newMsg = await _chatService.appendMessageVersion(
        messageId: targetMsg.id,
        content: nextContent,
      );
      if (newMsg == null) return;

      messages.add(newMsg);
      final gid = (newMsg.groupId ?? newMsg.id);
      versionSelections[gid] = newMsg.version;
      notifyListeners();

      if (currentConversation != null) {
        try {
          await _chatService.setSelectedVersion(
            currentConversation!.id,
            gid,
            newMsg.version,
          );
        } catch (_) {}
      }

      if (targetMsg.role == 'assistant') {
        await regenerateAtMessage(newMsg, assistantAsNewReply: true);
      } else {
        await regenerateAtMessage(newMsg);
      }
      return;
    }

    final content = input.text.trim();
    if (content.isEmpty &&
        input.imagePaths.isEmpty &&
        input.documents.isEmpty) {
      return;
    }
    if (currentConversation == null) await _createNewConversation();

    // Queue-first composer (F8): while the conversation is generating, Enter
    // and the Queue button enqueue the input instead of blocking the composer.
    // Placed after the edit-message branch so editing keeps its own semantics.
    final conversation = currentConversation;
    if (conversation != null &&
        loadingConversationIds.contains(conversation.id)) {
      final queued = await _viewModel.enqueueMessage(input);
      if (queued) notifyListeners();
      return;
    }

    final success = await _viewModel.sendMessage(input);
    if (success) {
      notifyListeners();
    }
  }

  /// Send now (mid-turn steering): pushes the composer text into the running
  /// turn. The input bar clears the composer on its own.
  ///
  /// Fail-open: when the run ended (or an AI Team run owns the turn) between
  /// the UI gate and the push, the text is queued instead of dropped; if even
  /// that fails it is restored into the composer.
  Future<void> sendNow(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    final ok = await _viewModel.steerNow(trimmed);
    if (ok) {
      notifyListeners();
      return;
    }
    final queued = await _viewModel.enqueueMessage(
      ChatInputData(text: trimmed),
    );
    if (queued) {
      notifyListeners();
      return;
    }
    _inputController.text = trimmed;
    _inputController.selection = TextSelection.collapsed(
      offset: trimmed.length,
    );
  }

  void startEditingMessage(ChatMessage message) {
    _editingMessage = message;
    final parsedInput = _messageBuilderService.parseInputFromRaw(
      message.content,
    );
    _inputController.text = parsedInput.text;
    _inputController.selection = TextSelection.fromPosition(
      TextPosition(offset: parsedInput.text.length),
    );
    _mediaController.clearImages();
    _mediaController.clearFiles();
    if (parsedInput.imagePaths.isNotEmpty) {
      _mediaController.addImages(parsedInput.imagePaths);
    }
    if (parsedInput.documents.isNotEmpty) {
      _mediaController.addFiles(parsedInput.documents);
    }
    _inputFocus.requestFocus();
    notifyListeners();
  }

  void cancelEditingMessage() {
    if (_editingMessage == null) return;
    _editingMessage = null;
    _inputController.clear();
    _mediaController.clearImages();
    _mediaController.clearFiles();
    notifyListeners();
  }

  Future<void> regenerateAtMessage(
    ChatMessage message, {
    bool assistantAsNewReply = false,
  }) async {
    if (currentConversation == null) return;

    final versioning = _messageGenerationService
        .calculateRegenerationVersioning(
          message: message,
          messages: messages,
          assistantAsNewReply: assistantAsNewReply,
        );
    if (versioning.lastKeep >= 0 && versioning.lastKeep < messages.length - 1) {
      for (int i = versioning.lastKeep + 1; i < messages.length; i++) {
        _translations.remove(messages[i].id);
      }
    }

    final success = await _viewModel.regenerateAtMessage(
      message,
      assistantAsNewReply: assistantAsNewReply,
    );
    if (success) {
      notifyListeners();
    }
  }

  Future<void> cancelStreaming() async {
    await _viewModel.cancelStreaming();
    notifyListeners();
  }

  // ============================================================================
  // Public Methods - Conversation Management
  // ============================================================================

  Future<void> switchConversationAnimated(String id) async {
    cancelEditingMessage();
    try {
      await _viewModel.flushCurrentConversationProgress();
    } catch (_) {}
    if (currentConversation?.id == id) return;
    if (!isDesktopPlatform) {
      try {
        await _convoFadeController.reverse();
      } catch (_) {}
    } else {
      try {
        _convoFadeController.stop();
        _convoFadeController.value = 1.0;
      } catch (_) {}
    }

    await _viewModel.switchConversation(id);
    notifyListeners();
    // Turn queue (F7): switching back to a conversation wakes its queue.
    _viewModel.notifyTurnEndedForQueue(id);
    try {
      await WidgetsBinding.instance.endOfFrame;
    } catch (_) {}
    _scrollToBottom(animate: false);

    if (!isDesktopPlatform) {
      try {
        await _convoFadeController.forward();
      } catch (_) {}
    }
    if (isDesktopPlatform) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _inputFocus.requestFocus();
      });
    }
  }

  Future<void> createNewConversationAnimated() async {
    cancelEditingMessage();
    try {
      await _viewModel.flushCurrentConversationProgress();
    } catch (_) {}
    if (!isDesktopPlatform) {
      try {
        await _convoFadeController.reverse();
      } catch (_) {}
    }
    await _createNewConversation();
    if (!isDesktopPlatform) {
      try {
        await _convoFadeController.forward();
      } catch (_) {}
    }
    if (isDesktopPlatform) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _inputFocus.requestFocus();
      });
    }
  }

  Future<void> _createNewConversation() async {
    cancelEditingMessage();
    _translations.clear();
    await _viewModel.createNewConversation();
    final conversationId = currentConversation?.id;
    _newChatConversationId = conversationId;
    _newChatBaseMessageCount = conversationId == null
        ? 0
        : _chatService.getMessages(conversationId).length;
    notifyListeners();
    _scrollToBottomSoon(animate: false);
  }

  Future<void> clearContext() async {
    await _viewModel.clearContext();
    notifyListeners();
    _scheduleContextUsageRefresh();
  }

  CompressionJobState? get compressionJob => _viewModel.compressionJob;

  bool get isCompressing => _viewModel.isCompressing;

  List<ContextCheckpoint> getContextCheckpoints(String conversationId) =>
      _viewModel.getContextCheckpoints(conversationId);

  ContextCompressionService get compressionService =>
      _viewModel.compressionService;

  /// Starts a non-blocking manual compression. The caller owns the dialog and
  /// the error presentation; the job runs in [ContextCompressionService].
  Future<CompressionOutcome> startCompression({
    required int keepTurns,
    required String templateId,
    String? focus,
    bool applyToNewConversation = false,
    ContextCheckpoint? recompressTarget,
  }) async {
    final conversationId = _viewModel.currentConversation?.id;
    final outcome = await _viewModel.startCompression(
      keepTurns: keepTurns,
      templateId: templateId,
      focus: focus,
      applyToNewConversation: applyToNewConversation,
      recompressTarget: recompressTarget,
    );
    if (outcome.ok) {
      if (outcome.newConversationId == null &&
          _viewModel.currentConversation?.id != conversationId) {
        return outcome;
      }
      _translations.clear();
      notifyListeners();
      _scrollToBottomSoon(animate: outcome.newConversationId != null);
      _scheduleContextUsageRefresh();
    }
    return outcome;
  }

  void cancelCompression() {
    _viewModel.cancelCompression();
    notifyListeners();
  }

  void cancelCompressionFor(String conversationId) {
    _viewModel.cancelCompressionFor(conversationId);
    notifyListeners();
  }

  Future<void> editCheckpointSummary(
    String checkpointId,
    String summary,
  ) async {
    await _viewModel.editCheckpointSummary(checkpointId, summary);
    notifyListeners();
    _scheduleContextUsageRefresh();
  }

  Future<void> revokeCheckpoint(String checkpointId) async {
    await _viewModel.revokeCheckpoint(checkpointId);
    notifyListeners();
    _scheduleContextUsageRefresh();
  }

  Future<void> restoreCheckpoint(String checkpointId) async {
    await _viewModel.restoreCheckpoint(checkpointId);
    notifyListeners();
    _scheduleContextUsageRefresh();
  }

  Future<void> deleteCheckpoint(String checkpointId) async {
    await _viewModel.deleteCheckpoint(checkpointId);
    notifyListeners();
    _scheduleContextUsageRefresh();
  }

  // ============================================================================
  // Context Usage Ring (docs/context_usage_ring_plan.md v2)
  // ============================================================================

  /// Coalesce bursts of discrete message changes into one refresh.
  void _scheduleContextUsageRefresh() {
    if (_disposed || !_contextUsageReady) return;
    _contextUsageDebounce?.cancel();
    _contextUsageDebounce = Timer(const Duration(milliseconds: 120), () {
      unawaited(refreshContextUsage());
    });
  }

  /// Recompute the context usage snapshot for the current conversation and
  /// effective model. Safe to call often: the only await is the learned-window
  /// lookup, and stale results are discarded via the epoch guard.
  Future<void> refreshContextUsage() async {
    if (_disposed || !_contextUsageReady) return;
    try {
      await _refreshContextUsageNow();
    } catch (error) {
      // The snapshot is best-effort UI metadata. A missing tool-event cache
      // entry (storage fails closed) or any estimator hiccup must never
      // surface as an unhandled async error — most callers fire-and-forget —
      // nor block the menu/sheet tap that awaits this refresh.
      if (kDebugMode) {
        debugPrint('[ContextUsage] refresh failed: $error');
      }
    }
  }

  Future<void> _refreshContextUsageNow() async {
    // Attach before the early returns: the first post-frame refresh usually
    // runs before `initChat()` has a conversation (and before Settings /
    // Assistant finish loading). If it returns first, the listeners would
    // never attach and the ring would stay stale until a message event.
    _attachContextUsageListeners();
    final convo = currentConversation;
    if (convo == null) {
      _lastUsageModelKey = null;
      _lastUsageUserWindow = null;
      _lastUsageCatalogWindow = null;
      contextUsage.value = null;
      conversationCost.value = null;
      return;
    }
    _refreshConversationCost(convo);
    final effective = _resolveEffectiveModelKey();
    if (effective == null) {
      _lastUsageModelKey = null;
      _lastUsageUserWindow = null;
      _lastUsageCatalogWindow = null;
      contextUsage.value = null;
      return;
    }
    final providerKey = effective.providerKey;
    final modelId = effective.modelId;

    final settings = _context.read<SettingsProvider>();
    final cfg = settings.getProviderConfig(providerKey);
    final learnedPeek = LearnedContextWindows.peek(providerKey, modelId);
    // Same upstream-id → provider-scoped catalog → global-inference ladder as
    // the model picker chips, so the ring cannot disagree with the chips and
    // logical aliases (`apiModelId`) still resolve.
    final catalogWindow = ModelRegistry.catalogContextWindow(cfg, modelId);
    // Explicit user configuration (Token limits field) wins over learned /
    // catalog values.
    final userWindow = ModelRegistry.parseIntOverride(
      cfg.modelOverrides[modelId]?['contextWindow'],
    );
    final epoch = ++_contextUsageEpoch;
    _lastUsageModelKey = effective;
    _lastUsageUserWindow = userWindow;
    _lastUsageCatalogWindow = catalogWindow;

    _setContextUsageIfCurrent(
      epoch: epoch,
      conversationId: convo.id,
      modelKey: effective,
      snapshot: _computeContextUsageSnapshot(
        settings: settings,
        conversation: convo,
        providerKey: providerKey,
        modelId: modelId,
        learned: learnedPeek,
        catalogWindow: catalogWindow,
        userWindow: userWindow,
      ),
    );

    // Cold start: peek returns null until the store is loaded.
    final learned = await LearnedContextWindows.lookup(providerKey, modelId);
    if (_disposed) return;
    if (learned == learnedPeek) return; // the lookup taught us nothing new
    // Re-resolve: a conversation/model switch during the await must discard
    // this result (a fresh refresh is already scheduled for the new target).
    if (!contextUsageResultIsCurrent(
      epoch: epoch,
      currentEpoch: _contextUsageEpoch,
      currentConversationId: currentConversation?.id,
      resultConversationId: convo.id,
      currentModelKey: _resolveEffectiveModelKey(),
      resultModelKey: effective,
    )) {
      return;
    }
    contextUsage.value = _computeContextUsageSnapshot(
      settings: _context.read<SettingsProvider>(),
      conversation: convo,
      providerKey: providerKey,
      modelId: modelId,
      learned: learned,
      catalogWindow: catalogWindow,
      userWindow: userWindow,
    );
  }

  void _refreshConversationCost(Conversation conversation) {
    try {
      if (currentConversation?.id != conversation.id) return;
      conversationCost.value = summarizeConversationCost(
        messages,
        versionSelections,
      );
    } catch (_) {
      conversationCost.value = null;
    }
  }

  /// Effective model for the current conversation — must mirror the
  /// send/regenerate path, including the AI Team aggregator override.
  ({String providerKey, String modelId})? _resolveEffectiveModelKey() {
    try {
      final convo = currentConversation;
      final settings = _context.read<SettingsProvider>();
      final ap = _context.read<AssistantProvider>();
      final assistant = (convo == null || convo.assistantId == null)
          ? ap.currentAssistant
          : ap.getById(convo.assistantId!);
      final mc = _messageGenerationService.getModelConfig(settings, assistant);
      var providerKey = mc.providerKey;
      var modelId = mc.modelId;
      try {
        final aiTeam = _context.read<AiTeamProvider>();
        final aggregator = aiTeam.aggregator;
        if (aiTeam.enabled && aggregator != null) {
          providerKey = aggregator.providerKey;
          modelId = aggregator.modelId;
        }
      } catch (_) {
        // AI Team unavailable (early init / tests) — base config applies.
      }
      if (providerKey == null ||
          providerKey.isEmpty ||
          modelId == null ||
          modelId.isEmpty) {
        return null;
      }
      return (providerKey: providerKey, modelId: modelId);
    } catch (_) {
      return null;
    }
  }

  ContextUsageSnapshot _computeContextUsageSnapshot({
    required SettingsProvider settings,
    required Conversation conversation,
    required String providerKey,
    required String modelId,
    required int? learned,
    required int? catalogWindow,
    required int? userWindow,
  }) {
    final messages = this.messages;
    String? streamingMessageId;
    for (var i = messages.length - 1; i >= 0; i--) {
      if (messages[i].isStreaming) {
        streamingMessageId = messages[i].id;
        break;
      }
    }
    return computeContextUsage(
      rawMessages: messages,
      versionSelections: versionSelections,
      truncateIndex: conversation.truncateIndex,
      compactBeforeIndex: conversation.compactBeforeIndex,
      enableAutoCompaction: settings.autoCompactionV1,
      learnedWindowTokens: learned,
      catalogWindowTokens: catalogWindow,
      userWindowTokens: userWindow,
      currentModelId: modelId,
      currentProviderKey: providerKey,
      streamingMessageId: streamingMessageId,
      collapseVersions: _messageBuilderService.collapseVersions,
      // Tool bodies are only cached for messages that were explicitly loaded;
      // storage fails closed (`ChatStorageNotLoadedException`) for the rest.
      // A model switch moves every message onto this estimate path, so a
      // missing cache entry must never abort the refresh (the ring would go
      // stale and the menu/sheet tap that awaits it would look dead).
      estimateMessageTokens: (m) => estimateChatMessageTokensSafe(
        m,
        readToolEvents: settings.replayToolResults
            ? _chatService.getToolEvents
            : null,
      ),
      estimateCompactedHeadTokens: (head) =>
          _estimateCompactedHeadTokens(head, settings, providerKey),
      contextCheckpoints: _chatService.getContextCheckpoints(conversation.id),
      excludedMessageIds: _chatService
          .getVideoTurnMessageIds(conversation.id)
          .allIds,
    );
  }

  /// Estimate the compacted head as one `<conversation_summary>` message,
  /// mirroring `MessageBuilderService.buildApiMessages` (same neutral
  /// assembly + `compactHistoryMessages`). Returns 0 when no summary would be
  /// produced — the real request then has no head either.
  int _estimateCompactedHeadTokens(
    List<ChatMessage> head,
    SettingsProvider settings,
    String providerKey,
  ) {
    try {
      final cfg = settings.getProviderConfig(providerKey);
      final isGoogle =
          ProviderConfig.classify(cfg.id, explicitType: cfg.providerType) ==
          ProviderKind.google;
      final api = _messageBuilderService.neutralMessagesFor(
        head,
        settings.replayToolResults,
        includeGeminiThoughtSignatures: isGoogle,
      );
      final summary = compactHistoryMessages(api);
      if (summary == null) return 0;
      return estimateApiMessageTokens(summary);
    } catch (_) {
      // Estimation must never break the chat surface.
      return 0;
    }
  }

  /// Push a snapshot only if this refresh is still the newest one for the
  /// same conversation and effective model (guards the async learned-window
  /// lookup against stale writes after a switch).
  void _setContextUsageIfCurrent({
    required int epoch,
    required String conversationId,
    required ({String providerKey, String modelId}) modelKey,
    required ContextUsageSnapshot snapshot,
  }) {
    if (_disposed) return;
    if (!contextUsageResultIsCurrent(
      epoch: epoch,
      currentEpoch: _contextUsageEpoch,
      currentConversationId: currentConversation?.id,
      resultConversationId: conversationId,
      currentModelKey: _lastUsageModelKey,
      resultModelKey: modelKey,
    )) {
      return;
    }
    contextUsage.value = snapshot; // ValueNotifier compares with ==
  }

  void _attachContextUsageListeners() {
    if (_usageListenersAttached || _disposed) return;
    _usageListenersAttached = true;
    // The catalog can be installed by a cold-start load or a background
    // refresh after the first ring snapshot. Recompute on every install so the
    // denominator catches up instead of staying `...` for the session.
    ModelCatalog.addInstallListener(_onCatalogInstalled);
    try {
      _context.read<SettingsProvider>().addListener(
        _onModelIdentityMaybeChanged,
      );
      _context.read<AssistantProvider>().addListener(
        _onModelIdentityMaybeChanged,
      );
      _context.read<AiTeamProvider>().addListener(_onModelIdentityMaybeChanged);
    } catch (_) {
      // Providers unavailable (tests / early teardown) — the ring still
      // refreshes from the discrete callbacks.
    }
  }

  void _onCatalogInstalled() {
    _scheduleContextUsageRefresh();
  }

  void _onModelIdentityMaybeChanged() {
    if (_disposed || !_contextUsageReady) return;
    final key = _resolveEffectiveModelKey();
    if (key == null) {
      // Model deselected (or providers unavailable): clear a stale ring once.
      if (_lastUsageModelKey != null || contextUsage.value != null) {
        _lastUsageModelKey = null;
        _lastUsageCatalogWindow = null;
        _scheduleContextUsageRefresh();
      }
      return;
    }
    final last = _lastUsageModelKey;
    if (last != null &&
        last.providerKey == key.providerKey &&
        last.modelId == key.modelId) {
      // The model identity is unchanged, but a Token limits edit can still
      // move the ring denominator. Compare the effective user window and
      // refresh only when it actually changed.
      final cfg = _context.read<SettingsProvider>().getProviderConfig(
        key.providerKey,
      );
      final userWindow = ModelRegistry.parseIntOverride(
        cfg.modelOverrides[key.modelId]?['contextWindow'],
      );
      final catalogWindow = ModelCatalog.instance == null
          ? null
          : ModelRegistry.catalogContextWindow(cfg, key.modelId);
      // SettingsProvider loads provider configs asynchronously. The first
      // snapshot can use a defaultsFor() config; once the real config lands,
      // the catalog window can change even though the model did not.
      if (userWindow == _lastUsageUserWindow &&
          catalogWindow == _lastUsageCatalogWindow) {
        return;
      }
    }
    _scheduleContextUsageRefresh();
  }

  // ============================================================================
  // Public Methods - Message Operations
  // ============================================================================

  Future<void> deleteMessage({
    required ChatMessage message,
    required Map<String, List<ChatMessage>> byGroup,
  }) async {
    _translations.remove(message.id);
    await _viewModel.deleteMessage(message: message, byGroup: byGroup);
    notifyListeners();
  }

  /// Cancel a running video job for one message (leaves the part history).
  Future<void> cancelVideoForMessage(String messageId) async {
    await _videoJobManager.cancelForMessage(messageId);
    _onVideoJobChanged();
  }

  Future<void> retryVideoDownload(String assistantMessageId) async {
    final ok = await _videoJobManager.retryDownload(assistantMessageId);
    if (!ok) {
      final l10n = AppLocalizations.of(_context);
      if (l10n != null) {
        showAppSnackBar(
          _context,
          message: l10n.videoJobStillGenerating,
          type: NotificationType.warning,
        );
      }
    }
    _onVideoJobChanged();
  }

  /// Re-run a video prompt as a NEW turn/job using the original model.
  Future<void> regenerateVideoTurn(VideoGenerationUIPart part) async {
    final conversation = currentConversation;
    if (conversation == null) return;
    final result = await _viewModel.chatActions.regenerateVideoTurn(
      conversation: conversation,
      part: part,
    );
    if (!result.success) {
      if (result.errorMessage == 'video_model_unavailable') {
        _viewModel.onWarning?.call('video_model_unavailable');
      } else if (result.errorMessage == 'video_source_too_large') {
        _viewModel.onWarning?.call('video_source_too_large');
      } else if (result.errorMessage == 'video_first_frame_required') {
        _viewModel.onWarning?.call('video_first_frame_required');
      } else if (result.errorMessage == 'option_not_supported') {
        _viewModel.onWarning?.call('option_not_supported');
      } else if (result.errorMessage != 'empty_input' &&
          result.errorMessage != 'video_invalid_request') {
        _viewModel.onError?.call(result.errorMessage ?? 'unknown_error');
      }
      return;
    }
    _onVideoJobChanged();
    _scrollToBottomSoon();
  }

  /// Paired delete when the user deletes either side of a video turn.
  Future<void> deleteVideoTurnByMessageId(String messageId) async {
    await _videoJobManager.cancelForMessage(messageId);
    final pair = _chatService.findVideoTurnPair(messageId);
    if (pair == null) return;
    VideoGenerationUIPart? part;
    try {
      final parts = await _chatService.videoPartsForMessages(<String>[
        pair.assistantMessageId,
      ]);
      if (parts.isNotEmpty) part = parts.first;
    } catch (_) {}
    if (part != null) {
      await deleteVideoTurn(part);
      return;
    }
    await _chatService.deleteVideoTurnPair(
      userMessageId: pair.userMessageId,
      assistantMessageId: pair.assistantMessageId,
    );
    _streamController.setVideoPart(pair.assistantMessageId, null);
    final conv = currentConversation;
    if (conv != null) _chatController.setCurrentConversation(conv);
    _onVideoJobChanged();
  }

  /// Paired delete for a video turn: cancel job, delete both messages + part,
  /// delete local files best-effort, reload the current message list.
  Future<void> deleteVideoTurn(VideoGenerationUIPart part) async {
    final pair =
        _chatService.findVideoTurnPair(part.messageId) ??
        (userMessageId: part.userMessageId, assistantMessageId: part.messageId);
    await _videoJobManager.cancelForMessage(part.messageId);
    await _videoJobManager.cancelForMessage(pair.userMessageId);
    await _chatService.deleteVideoTurnPair(
      userMessageId: pair.userMessageId,
      assistantMessageId: pair.assistantMessageId,
    );
    try {
      await GeneratedVideoStore.deleteFiles(<String?>[
        part.resultPath,
        part.posterPath,
      ]);
    } catch (_) {}
    _streamController.setVideoPart(pair.assistantMessageId, null);
    _streamController.clearMessageState(pair.assistantMessageId);
    final conv = currentConversation;
    if (conv != null) {
      _chatController.setCurrentConversation(conv);
    }
    _onVideoJobChanged();
  }

  void _onVideoJobChanged() {
    if (_disposed) return;
    for (final m in List<ChatMessage>.of(messages)) {
      if (m.role != 'assistant') continue;
      final part = _chatService.getVideoGenerationPart(m.id);
      _streamController.setVideoPart(m.id, part);
    }
    final cid = currentConversation?.id;
    if (cid != null && cid.isNotEmpty && _appInForeground) {
      _videoJobManager.markConversationVideoSeen(cid);
    }
    notifyListeners();
  }

  Future<void> forkConversation(ChatMessage message) async {
    if (currentConversation == null) return;
    if (!isDesktopPlatform) {
      await _convoFadeController.reverse();
    }

    await _viewModel.forkConversation(message);
    notifyListeners();
    try {
      await WidgetsBinding.instance.endOfFrame;
    } catch (_) {}
    _scrollToBottom(animate: false);
    if (!isDesktopPlatform) {
      await _convoFadeController.forward();
    }
  }

  Future<void> editMessage(ChatMessage message) async {
    startEditingMessage(message);
  }

  Future<void> translateMessage(ChatMessage message) async {
    final l10n = AppLocalizations.of(_context)!;

    final result = await _translationService.translateMessage(
      message: message,
      onTranslationStarted: () {
        final loadingMessage = message.copyWith(
          translation: l10n.homePageTranslating,
        );
        final index = messages.indexWhere((m) => m.id == message.id);
        if (index != -1) {
          messages[index] = loadingMessage;
        }
        _translations[message.id] = TranslationData();
        notifyListeners();
      },
      onTranslationUpdate: (translation) {
        final updatingMessage = message.copyWith(translation: translation);
        final index = messages.indexWhere((m) => m.id == message.id);
        if (index != -1) {
          messages[index] = updatingMessage;
        }
        notifyListeners();
      },
      onTranslationCleared: () {
        final clearedMessage = message.copyWith(translation: '');
        final index = messages.indexWhere((m) => m.id == message.id);
        if (index != -1) {
          messages[index] = clearedMessage;
        }
        _translations.remove(message.id);
        notifyListeners();
      },
    );

    if (result.isCancelled) return;

    if (result.type == TranslationResultType.noModelConfigured) {
      showAppSnackBar(
        _context,
        message: l10n.homePagePleaseSetupTranslateModel,
        type: NotificationType.warning,
      );
      return;
    }

    if (result.type == TranslationResultType.error) {
      showAppSnackBar(
        _context,
        message: l10n.homePageTranslateFailed(result.errorMessage ?? ''),
        type: NotificationType.error,
      );
    }
  }

  Future<void> speakMessage(ChatMessage message) async {
    await _speakAssistantMessage(message, autoPlay: false);
  }

  Future<void> _speakAssistantMessage(
    ChatMessage message, {
    required bool autoPlay,
  }) async {
    final tts = _context.read<TtsProvider>();
    if (!autoPlay && tts.playbackState.isActive) {
      await tts.stop();
      return;
    }

    if (PlatformUtils.isDesktopTarget) {
      final sp = _context.read<SettingsProvider>();
      final hasNetworkTts = sp.selectedTtsService != null;
      if (!hasNetworkTts && !tts.isAvailable) {
        showAppSnackBar(
          _context,
          message: AppLocalizations.of(_context)!.desktopTtsPleaseAddProvider,
          type: NotificationType.warning,
        );
        return;
      }
    }

    final sp = _context.read<SettingsProvider>();
    final text = TtsTextSelection.apply(
      message.content,
      mode: sp.ttsTextSelectionMode,
    );
    if (text.trim().isEmpty) return;
    await tts.speak(text);
  }

  void shareMessage(int messageIndex, List<ChatMessage> messageList) {
    startMessageSelection(messageIndex: messageIndex, messageList: messageList);
  }

  /// Opens the export-format sheet for whole conversations.
  ///
  /// This is the sidebar "Export" entry point: it skips the message-selection
  /// step used by [shareMessage] and exports every user/assistant message of
  /// each conversation. A single conversation opens the regular export sheet;
  /// multiple conversations open the batch panel (one format, one file each).
  Future<void> exportConversations(List<String> conversationIds) async {
    final bundles = <ChatExportBundle>[];
    for (final id in conversationIds) {
      final conversation = _chatService.getConversation(id);
      if (conversation == null) continue;
      try {
        await _chatService.ensureConversationLoaded(id);
      } catch (_) {
        continue;
      }
      if (!_context.mounted) return;
      List<ChatMessage> stored;
      try {
        stored = List<ChatMessage>.of(_chatService.getMessages(id));
      } catch (_) {
        continue;
      }
      // Use the conversation's own persisted version selections; the
      // controller's in-memory map only describes the currently open chat.
      final collapsed = _messageBuilderService.collapseVersions(
        stored,
        _chatService.getVersionSelections(id),
      );
      final messages = collapsed
          .where((m) => m.role == 'user' || m.role == 'assistant')
          .toList(growable: false);
      if (messages.isEmpty) continue;
      try {
        await _chatService.ensureToolEventsLoaded(messages.map((m) => m.id));
      } catch (_) {}
      bundles.add(
        ChatExportBundle(conversation: conversation, messages: messages),
      );
    }
    if (bundles.isEmpty) return;
    if (!_context.mounted) return;
    await showConversationsExportSheet(_context, bundles: bundles);
  }

  void startMessageSelection({
    required int messageIndex,
    required List<ChatMessage> messageList,
  }) {
    dismissKeyboard();
    _selecting = true;
    _selectedItems.clear();
    for (int i = 0; i <= messageIndex && i < messageList.length; i++) {
      final m = messageList[i];
      final enabled = (m.role == 'user' || m.role == 'assistant');
      if (enabled) _selectedItems.add(m.id);
    }
    notifyListeners();
  }

  Future<void> confirmSelection() async {
    final convo = currentConversation;
    if (convo == null) return;
    final collapsed = collapseVersions(messages);
    final selected = <ChatMessage>[];
    for (final m in collapsed) {
      if (_selectedItems.contains(m.id)) selected.add(m);
    }
    if (selected.isEmpty) {
      final l10n = AppLocalizations.of(_context)!;
      showAppSnackBar(
        _context,
        message: l10n.homePageSelectMessagesToShare,
        type: NotificationType.info,
      );
      return;
    }
    _selecting = false;
    notifyListeners();
    await showChatExportSheet(
      _context,
      conversation: convo,
      selectedMessages: selected,
    );
    _selectedItems.clear();
    notifyListeners();
  }

  void cancelSelection() {
    _selecting = false;
    _selectedItems.clear();
    notifyListeners();
  }

  void toggleSelection(String messageId, bool selected) {
    if (selected) {
      _selectedItems.add(messageId);
    } else {
      _selectedItems.remove(messageId);
    }
    notifyListeners();
  }

  // ============================================================================
  // Public Methods - Version Management
  // ============================================================================

  Future<void> setSelectedVersion(String groupId, int version) async {
    versionSelections[groupId] = version;
    await _chatService.setSelectedVersion(
      currentConversation!.id,
      groupId,
      version,
    );
    notifyListeners();
  }

  List<ChatMessage> collapseVersions(List<ChatMessage> items) {
    return _chatController.collapseVersions(items);
  }

  // ============================================================================
  // Public Methods - UI State
  // ============================================================================

  void toggleReasoning(String messageId) {
    final r = reasoning[messageId];
    if (r != null) {
      r.expanded = !r.expanded;
      // Check if reasoning is still loading (finishedAt == null means streaming)
      // This is O(1) - no list traversal needed
      final isStillStreaming = r.finishedAt == null && r.text.isNotEmpty;
      if (isStillStreaming && streamingContentNotifier.hasNotifier(messageId)) {
        // For actively streaming messages, use lightweight notifier update
        streamingContentNotifier.forceRebuild(messageId);
      } else {
        // For non-streaming messages, trigger full page rebuild
        notifyListeners();
      }
    }
  }

  void toggleTranslation(String messageId) {
    final t = _translations[messageId];
    if (t != null) {
      t.expanded = !t.expanded;
      notifyListeners();
    }
  }

  void toggleReasoningSegment(String messageId, int segmentIndex) {
    final segments = reasoningSegments[messageId];
    if (segments != null && segmentIndex < segments.length) {
      final seg = segments[segmentIndex];
      seg.expanded = !seg.expanded;
      // Check if this segment is still loading (finishedAt == null means streaming)
      // This is O(1) - no list traversal needed
      final isStillStreaming = seg.finishedAt == null && seg.text.isNotEmpty;
      if (isStillStreaming && streamingContentNotifier.hasNotifier(messageId)) {
        // For actively streaming messages, use lightweight notifier update
        streamingContentNotifier.forceRebuild(messageId);
      } else {
        // For non-streaming messages, trigger full page rebuild
        notifyListeners();
      }
    }
  }

  void setDragHovering(bool hovering) {
    _isDragHovering = hovering;
    notifyListeners();
  }

  // ============================================================================
  // Public Methods - Sidebar Management
  // ============================================================================

  void toggleTabletSidebar() {
    dismissKeyboard();
    try {
      if (_context.read<SettingsProvider>().hapticsOnDrawer) {
        Haptics.drawerPulse();
      }
    } catch (_) {}
    _tabletSidebarOpen = !_tabletSidebarOpen;
    notifyListeners();
    try {
      _context.read<SettingsProvider>().setDesktopSidebarOpen(
        _tabletSidebarOpen,
      );
    } catch (_) {}
  }

  void toggleRightSidebar() {
    dismissKeyboard();
    try {
      if (_context.read<SettingsProvider>().hapticsOnDrawer) {
        Haptics.drawerPulse();
      }
    } catch (_) {}
    _rightSidebarOpen = !_rightSidebarOpen;
    notifyListeners();
    try {
      _context.read<SettingsProvider>().setDesktopRightSidebarOpen(
        _rightSidebarOpen,
      );
    } catch (_) {}
  }

  void updateSidebarWidth(double dx) {
    _embeddedSidebarWidth = (_embeddedSidebarWidth + dx).clamp(
      _sidebarMinWidth,
      _sidebarMaxWidth,
    );
    notifyListeners();
  }

  void saveSidebarWidth() {
    try {
      _context.read<SettingsProvider>().setDesktopSidebarWidth(
        _embeddedSidebarWidth,
      );
    } catch (_) {}
  }

  void updateRightSidebarWidth(double dx) {
    _rightSidebarWidth = (_rightSidebarWidth - dx).clamp(
      _sidebarMinWidth,
      _sidebarMaxWidth,
    );
    notifyListeners();
  }

  void saveRightSidebarWidth() {
    try {
      _context.read<SettingsProvider>().setDesktopRightSidebarWidth(
        _rightSidebarWidth,
      );
    } catch (_) {}
  }

  // ============================================================================
  // Public Methods - Drawer
  // ============================================================================

  void onDrawerValueChanged(double value) {
    if (_lastDrawerValue <= 0.01 && value > 0.01) {
      dismissKeyboard();
    }
    if (_lastDrawerValue < 0.95 && value >= 0.95) {
      try {
        if (_context.read<SettingsProvider>().hapticsOnDrawer) {
          Haptics.drawerPulse();
        }
      } catch (_) {}
    }
    if (_lastDrawerValue > 0.05 && value <= 0.05) {
      try {
        if (_context.read<SettingsProvider>().hapticsOnDrawer) {
          Haptics.drawerPulse();
        }
      } catch (_) {}
    }
    _lastDrawerValue = value;
  }

  // ============================================================================
  // Public Methods - Input
  // ============================================================================

  void dismissKeyboard() {
    _inputFocus.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();
    try {
      SystemChannels.textInput.invokeMethod('TextInput.hide');
    } catch (_) {}
  }

  void measureInputBar() {
    try {
      final ctx = _inputBarKey.currentContext;
      if (ctx == null) return;
      final box = ctx.findRenderObject() as RenderBox?;
      if (box == null) return;
      final h = box.size.height;
      if ((_inputBarHeight - h).abs() > 1.0) {
        _inputBarHeight = h;
        notifyListeners();
      }
    } catch (_) {}
  }

  // ============================================================================
  // Public Methods - Quick Phrases
  // ============================================================================

  Future<void> handleQuickPhraseSelection(QuickPhrase? selected) async {
    if (selected == null) return;
    final text = _inputController.text;
    final selection = _inputController.selection;
    final start = (selection.start >= 0 && selection.start <= text.length)
        ? selection.start
        : text.length;
    final end =
        (selection.end >= 0 &&
            selection.end <= text.length &&
            selection.end >= start)
        ? selection.end
        : start;

    final newText = text.replaceRange(start, end, selected.content);
    _inputController.value = _inputController.value.copyWith(
      text: newText,
      selection: TextSelection.collapsed(
        offset: start + selected.content.length,
      ),
      composing: TextRange.empty,
    );
    notifyListeners();
  }

  // ============================================================================
  // Public Methods - File Upload
  // ============================================================================

  Future<void> onPickPhotos() => _fileUploadService.onPickPhotos();
  Future<void> onPickCamera() => _fileUploadService.onPickCamera(_context);
  Future<void> onPickFiles() => _fileUploadService.onPickFiles();

  Future<void> onSketch() async {
    if (!_context.mounted) return;
    final path = await SketchFlow.open(
      _context,
      request: const SketchRequest(),
    );
    if (path == null || !_context.mounted) return;
    _mediaController.addImages(<String>[path]);
  }

  Future<void> onAnnotateImage(int index) async {
    if (!_context.mounted) return;
    final paths = _mediaController.imagePaths;
    if (index < 0 || index >= paths.length) return;
    final path = paths[index];
    if (path.startsWith('data:') ||
        path.startsWith('http://') ||
        path.startsWith('https://')) {
      final l10n = AppLocalizations.of(_context);
      if (l10n != null && _context.mounted) {
        showAppSnackBar(
          _context,
          message: l10n.sketchAnnotateUnsupported,
          type: NotificationType.error,
        );
      }
      return;
    }
    final newPath = await SketchFlow.open(
      _context,
      request: SketchRequest(backgroundPath: path),
    );
    if (newPath == null || !_context.mounted) return;
    // Replace in place; never delete the old file (plan §12.3).
    _mediaController.replaceImageAt(index, newPath);
  }

  Future<int> importSharedFiles(List<Object?> files) =>
      _fileUploadService.importSharedFiles(files);
  Future<void> onFilesDroppedDesktop(List<XFile> files) =>
      _fileUploadService.onFilesDroppedDesktop(files);

  // ============================================================================
  // Public Methods - Scroll
  // ============================================================================

  void scrollToBottom({bool animate = true}) =>
      _scrollToBottom(animate: animate);
  void forceScrollToBottom() => _scrollCtrl.forceScrollToBottom();
  void forceScrollToBottomSoon({bool animate = true}) =>
      _scrollCtrl.forceScrollToBottomSoon(
        animate: animate,
        postSwitchDelay: _postSwitchScrollDelay,
      );

  Future<void> scrollToMessageId(String targetId) async {
    final collapsed = collapseVersions(messages);
    await _scrollCtrl.scrollToMessageId(
      targetId: targetId,
      messages: collapsed,
      messageKeys: _messageKeys,
      getViewportBounds: _getViewportBounds,
      getViewHeight: () => MediaQuery.sizeOf(_context).height,
    );
  }

  Future<void> jumpToPreviousQuestion() async {
    final collapsed = collapseVersions(messages);
    await _scrollCtrl.jumpToPreviousQuestion(
      messages: collapsed,
      messageKeys: _messageKeys,
      getViewportBounds: _getViewportBounds,
    );
  }

  Future<void> jumpToNextQuestion() async {
    final collapsed = collapseVersions(messages);
    await _scrollCtrl.jumpToNextQuestion(
      messages: collapsed,
      messageKeys: _messageKeys,
      getViewportBounds: _getViewportBounds,
    );
  }

  void scrollToTop({bool animate = true}) {
    _scrollCtrl.scrollToTop(animate: animate);
  }

  // ============================================================================
  // Public Methods - Model Checks
  // ============================================================================

  bool isReasoningModel(String providerKey, String modelId) {
    return _generationController.isReasoningModel(providerKey, modelId);
  }

  bool isToolModel(String providerKey, String modelId) {
    return _generationController.isToolModel(providerKey, modelId);
  }

  bool isReasoningEnabled(int? budget) {
    if (budget == null) return true;
    if (budget == -1) return true;
    return budget >= 1024;
  }

  // ============================================================================
  // Public Methods - Helpers
  // ============================================================================

  String titleForLocale() => _titleForLocale(_context);

  /// Voice turns bypass the composer, so the voice screen forwards its
  /// finished-turn conversation ids here for title generation.
  Future<void> generateTitleFor(String conversationId) =>
      _viewModel.generateTitleFor(conversationId);

  /// Whether the current conversation's context boundary sits at the tail —
  /// the next `clearContext()` tap RESTORES the earlier messages.
  ///
  /// Single source of truth for the context-management UI (desktop anchored
  /// menu + mobile sheet): both read the state from here so the label always
  /// names the action the next tap performs.
  bool get isContextIsolated => currentConversation?.isContextIsolated ?? false;

  /// Context-management action label, following the toggle state.
  String clearContextLabel() {
    final l10n = AppLocalizations.of(_context)!;
    return isContextIsolated
        ? l10n.bottomToolsSheetRestoreContext
        : l10n.bottomToolsSheetIsolateContext;
  }

  /// Context-management action description, following the toggle state.
  String clearContextDescription() {
    final l10n = AppLocalizations.of(_context)!;
    return isContextIsolated
        ? l10n.bottomToolsSheetRestoreContextDesc
        : l10n.bottomToolsSheetIsolateContextDesc;
  }

  /// Context-management action icon, following the toggle state.
  IconData clearContextIcon() =>
      isContextIsolated ? Lucide.RotateCcw : Lucide.SeparatorHorizontal;

  String? currentStreamingMessageId() {
    for (int i = messages.length - 1; i >= 0; i--) {
      final m = messages[i];
      if (m.role == 'assistant' && m.isStreaming) return m.id;
    }
    return null;
  }

  /// Current conversation plan, projected from its tool events (Phase 3).
  Future<TodoState?> loadTodoPlan() => _viewModel.chatActions.currentTodoPlan();

  /// Appends a `write_todos(todos: [])` event to the active branch.
  Future<bool> clearTodoPlan() => _viewModel.chatActions.clearTodoPlan();

  bool shouldPinStreamingIndicator(String? messageId) {
    if (messageId == null) return false;
    if (_scrollCtrl.isUserScrolling) return false;
    if (!_scrollCtrl.hasEnoughContentToScroll(56.0)) return false;
    if (!_scrollCtrl.isNearBottom(48)) return false;
    return true;
  }

  /// Transform raw content using assistant regexes.
  String transformAssistantContent(
    stream_ctrl.StreamingState state, [
    String? raw,
  ]) {
    return applyAssistantRegexes(
      raw ?? state.fullContentRaw,
      assistant: state.ctx.assistant,
      scope: AssistantRegexScope.assistant,
      visual: false,
    );
  }

  // ============================================================================
  // Lifecycle Management
  // ============================================================================

  void onAppLifecycleStateChanged(AppLifecycleState state) {
    _appInForeground = (state == AppLifecycleState.resumed);
    if (state == AppLifecycleState.resumed) {
      _videoJobManager.resume();
      ScreenWakelock.reassert();
      return;
    }
    // 背景時取消網路聽寫：不送半段、不把 partial 寫進輸入框。
    // `inactive` 不取消（權限對話框／控制中心會短暫進入此狀態）。
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _videoJobManager.pause();
      if (_networkDictation != null) {
        _cancelNetworkDictation();
      }
      // A backgrounded app is the documented flush point for idle digests.
      unawaited(_viewModel.flushRecentChatsDigests());
    }
  }

  void onDidPopNext() {
    if (isDesktopPlatform) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _inputFocus.requestFocus();
      });
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => dismissKeyboard());
    }
  }

  void onDidPushNext() {
    dismissKeyboard();
    // Deliberately no digest flush here: `didPushNext` also fires for every
    // dialog/sheet route, and flushing would spend one model call per pending
    // conversation on mere navigation. Conversation switches flush the one
    // conversation that is actually being left.
  }

  /// Drops the current conversation's frozen `<recent_chats>` snapshot so the
  /// next request rebuilds it (context-management sheet row).
  Future<bool> refreshRecentChatsSnapshot() async {
    final id = currentConversation?.id;
    if (id == null) return false;
    return _viewModel.refreshRecentChatsSnapshot(id);
  }

  // ============================================================================
  // Private Methods
  // ============================================================================

  String _titleForLocale(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return l10n.titleForLocale;
  }

  void _scrollToBottom({bool animate = true}) =>
      _scrollCtrl.scrollToBottom(animate: animate);
  void _scrollToBottomSoon({bool animate = true}) =>
      _scrollCtrl.scrollToBottomSoon(animate: animate);

  (double, double) _getViewportBounds() {
    final size = MediaQuery.sizeOf(_context);
    final padding = MediaQuery.paddingOf(_context);
    final double listTop = kToolbarHeight + padding.top;
    final double listBottom =
        size.height - padding.bottom - _inputBarHeight - 8;
    return (listTop, listBottom);
  }

  void _restoreMessageUiState() {
    for (int i = 0; i < messages.length; i++) {
      final m = messages[i];
      if (m.role == 'assistant') {
        _streamController.restoreMessageUiState(
          m,
          getToolPartSummariesFromDb: (id) =>
              _chatService.getToolPartSummaries(id),
          getGeminiThoughtSigFromDb: (id) =>
              _chatService.getGeminiThoughtSignature(id),
          getAnswerReviewFromDb: (id) => _chatService.getAnswerReview(id),
          getVideoPartFromDb: (id) => _chatService.getVideoGenerationPart(id),
        );

        final cleanedContent = _streamController.captureGeminiThoughtSignature(
          m.content,
          m.id,
        );
        if (cleanedContent != m.content) {
          final updated = m.copyWith(content: cleanedContent);
          messages[i] = updated;
          unawaited(_chatService.updateMessage(m.id, content: cleanedContent));
        }

        _scheduleInlineImageSanitize(
          m.id,
          latestContent: messages[i].content,
          immediate: true,
        );
      }

      if (m.translation != null && m.translation!.isNotEmpty) {
        final td = TranslationData();
        td.expanded = false;
        _translations[m.id] = td;
      }
    }
  }

  void _scheduleInlineImageSanitize(
    String messageId, {
    String? latestContent,
    bool immediate = false,
  }) {
    final snapshot =
        latestContent ??
        (() {
          final idx = messages.indexWhere((m) => m.id == messageId);
          return idx == -1 ? '' : messages[idx].content;
        })();
    if (snapshot.isEmpty ||
        !snapshot.contains('data:image') ||
        !snapshot.contains('base64,')) {
      return;
    }

    _streamController.scheduleInlineImageSanitize(
      messageId,
      latestContent: snapshot,
      immediate: immediate,
      onSanitized: (id, sanitized) async {
        await _chatService.updateMessage(id, content: sanitized);
        final i = messages.indexWhere((m) => m.id == id);
        if (i != -1) {
          messages[i] = messages[i].copyWith(content: sanitized);
        }
        notifyListeners();
      },
    );
  }

  String _appendGeminiThoughtSignatureForApi(
    ChatMessage message,
    String content,
  ) {
    return _streamController.appendGeminiThoughtSignatureForApi(
      message,
      content,
    );
  }

  Future<void> _onMcpChanged() async {
    // Kept for potential future use
  }

  // ============================================================================
  // Disposal
  // ============================================================================

  @override
  void dispose() {
    _disposed = true;
    _cancelDictationWatchdog();
    // 若仍在聽寫（含暫停以外的聆聽中狀態），釋放麥克風。
    _stopDictationEngine();
    _networkDictationSub?.cancel();
    _networkDictationSub = null;
    final networkSession = _networkDictation;
    _networkDictation = null;
    if (networkSession != null) {
      // dispose 也要釋放 iOS/macOS 的 dictation audio session。
      unawaited(PlatformAudioSetup.endDictationAudioSession());
      unawaited(networkSession.cancel());
      unawaited(networkSession.dispose());
    }
    _convoFadeController.dispose();
    _mcpProvider?.removeListener(_onMcpChanged);
    _scrollCtrl.dispose();
    try {
      _chatActionSub?.cancel();
    } catch (_) {}
    if (_usageListenersAttached) {
      try {
        _context.read<SettingsProvider>().removeListener(
          _onModelIdentityMaybeChanged,
        );
        _context.read<AssistantProvider>().removeListener(
          _onModelIdentityMaybeChanged,
        );
        _context.read<AiTeamProvider>().removeListener(
          _onModelIdentityMaybeChanged,
        );
      } catch (_) {}
      ModelCatalog.removeInstallListener(_onCatalogInstalled);
    }
    _contextUsageReady = false;
    _contextUsageDebounce?.cancel();
    _contextUsageEpoch++;
    contextUsage.dispose();
    conversationCost.dispose();
    _chatController.dispose();
    _streamController.dispose();
    _videoJobManager.removeListener(_onVideoJobChanged);
    _videoJobManager.dispose();
    super.dispose();
  }
}
