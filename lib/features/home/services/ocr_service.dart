import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/settings_provider.dart';
import '../../../core/services/api/chat_api_service.dart';
import '../../../core/services/api/vision_image_codec.dart';

/// OCR 缓存条目
class OcrCacheEntry {
  OcrCacheEntry({required this.text});
  final String text;
}

/// OCR 图片处理服务
///
/// 功能：
/// - 运行 OCR 识别图片内容
/// - 管理 OCR 缓存 (LRU)
/// - 包装 OCR 结果为 XML 格式
///
/// 缓存 key 以**文件内容**（sha256，串流计算）、OCR provider、model、
/// prompt digest 与流程版本组成（plan: OmniChat 圖片正規化管線優化計畫.md §C）。
/// 旧行为只看路径，换模型／改 prompt／覆盖同路径文件都会命中旧文字，
/// 而同一图片换成不同档名又会重复 OCR。路径不再参与 key：内容相同即命中。
///
/// 只缓存成功且 `trim()` 非空的结果；失败、例外、空结果与早退（例如生图
/// 模型直接回 `''`）一律不写缓存。读档／hash 失败（远程 URL、不存在路径）
/// 不查缓存也不写缓存，直接走既有 OCR 流程。
class OcrService {
  OcrService({this.maxCacheEntries = 48, this.debugOcrRunner});

  /// OCR cache key/flow version. Bump only when the *meaning* of a cached
  /// result changes (prompt template handling, preprocessing, routing...).
  /// Content/provider/model/prompt are already part of the key, so ordinary
  /// setting changes miss automatically.
  static const int ocrCacheVersion = 1;

  /// LRU 缓存最大条目数
  final int maxCacheEntries;

  /// Test seam: replaces the network OCR call used by
  /// [getOcrTextForImages]. Unit tests normally inject `run` through
  /// [resolveOcrText] instead.
  @visibleForTesting
  final Future<String?> Function(List<String> imagePaths)? debugOcrRunner;

  /// OCR 缓存 (composite key -> cached OCR text)
  final Map<String, OcrCacheEntry> _cache = <String, OcrCacheEntry>{};

  /// LRU 顺序列表 (最旧的在前)
  final List<String> _cacheOrder = <String>[];

  /// Same-key concurrent callers share one OCR run. Entries are always
  /// removed in `whenComplete` (success, failure, exception, early return).
  final Map<String, Future<String?>> _inFlight = <String, Future<String?>>{};

  /// 获取缓存条目数量（用于测试/调试）
  int get cacheSize => _cache.length;

  /// 清除缓存（含 in-flight 去重表）
  void clearCache() {
    _cache.clear();
    _cacheOrder.clear();
    _inFlight.clear();
  }

  /// Composite cache key. `|` separates fields so no two different inputs can
  /// concatenate into the same key.
  @visibleForTesting
  static String cacheKey({
    required String contentDigest,
    required String providerId,
    required String modelId,
    required String prompt,
    int version = ocrCacheVersion,
  }) {
    final promptDigest = sha256.convert(utf8.encode(prompt));
    return '$contentDigest|$providerId|$modelId|$promptDigest|$version';
  }

  Future<String?> _contentKeyFor(
    String path, {
    required String providerId,
    required String modelId,
    required String prompt,
    int version = ocrCacheVersion,
  }) async {
    try {
      final file = File(path);
      final stat = await file.stat();
      if (stat.type != FileSystemEntityType.file || stat.size <= 0) {
        return null;
      }
      // Streamed digest: never load the whole image into memory just to key
      // the cache.
      final digest = await sha256.bind(file.openRead()).first;
      return cacheKey(
        contentDigest: digest.toString(),
        providerId: providerId,
        modelId: modelId,
        prompt: prompt,
        version: version,
      );
    } catch (_) {
      // Remote URL / missing file / unreadable file: skip caching entirely.
      return null;
    }
  }

  /// 运行 OCR 识别图片内容
  ///
  /// [imagePaths] 图片路径列表
  /// [context] BuildContext 用于获取 SettingsProvider
  ///
  /// 返回识别的文本内容，失败时返回 null
  Future<String?> runOcrForImages(
    List<String> imagePaths,
    BuildContext context,
  ) async {
    if (imagePaths.isEmpty) return null;

    final settings = context.read<SettingsProvider>();
    final prov = settings.ocrModelProvider;
    final model = settings.ocrModelId;
    if (prov == null || model == null) return null;

    final cfg = settings.getProviderConfig(prov);

    // 图片模型无法做 OCR（输出的是图片，无论走 Images API 还是聊天补全），直接返回空文本（F11）
    if (ChatApiService.isOpenAIImageOutputModel(cfg, model)) return '';

    final messages = <Map<String, dynamic>>[
      {'role': 'system', 'content': settings.ocrPrompt},
      {
        'role': 'user',
        'content': 'Please perform OCR on the attached image(s) and return only the extracted text and visual descriptions.',
      },
    ];

    final stream = ChatApiService.sendMessageStream(
      config: cfg,
      modelId: model,
      messages: messages,
      userImagePaths: imagePaths,
      thinkingBudget: null,
      temperature: 0.0,
      topP: null,
      maxTokens: null,
      tools: null,
      extraHeaders: null,
      extraBody: null,
      stream: false,
      imageAspectRatio: null,
      // OCR gets the high-fidelity spec (PNG 2.5 MB / JPEG 3 MB pass-through,
      // long edge >= 2576 px where supported) so small text stays readable.
      visionImageProfile: VisionImageProfile.ocr,
    );

    String out = '';
    try {
      await for (final chunk in stream) {
        if (chunk.content.isNotEmpty) {
          out += chunk.content;
        }
      }
    } catch (_) {
      return null;
    }
    out = out.trim();
    return out.isEmpty ? null : out;
  }

  /// Resolve OCR text for [imagePaths] with content-based caching.
  ///
  /// Kept public (and independent of BuildContext) so the cache contract can
  /// be exercised without a widget/settings setup; [getOcrTextForImages] is the
  /// production entry point. Input order is preserved and each input position
  /// contributes its own copy of the text; duplicate content in the same call
  /// runs OCR once (cache or in-flight hit).
  Future<String?> resolveOcrText(
    List<String> imagePaths, {
    required String providerId,
    required String modelId,
    required String prompt,
    required Future<String?> Function(List<String> imagePaths) run,
    int version = ocrCacheVersion,
  }) async {
    if (imagePaths.isEmpty) return null;

    final combined = StringBuffer();
    for (final raw in imagePaths) {
      final path = raw.trim();
      if (path.isEmpty) continue;
      final key = await _contentKeyFor(
        path,
        providerId: providerId,
        modelId: modelId,
        prompt: prompt,
        version: version,
      );
      final text = key == null
          ? await _runOcr(<String>[path], run)
          : await _getOrRunCached(key, path, run);
      if (text != null && text.trim().isNotEmpty) {
        combined.writeln(text.trim());
      }
    }

    final out = combined.toString().trim();
    return out.isEmpty ? null : out;
  }

  Future<String?> _runOcr(
    List<String> paths,
    Future<String?> Function(List<String> imagePaths) run,
  ) async {
    try {
      return await run(paths);
    } catch (_) {
      return null;
    }
  }

  Future<String?> _getOrRunCached(
    String key,
    String path,
    Future<String?> Function(List<String> imagePaths) run,
  ) {
    final cached = _getCachedByKey(key);
    if (cached != null) return Future<String?>.value(cached);
    final existing = _inFlight[key];
    if (existing != null) return existing;

    late final Future<String?> future;
    future = _runAndStore(key, path, run).whenComplete(() {
      if (identical(_inFlight[key], future)) _inFlight.remove(key);
    });
    _inFlight[key] = future;
    return future;
  }

  Future<String?> _runAndStore(
    String key,
    String path,
    Future<String?> Function(List<String> imagePaths) run,
  ) async {
    final text = await _runOcr(<String>[path], run);
    final trimmed = text?.trim();
    // Empty / failed / early-return results are never cached.
    if (trimmed == null || trimmed.isEmpty) return null;
    _putCached(key, trimmed);
    return trimmed;
  }

  String? _getCachedByKey(String key) {
    final entry = _cache[key];
    if (entry == null) return null;
    // bump to most-recent
    _cacheOrder.remove(key);
    _cacheOrder.add(key);
    return entry.text;
  }

  void _putCached(String key, String text) {
    _cache[key] = OcrCacheEntry(text: text);
    _cacheOrder.remove(key);
    _cacheOrder.add(key);
    while (_cacheOrder.length > maxCacheEntries) {
      final oldest = _cacheOrder.removeAt(0);
      _cache.remove(oldest);
    }
  }

  /// 获取图片的 OCR 文本（优先使用缓存）
  ///
  /// [imagePaths] 图片路径列表
  /// [context] BuildContext 用于获取 SettingsProvider
  ///
  /// 返回合并后的 OCR 文本，失败时返回 null
  Future<String?> getOcrTextForImages(
    List<String> imagePaths,
    BuildContext context,
  ) async {
    if (imagePaths.isEmpty) return null;

    final settings = context.read<SettingsProvider>();
    final prov = settings.ocrModelProvider;
    final model = settings.ocrModelId;
    if (!(settings.ocrEnabled && prov != null && model != null)) {
      return null;
    }

    return resolveOcrText(
      imagePaths,
      providerId: prov,
      modelId: model,
      prompt: settings.ocrPrompt,
      run: (paths) {
        final runner = debugOcrRunner;
        return runner != null ? runner(paths) : runOcrForImages(paths, context);
      },
    );
  }

  /// 包装 OCR 文本为 XML 格式
  ///
  /// [ocrText] OCR 识别的原始文本
  ///
  /// 返回包装后的 XML 格式文本
  String wrapOcrBlock(String ocrText) {
    final buf = StringBuffer();
    buf.writeln(
      "The image_file_ocr tag contains a description of an image that the user uploaded to you, not the user's prompt.",
    );
    buf.writeln('<image_file_ocr>');
    buf.writeln(ocrText.trim());
    buf.writeln('</image_file_ocr>');
    buf.writeln();
    return buf.toString();
  }
}
