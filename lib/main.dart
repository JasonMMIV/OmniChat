import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart'
    show
        kIsWeb,
        defaultTargetPlatform,
        TargetPlatform,
        LicenseRegistry,
        LicenseEntryWithLineBreaks;

import 'dart:async';

import 'package:flutter_localizations/flutter_localizations.dart';

import 'l10n/app_localizations.dart';
import 'features/home/pages/home_page.dart';
import 'desktop/desktop_home_page.dart';

import 'package:flutter/services.dart';

import 'desktop/desktop_window_controller.dart';
import 'desktop/desktop_tray_controller.dart';
import 'core/services/background/background_run_presentation.dart';
// import 'package:logging/logging.dart' as logging;
// Theme is now managed in SettingsProvider
import 'theme/theme_factory.dart';
import 'theme/palettes.dart';

import 'package:provider/provider.dart';
import 'package:dynamic_color/dynamic_color.dart';

import 'core/providers/chat_provider.dart';
import 'core/providers/user_provider.dart';
import 'core/providers/settings_provider.dart';
import 'core/providers/mcp_provider.dart';
import 'core/providers/tts_provider.dart';
import 'core/providers/assistant_provider.dart';
import 'core/providers/tag_provider.dart';
import 'core/providers/update_provider.dart';
import 'core/providers/quick_phrase_provider.dart';
import 'core/providers/instruction_injection_provider.dart';
import 'core/providers/skills_provider.dart';
import 'core/services/shell/android/android_sandbox_service.dart';
import 'core/services/skills/skill_service.dart';
import 'core/services/model_catalog/model_catalog_service.dart';
import 'core/services/model_list_metadata_cache.dart';
import 'core/services/auth/codex_client_version.dart';
import 'core/services/auth/provider_oauth_service.dart';
import 'core/providers/ai_team_provider.dart';
import 'core/providers/memory_provider.dart';
import 'core/providers/backup_provider.dart';
import 'core/providers/hotkey_provider.dart';
import 'core/services/chat/chat_service.dart';
import 'core/services/mcp/mcp_tool_service.dart';
import 'core/services/mcp/academic/academic_server.dart';
import 'core/services/logging/flutter_logger.dart';
import 'utils/app_directories.dart';
import 'utils/sandbox_path_resolver.dart';
import 'shared/widgets/app_overlays.dart';

import 'package:google_fonts/google_fonts.dart';
import 'package:system_fonts/system_fonts.dart';
import 'package:flutter/painting.dart' show PaintingBinding;

import 'dart:io'
    show
        HttpOverrides,
        Platform; // kept for global override usage inside provider

import 'core/services/android_background.dart';
import 'core/services/notification_service.dart';

import 'package:shared_preferences/shared_preferences.dart';

final RouteObserver<ModalRoute<dynamic>> routeObserver =
    RouteObserver<ModalRoute<dynamic>>();
bool _didCheckUpdates = false; // one-time update check flag
bool _didEnsureAssistants = false; // ensure defaults after l10n ready
bool _didEnsureSystemFonts = false; // one-time system fonts load when needed

Future<void> main() async {
  await runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      FlutterLogger.installGlobalHandlers();
      try {
        final prefs = await SharedPreferences.getInstance();
        final enabled = prefs.getBool('flutter_log_enabled_v1') ?? false;
        await FlutterLogger.setEnabled(enabled);
      } catch (_) {}
      // Trim Flutter global image cache to reduce memory pressure from large images
      try {
        PaintingBinding.instance.imageCache.maximumSize = 200;
        PaintingBinding.instance.imageCache.maximumSizeBytes =
            48 << 20; // ~48MB
      } catch (_) {}
      // The launch steps below are independent: restoring the native window,
      // caching platform directories and the MCP migrations. Kick them off
      // together and await once so launch latency is the slowest step instead
      // of their sum. The models.dev catalog is not awaited at all: the home
      // controller subscribes to `ModelCatalog.addInstallListener`, so a late
      // install refreshes the UI instead of blocking the first frame.
      Future<void> swallow<T>(Future<T> future) async {
        try {
          await future;
        } catch (_) {}
      }

      // Desktop window setup (hidden title bar + persisted bounds). The
      // controller owns ensureInitialized() and the Windows title-bar style.
      final windowInit = swallow(_initDesktopWindow());
      // Avoid preloading all system fonts at launch (huge memory on desktop)
      // Debug logging and global error handlers were enabled previously for diagnosis.
      // They are commented out now per request to reduce log noise.
      // FlutterError.onError = (FlutterErrorDetails details) { ... };
      // WidgetsBinding.instance.platformDispatcher.onError = (Object error, StackTrace stack) { ... };
      // logging.Logger.root.level = logging.Level.ALL;
      // logging.Logger.root.onRecord.listen((rec) { ... });
      // Cache current Documents directory to fix sandboxed absolute paths on iOS
      final sandboxPaths = swallow(SandboxPathResolver.init());
      // P2-5: probe the Android PRoot sandbox before the first chat request so
      // `shell_exec` is advertised only when the rootfs is actually ready.
      // Non-Android returns an unsupported status without touching a channel.
      final androidSandbox = swallow(AndroidSandboxService.instance.refresh());
      // Migrate the retired @kelivo/fetch MCP entry before SettingsProvider
      // loads, otherwise its async load reads the default `true` and the
      // migrated `web_fetch_enabled_v1` value never reaches the UI. The
      // built-in image server rename must run before any provider lists tools
      // (see McpProvider migration docs).
      final mcpMigrations = swallow(() async {
        try {
          await McpProvider.applyLegacyFetchMigration();
        } catch (_) {}
        try {
          await McpProvider.migrateBuiltinImageSearchToolName();
        } catch (_) {}
      }());
      // models.dev catalog + OpenCode overlay (plan batch 1 §6.2): cache and
      // bundled snapshots only, never a startup network call. Callers fall
      // back to the regex/1M rules until the catalog lands.
      unawaited(
        swallow(
          ModelCatalogService.instance.ensureLoaded().timeout(
            const Duration(seconds: 3),
            onTimeout: () {},
          ),
        ),
      );
      // Gateway `/models` metadata cache (plan P2-3): local cache only.
      unawaited(
        swallow(
          ModelListMetadataCache.instance.ensureLoaded().timeout(
            const Duration(seconds: 3),
            onTimeout: () {},
          ),
        ),
      );

      await Future.wait<void>([
        windowInit,
        sandboxPaths,
        androidSandbox,
        mcpMigrations,
      ]);
      // Ported provider-OAuth adapters carry AGPL-3.0 obligations. Registering
      // the notice here makes it visible in the About → licenses page without
      // duplicating the repo-level THIRD_PARTY_NOTICES.md text.
      LicenseRegistry.addLicense(() async* {
        yield const LicenseEntryWithLineBreaks(
          <String>['OmniChat provider OAuth adapters'],
          'Ported from Chevey339/kelivo (AGPL-3.0), '
          'commit 05eef503b6e7cda14de897373b79bab7bebe35b9, '
          'modified for OmniChat on 2026-11-01.\n\n'
          'Files: lib/core/models/provider_oauth.dart, '
          'lib/core/services/auth/*.dart, '
          'lib/core/services/api/provider_request_headers.dart, '
          'android/app/src/main/kotlin/com/psyche/omnichat/OAuth*.kt.\n\n'
          'Derivative files are distributed under the GNU Affero General '
          'Public License v3 — see the LICENSE file at the repository root '
          'and THIRD_PARTY_NOTICES.md for the full attribution list.',
        );
        yield const LicenseEntryWithLineBreaks(
          <String>['OmniChat Responses media adapters'],
          'Ported from Chevey339/kelivo (AGPL-3.0), '
          'commit 47e09051c, modified for OmniChat on 2026-12-19.\n\n'
          'Files: lib/core/services/api/responses_media*.dart, '
          'lib/core/services/auth/codex_request.dart, '
          'lib/core/services/auth/oauth_http_client.dart.\n\n'
          'Derivative files are distributed under the GNU Affero General '
          'Public License v3 — see the LICENSE file at the repository root '
          'and THIRD_PARTY_NOTICES.md for the full attribution list.',
        );
      });
      // Enable edge-to-edge to allow content under system bars (Android)
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      // Start app (Flutter log capture is toggleable and off by default)
      runApp(const MyApp());
    },
    (error, stack) {
      try {
        FlutterLogger.log('$error\n$stack', tag: 'ZoneError');
      } catch (_) {}
    },
    zoneSpecification: ZoneSpecification(
      print: (self, parent, zone, line) {
        FlutterLogger.logPrint(line);
        parent.print(zone, line);
      },
    ),
  );
}

Future<void> _initDesktopWindow() async {
  if (kIsWeb) return;
  try {
    // The controller owns `ensureInitialized`, the hidden Windows title bar and
    // the persisted size/position (it used to repeat `ensureInitialized`).
    await DesktopWindowController.instance.initializeAndShow();
  } catch (_) {
    // Ignore on unsupported platforms.
  }
}

/// Wires OAuth account state to settings (persistence) and re-syncs Codex
/// models when the pinned client version moved (plan D4 / M3). Fully
/// non-blocking: launch never waits on the network.
void _bootstrapProviderOAuth(
  SettingsProvider settings, {
  bool refreshCodexVersion = true,
}) {
  final service = ProviderOAuthService.instance;
  service.attachSettings(settings);
  unawaited(() async {
    try {
      await service.loadPreferences();
      // Wait for settings via its ChangeNotifier instead of a polling timer:
      // a pending timer keeps WidgetTester's fake async alive after disposal.
      if (!settings.isLoaded) {
        final completer = Completer<void>();
        void onChanged() {
          if (settings.isLoaded && !completer.isCompleted) {
            completer.complete();
          }
        }

        settings.addListener(onChanged);
        try {
          if (!settings.isLoaded) await completer.future;
        } finally {
          settings.removeListener(onChanged);
        }
      }
      if (!settings.isLoaded) return;
      await service.syncOutdatedModels(settings);
      // Refresh the npm-published Codex client version in the background; the
      // floor/cache keeps launch unblocked while offline.
      // Widget tests and packaging smoke builds disable launch-time network
      // work through `MyApp(enableUpdateCheck: false)`: the npm lookup opens a
      // real socket and would leave a pending timer behind in `testWidgets`.
      if (refreshCodexVersion) {
        unawaited(() async {
          try {
            await CodexClientVersion.instance.refresh();
            await service.syncOutdatedModels(settings);
          } catch (_) {}
        }());
      }
    } catch (_) {}
  }());
}

// Removed eager system font preloading to reduce memory footprint at launch.

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.enableUpdateCheck = true});

  final bool enableUpdateCheck;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ChatProvider()),
        ChangeNotifierProvider(create: (_) => UserProvider()),
        ChangeNotifierProvider(
          create: (_) {
            final settings = SettingsProvider();
            _bootstrapProviderOAuth(
              settings,
              refreshCodexVersion: enableUpdateCheck,
            );
            return settings;
          },
        ),
        ChangeNotifierProvider(create: (_) => ChatService()),
        ChangeNotifierProvider(create: (_) => McpToolService()),
        // Attach the settings-backed search-options resolver used by the
        // built-in academic MCP server (PubMed / arXiv / Semantic Scholar)
        // so it can reuse the user's configured search services.
        ChangeNotifierProvider(
          create: (ctx) {
            final settings = ctx.read<SettingsProvider>();
            AcademicSearchOptionsResolver.attach(settings);
            return McpProvider();
          },
        ),
        ChangeNotifierProvider(create: (_) => AssistantProvider()),
        ChangeNotifierProvider(create: (_) => TagProvider()),
        ChangeNotifierProvider(create: (_) => TtsProvider()),
        ChangeNotifierProvider(create: (_) => UpdateProvider()),
        ChangeNotifierProvider(create: (_) => QuickPhraseProvider()),
        ChangeNotifierProvider(create: (_) => InstructionInjectionProvider()),
        // Agent Skills: resolve the IO roots once (path_provider hook +
        // home dir) and preload the global scan for the settings page and
        // the input-bar skills button.
        ChangeNotifierProvider(
          create: (_) {
            SkillService.appDataDirectoryHook =
                AppDirectories.getAppDataDirectory;
            return SkillsProvider()..initialize();
          },
        ),
        ChangeNotifierProvider(create: (_) => AiTeamProvider()),
        ChangeNotifierProvider(create: (_) => MemoryProvider()),
        // Desktop hotkeys provider
        ChangeNotifierProvider(create: (_) => HotkeyProvider()),
        ChangeNotifierProvider(
          create: (ctx) => BackupProvider(
            chatService: ctx.read<ChatService>(),
            initialConfig: ctx.read<SettingsProvider>().webDavConfig,
            initialDropboxConfig: ctx.read<SettingsProvider>().dropboxConfig,
            // Restored memories must be visible without an app restart.
            onRestored: () => ctx.read<MemoryProvider>().reload(),
          ),
        ),
      ],
      child: Builder(
        builder: (context) {
          final settings = context.watch<SettingsProvider>();
          // Apply global proxy overrides when settings change
          settings.applyGlobalProxyOverridesIfNeeded();
          // Lazily ensure system fonts only if user selected a system family (desktop only)
          // Load ONLY selected families to avoid huge memory from loading all system fonts.
          WidgetsBinding.instance.addPostFrameCallback((_) async {
            try {
              final isDesktop =
                  !kIsWeb &&
                  (defaultTargetPlatform == TargetPlatform.windows ||
                      defaultTargetPlatform == TargetPlatform.macOS ||
                      defaultTargetPlatform == TargetPlatform.linux);
              if (!isDesktop) return;
              // Selected system app/code fonts (not Google, not local alias)
              final wantsAppSystem =
                  (settings.appFontFamily?.isNotEmpty == true) &&
                  !settings.appFontIsGoogle &&
                  (settings.appFontLocalAlias == null ||
                      settings.appFontLocalAlias!.isEmpty);
              final wantsCodeSystem =
                  (settings.codeFontFamily?.isNotEmpty == true) &&
                  !settings.codeFontIsGoogle &&
                  (settings.codeFontLocalAlias == null ||
                      settings.codeFontLocalAlias!.isEmpty);
              if (wantsAppSystem || wantsCodeSystem) {
                final sf = SystemFonts();
                if (wantsAppSystem) {
                  final fam = settings.appFontFamily!;
                  try {
                    await sf.loadFont(fam);
                  } catch (_) {}
                }
                if (wantsCodeSystem) {
                  final fam = settings.codeFontFamily!;
                  try {
                    if (fam != settings.appFontFamily) await sf.loadFont(fam);
                  } catch (_) {}
                }
              }
            } catch (_) {}
          });
          // One-time app update check after first build
          if (enableUpdateCheck &&
              settings.showAppUpdates &&
              !_didCheckUpdates) {
            _didCheckUpdates = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              try {
                context.read<UpdateProvider>().checkForUpdates();
              } catch (_) {}
            });
          }
          return DynamicColorBuilder(
            builder: (lightDynamic, darkDynamic) {
              // if (lightDynamic != null) {
              //   debugPrint('[DynamicColor] Light dynamic detected. primary=${lightDynamic.primary.value.toRadixString(16)} surface=${lightDynamic.surface.value.toRadixString(16)}');
              // } else {
              //   debugPrint('[DynamicColor] Light dynamic not available');
              // }
              // if (darkDynamic != null) {
              //   debugPrint('[DynamicColor] Dark dynamic detected. primary=${darkDynamic.primary.value.toRadixString(16)} surface=${darkDynamic.surface.value.toRadixString(16)}');
              // } else {
              //   debugPrint('[DynamicColor] Dark dynamic not available');
              // }
              final isAndroid =
                  Theme.of(context).platform == TargetPlatform.android;
              // Update dynamic color capability for settings UI (avoid notify during build)
              final dynSupported =
                  isAndroid && (lightDynamic != null || darkDynamic != null);
              WidgetsBinding.instance.addPostFrameCallback((_) {
                try {
                  settings.setDynamicColorSupported(dynSupported);
                } catch (_) {}
              });

              // Initialize desktop hotkeys on supported platforms
              WidgetsBinding.instance.addPostFrameCallback((_) async {
                try {
                  final isDesktop =
                      !kIsWeb &&
                      (defaultTargetPlatform == TargetPlatform.windows ||
                          defaultTargetPlatform == TargetPlatform.macOS ||
                          defaultTargetPlatform == TargetPlatform.linux);
                  if (isDesktop) {
                    await context.read<HotkeyProvider>().initialize();
                  }
                } catch (_) {}
              });

              // Android-only: ensure background execution matches setting and prepare notifications if needed
              WidgetsBinding.instance.addPostFrameCallback((_) async {
                try {
                  if (Platform.isAndroid) {
                    final mode = settings.androidBackgroundChatMode;
                    if (mode != AndroidBackgroundChatMode.off) {
                      // Enable only if currently disabled to avoid duplicate ROM prompts
                      try {
                        final already =
                            await AndroidBackgroundManager.isEnabled();
                        if (!already) {
                          await AndroidBackgroundManager.ensureInitialized(
                            notificationTitle: AppLocalizations.of(context)!
                                .androidBackgroundNotificationTitle,
                            notificationText: AppLocalizations.of(context)!
                                .androidBackgroundNotificationText,
                          );
                          await AndroidBackgroundManager.setEnabled(true);
                        }
                      } catch (_) {}
                      if (mode == AndroidBackgroundChatMode.onNotify) {
                        await NotificationService.ensureInitialized();
                        await NotificationService.ensureAndroidNotificationsPermission();
                      }
                    }
                  }
                } catch (_) {}
              });

              final useDyn = isAndroid && settings.useDynamicColor;
              final palette = ThemePalettes.byId(settings.themePaletteId);

              final light = buildLightThemeForScheme(
                palette.light,
                dynamicScheme: useDyn ? lightDynamic : null,
                pureBackground: settings.usePureBackground,
              );
              final dark = buildDarkThemeForScheme(
                palette.dark,
                dynamicScheme: useDyn ? darkDynamic : null,
                pureBackground: settings.usePureBackground,
              );
              // Resolve effective app font family (system/Google/local alias)
              String? _effectiveAppFontFamily() {
                final fam = settings.appFontFamily;
                if (fam == null || fam.isEmpty) return null;
                if (settings.appFontIsGoogle) {
                  try {
                    final s = GoogleFonts.getFont(fam);
                    return s.fontFamily ?? fam;
                  } catch (_) {
                    return fam;
                  }
                }
                return fam;
              }

              final effectiveAppFont = _effectiveAppFontFamily();

              // Apply user-selected app font to theme text styles and app bar
              ThemeData _applyAppFont(ThemeData base) {
                if (effectiveAppFont == null || effectiveAppFont.isEmpty) {
                  return base;
                }
                TextStyle? _f(TextStyle? s) =>
                    s?.copyWith(fontFamily: effectiveAppFont);
                TextTheme _apply(TextTheme t) => t.copyWith(
                  displayLarge: _f(t.displayLarge),
                  displayMedium: _f(t.displayMedium),
                  displaySmall: _f(t.displaySmall),
                  headlineLarge: _f(t.headlineLarge),
                  headlineMedium: _f(t.headlineMedium),
                  headlineSmall: _f(t.headlineSmall),
                  titleLarge: _f(t.titleLarge),
                  titleMedium: _f(t.titleMedium),
                  titleSmall: _f(t.titleSmall),
                  bodyLarge: _f(t.bodyLarge),
                  bodyMedium: _f(t.bodyMedium),
                  bodySmall: _f(t.bodySmall),
                  labelLarge: _f(t.labelLarge),
                  labelMedium: _f(t.labelMedium),
                  labelSmall: _f(t.labelSmall),
                );
                final bar = base.appBarTheme;
                final appBar = bar.copyWith(
                  titleTextStyle: (bar.titleTextStyle ?? const TextStyle())
                      .copyWith(fontFamily: effectiveAppFont),
                  toolbarTextStyle: (bar.toolbarTextStyle ?? const TextStyle())
                      .copyWith(fontFamily: effectiveAppFont),
                );
                // Apply as default family to all text in ThemeData
                return base.copyWith(
                  textTheme: _apply(base.textTheme),
                  primaryTextTheme: _apply(base.primaryTextTheme),
                  appBarTheme: appBar,
                );
              }

              final themedLight = _applyAppFont(light);
              final themedDark = _applyAppFont(dark);
              // Log top-level colors likely used by widgets (card/bg/shadow approximations)
              // debugPrint('[Theme/App] Light scaffoldBg=${light.colorScheme.surface.value.toRadixString(16)} card≈${light.colorScheme.surface.value.toRadixString(16)} shadow=${light.colorScheme.shadow.value.toRadixString(16)}');
              // debugPrint('[Theme/App] Dark scaffoldBg=${dark.colorScheme.surface.value.toRadixString(16)} card≈${dark.colorScheme.surface.value.toRadixString(16)} shadow=${dark.colorScheme.shadow.value.toRadixString(16)}');
              return MaterialApp(
                debugShowCheckedModeBanner: false,
                title: 'OmniChat',
                // App UI language; null = follow system (respects iOS per-app language)
                locale: settings.appLocaleForMaterialApp,
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                theme: themedLight,
                darkTheme: themedDark,
                themeMode: settings.themeMode,
                navigatorObservers: <NavigatorObserver>[routeObserver],
                home: _selectHome(),
                builder: (ctx, child) {
                  final bright = Theme.of(ctx).brightness;
                  final overlay = bright == Brightness.dark
                      ? const SystemUiOverlayStyle(
                          statusBarColor: Colors.transparent,
                          statusBarIconBrightness: Brightness.light,
                          statusBarBrightness: Brightness.dark,
                          systemNavigationBarColor: Colors.transparent,
                          systemNavigationBarIconBrightness: Brightness.light,
                          systemNavigationBarDividerColor: Colors.transparent,
                          systemNavigationBarContrastEnforced: false,
                        )
                      : const SystemUiOverlayStyle(
                          statusBarColor: Colors.transparent,
                          statusBarIconBrightness: Brightness.dark,
                          statusBarBrightness: Brightness.light,
                          systemNavigationBarColor: Colors.transparent,
                          systemNavigationBarIconBrightness: Brightness.dark,
                          systemNavigationBarDividerColor: Colors.transparent,
                          systemNavigationBarContrastEnforced: false,
                        );
                  // Ensure localized defaults (assistants and chat default title) after first frame
                  if (!_didEnsureAssistants) {
                    _didEnsureAssistants = true;
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      try {
                        ctx.read<AssistantProvider>().ensureDefaults(ctx);
                      } catch (_) {}
                      try {
                        ctx.read<ChatService>().setDefaultConversationTitle(
                          AppLocalizations.of(ctx)!
                              .chatServiceDefaultConversationTitle,
                        );
                      } catch (_) {}
                      try {
                        ctx.read<UserProvider>().setDefaultNameIfUnset(
                          AppLocalizations.of(ctx)!.userProviderDefaultUserName,
                        );
                      } catch (_) {}
                    });
                  }

                  // Desktop tray + close behaviour (minimize to tray) sync,
                  // and the P2-2 background-run presentation (tray status on
                  // desktop, completion notification on Android). The
                  // presentation must attach on every platform, so it sits
                  // before the desktop-only guard.
                  final l10n = AppLocalizations.of(ctx);
                  WidgetsBinding.instance.addPostFrameCallback((_) async {
                    try {
                      final sp = ctx.read<SettingsProvider>();
                      BackgroundRunPresentation.instance
                        ..updateLocalizations(l10n)
                        ..attach(settings: sp);
                      final isDesktop =
                          !kIsWeb &&
                          (defaultTargetPlatform == TargetPlatform.windows ||
                              defaultTargetPlatform == TargetPlatform.macOS ||
                              defaultTargetPlatform == TargetPlatform.linux);
                      if (!isDesktop) return;
                      if (l10n == null) return;
                      await DesktopTrayController.instance.syncFromSettings(
                        l10n,
                        showTray: sp.desktopShowTray,
                        minimizeToTrayOnClose: sp.desktopMinimizeToTrayOnClose,
                      );
                    } catch (_) {}
                  });

                  // Enforce app font as a default across the tree for Texts without explicit family
                  final appWithOverlays = AppOverlays(
                    child: child ?? const SizedBox.shrink(),
                  );
                  return AnnotatedRegion<SystemUiOverlayStyle>(
                    value: overlay,
                    child: effectiveAppFont == null
                        ? appWithOverlays
                        : DefaultTextStyle.merge(
                            style: TextStyle(fontFamily: effectiveAppFont),
                            child: appWithOverlays,
                          ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

Widget _selectHome() {
  // Mobile remains the default platform. Desktop is an added platform.
  if (kIsWeb) return const HomePage();
  final isDesktop =
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux;
  return isDesktop ? const DesktopHomePage() : const HomePage();
}

// Overrides logic is implemented within SettingsProvider now.
