import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import 'window_size_manager.dart';

import 'dart:async';

/// Handles desktop window initialization and persistence (size/position/maximized).
class DesktopWindowController with WindowListener {
  DesktopWindowController._();
  static final DesktopWindowController instance = DesktopWindowController._();

  final WindowSizeManager _sizeMgr = const WindowSizeManager();
  bool _attached = false;
  // Debounce timers to avoid frequent disk writes during drag/resize
  Timer? _moveDebounce;
  Timer? _resizeDebounce;
  static const _debounceDuration = Duration(milliseconds: 400);

  /// The native window title is set in `windows/runner/main.cpp`; window
  /// options are applied before the runner shows the window on the first
  /// Flutter frame.
  Future<void> initializeAndShow() async {
    if (kIsWeb) return;
    final isWindows = defaultTargetPlatform == TargetPlatform.windows;
    final isMac = defaultTargetPlatform == TargetPlatform.macOS;
    final isLinux = defaultTargetPlatform == TargetPlatform.linux;
    if (!isWindows && !isMac && !isLinux) return;

    await windowManager.ensureInitialized();
    if (isWindows) {
      // Hidden native title bar for the custom Flutter bar. This used to be
      // done in main() and then `ensureInitialized()` was repeated here.
      await windowManager.setTitleBarStyle(TitleBarStyle.hidden);
    } else {
      // Windows' `waitUntilReadyToShow` only initializes an unused taskbar
      // object and then performs three fullscreen/minimized queries. Skip it
      // there; the runner shows the window on the first Flutter frame.
      // `WindowOptions(title:)` used to apply this on macOS/Linux.
      await windowManager.setTitle('OmniChat');
      await windowManager.waitUntilReadyToShow();
    }

    final initialSize = await _sizeMgr.getInitialSize();
    const minSize = Size(
      WindowSizeManager.minWindowWidth,
      WindowSizeManager.minWindowHeight,
    );
    // On macOS rely on Cocoa autosave; do not set size/position from Dart.
    final savedPos = isMac ? null : await _sizeMgr.getPosition();
    final wasMax = isWindows ? await _sizeMgr.getWindowMaximized() : false;

    if (!isMac) {
      await windowManager.setMinimumSize(minSize);
      // One IPC call for size + position (separate setSize/setPosition calls
      // used two and could jump twice on multi-DPI setups). The previous
      // `maximumSize` cap and window title are defaults and are not re-applied.
      await windowManager.setBounds(
        null,
        position: savedPos,
        size: initialSize,
      );
    }

    if (isWindows) {
      // The native runner shows the window in SetNextFrameCallback with
      // SW_SHOWNORMAL. Showing it here would flash an empty frame, and
      // maximizing before that callback runs is undone by SW_SHOWNORMAL
      // (which restores a maximized window), so restore the maximized state
      // only after the first frame has been presented.
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        try {
          await windowManager.focus();
          if (wasMax) {
            await Future<void>.delayed(const Duration(milliseconds: 150));
            await windowManager.maximize();
          }
        } catch (_) {}
      });
    } else {
      await windowManager.show();
      await windowManager.focus();
    }

    _attachListeners();
  }

  void _attachListeners() {
    if (_attached) return;
    windowManager.addListener(this);
    _attached = true;
  }

  @override
  void onWindowResize() async {
    // Throttle saves while resizing to reduce jank
    _resizeDebounce?.cancel();
    _resizeDebounce = Timer(_debounceDuration, () async {
      try {
        final isMax = await windowManager.isMaximized();
        if (!isMax) {
          final s = await windowManager.getSize();
          await _sizeMgr.setSize(s);
        }
      } catch (_) {}
    });
  }

  @override
  void onWindowMove() async {
    // Debounce position persistence during drag to avoid main-isolate IO on every move
    _moveDebounce?.cancel();
    _moveDebounce = Timer(_debounceDuration, () async {
      try {
        final offset = await windowManager.getPosition();
        await _sizeMgr.setPosition(offset);
      } catch (_) {}
    });
  }

  @override
  void onWindowMaximize() async {
    try {
      await _sizeMgr.setWindowMaximized(true);
      // Mark position as origin placeholder to avoid stale restore when maximized.
      await _sizeMgr.setPosition(const Offset(0, 0));
    } catch (_) {}
  }

  @override
  void onWindowUnmaximize() async {
    try {
      await _sizeMgr.setWindowMaximized(false);
      // Capture current position on restore from maximized.
      final offset = await windowManager.getPosition();
      await _sizeMgr.setPosition(offset);
    } catch (_) {}
  }

  // Persist fullscreen transitions similarly to maximize/unmaximize to
  // keep state consistent across platforms and avoid position jumps.
  @override
  void onWindowEnterFullScreen() async {
    try {
      await _sizeMgr.setWindowMaximized(true);
      await _sizeMgr.setPosition(const Offset(0, 0));
    } catch (_) {}
  }

  @override
  void onWindowLeaveFullScreen() async {
    try {
      await _sizeMgr.setWindowMaximized(false);
      final offset = await windowManager.getPosition();
      await _sizeMgr.setPosition(offset);
    } catch (_) {}
  }
}
