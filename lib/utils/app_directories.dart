import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Platform-specific application data directory utilities.
///
/// - Windows/macOS/Linux: use the Application Support (app data) directory
///   provided by `path_provider`.
/// - Android/iOS: keep using the Application Documents directory.
class AppDirectories {
  AppDirectories._();

  /// Gets the root directory for application data storage.
  ///
  /// - Windows/macOS/Linux: Application Support directory
  /// - Android/iOS: Application Documents directory
  static Future<Directory> getAppDataDirectory() async {
    switch (defaultTargetPlatform) {
      case TargetPlatform.windows:
      case TargetPlatform.macOS:
      case TargetPlatform.linux:
        return await getApplicationSupportDirectory();
      case TargetPlatform.android:
      case TargetPlatform.iOS:
      case TargetPlatform.fuchsia:
        return await getApplicationDocumentsDirectory();
    }
  }

  /// Gets the user home directory (desktop: `%USERPROFILE%` / `$HOME`).
  /// Mobile platforms have no user-home concept — falls back to the app data
  /// directory (never returns a null/empty path). Used by the Agent Skills
  /// global root (`~/.agents/skills/`, PLAN_AGENT_SKILLS.md D5).
  static Future<Directory> getUserHomeDirectory() async {
    // Mobile has no user-home concept (D5): skills live in app data.
    if (Platform.isAndroid || Platform.isIOS) {
      return await getAppDataDirectory();
    }
    final home = Platform.isWindows
        ? Platform.environment['USERPROFILE']
        : Platform.environment['HOME'];
    if (home != null && home.trim().isNotEmpty) {
      return Directory(home);
    }
    return await getAppDataDirectory();
  }

  /// Gets the directory for uploaded files.
  static Future<Directory> getUploadDirectory() async {
    final root = await getAppDataDirectory();
    return Directory('${root.path}/upload');
  }

  /// Private fallback workspace for file tools when a conversation has no
  /// user-selected directory.
  static Future<Directory> getFileSandboxDirectory() async {
    final root = await getAppDataDirectory();
    final directory = Directory('${root.path}/files');
    if (!directory.existsSync()) {
      directory.createSync(recursive: true);
    }
    return directory;
  }

  /// Gets the directory for image files.
  static Future<Directory> getImagesDirectory() async {
    final root = await getAppDataDirectory();
    return Directory('${root.path}/images');
  }

  /// Gets the directory for generated video files and poster sidecars.
  static Future<Directory> getVideosDirectory() async {
    final root = await getAppDataDirectory();
    return Directory('${root.path}/videos');
  }

  /// Gets the directory for avatar files.
  static Future<Directory> getAvatarsDirectory() async {
    final root = await getAppDataDirectory();
    return Directory('${root.path}/avatars');
  }

  /// Gets the directory for cache files.
  static Future<Directory> getCacheDirectory() async {
    final root = await getAppDataDirectory();
    return Directory('${root.path}/cache');
  }

  /// Gets the platform-provided application cache directory.
  ///
  /// - Android: /data/user/0/<package>/cache
  /// - iOS/macOS: Caches directory
  /// - Windows/Linux: platform cache directory (app-specific on Linux via XDG)
  static Future<Directory> getSystemCacheDirectory() async {
    return await getApplicationCacheDirectory();
  }

  /// Gets the directory for avatar cache files.
  static Future<Directory> getAvatarCacheDirectory() async {
    final root = await getAppDataDirectory();
    return Directory('${root.path}/cache/avatars');
  }
}
