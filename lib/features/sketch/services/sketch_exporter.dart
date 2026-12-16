import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as img;

import '../../../core/services/sketch/sketch_document.dart';
import '../../../core/services/sketch/sketch_export_policy.dart';
import '../painters/sketch_scene_renderer.dart';

class SketchExportException implements Exception {
  const SketchExportException(this.code);

  /// sketchExportFailed / sketchExportTooLarge
  final String code;

  @override
  String toString() => 'SketchExportException($code)';
}

class SketchBackgroundException implements Exception {
  const SketchBackgroundException(this.code);

  /// sketchBackgroundDecodeFailed / sketchBackgroundTooLarge
  final String code;

  @override
  String toString() => 'SketchBackgroundException($code)';
}

class SketchExportResult {
  const SketchExportResult({
    required this.bytes,
    required this.ext,
    required this.mime,
  });

  final Uint8List bytes;
  final String ext;
  final String mime;
}

/// Top-level JPEG encoder (called inside an isolate; captures only values).
Uint8List encodeJpeg(Uint8List rgba, int width, int height, int quality) {
  // The caller copied the bytes into an offset-0 buffer because
  // img.Image.fromBytes only reads the ByteBuffer and ignores view offsets.
  final image = img.Image.fromBytes(
    width: width,
    height: height,
    bytes: rgba.buffer,
    numChannels: 4,
    order: img.ChannelOrder.rgba,
  );
  return Uint8List.fromList(img.encodeJpg(image, quality: quality));
}

class SketchBackgroundLoader {
  SketchBackgroundLoader._();

  static const int maxSourceBytes = 20 * 1024 * 1024;
  static const int maxDecodeLongSide = 2048;

  /// Loads a local background image. Only local file paths are accepted.
  static Future<ui.Image> loadFile(String path) async {
    if (path.startsWith('data:') ||
        path.startsWith('http://') ||
        path.startsWith('https://')) {
      throw const SketchBackgroundException('sketchBackgroundDecodeFailed');
    }
    int length;
    Uint8List bytes;
    try {
      final file = File(path);
      length = await file.length();
      if (length > maxSourceBytes) {
        throw const SketchBackgroundException('sketchBackgroundTooLarge');
      }
      bytes = await file.readAsBytes();
    } on SketchBackgroundException {
      rethrow;
    } catch (_) {
      throw const SketchBackgroundException('sketchBackgroundDecodeFailed');
    }
    return decodeBytes(bytes);
  }

  /// Decodes [bytes], downscaling to a 2048 long side only when larger.
  static Future<ui.Image> decodeBytes(Uint8List bytes) async {
    if (bytes.length > maxSourceBytes) {
      throw const SketchBackgroundException('sketchBackgroundTooLarge');
    }
    ui.ImmutableBuffer? buffer;
    ui.ImageDescriptor? descriptor;
    ui.Codec? codec;
    try {
      buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      final w = descriptor.width;
      final h = descriptor.height;
      if (w <= 0 || h <= 0) {
        throw const SketchBackgroundException('sketchBackgroundDecodeFailed');
      }
      int? targetW;
      int? targetH;
      final longSide = math.max(w, h);
      if (longSide > maxDecodeLongSide) {
        if (w >= h) {
          targetW = maxDecodeLongSide;
          targetH = math.max(1, (h * maxDecodeLongSide / w).round());
        } else {
          targetH = maxDecodeLongSide;
          targetW = math.max(1, (w * maxDecodeLongSide / h).round());
        }
      }
      codec = await descriptor.instantiateCodec(
        targetWidth: targetW,
        targetHeight: targetH,
      );
      final frame = await codec.getNextFrame();
      return frame.image;
    } on SketchBackgroundException {
      rethrow;
    } catch (_) {
      throw const SketchBackgroundException('sketchBackgroundDecodeFailed');
    } finally {
      codec?.dispose();
      descriptor?.dispose();
      buffer?.dispose();
    }
  }
}

class SketchExporter {
  SketchExporter._();

  static Future<SketchExportResult> export(
    SketchDocument doc,
    ui.Image? backgroundImage,
  ) async {
    final first = SketchExportPolicy.forDocument(doc);
    final firstBytes = await _render(doc, backgroundImage, first);
    if (firstBytes.length <= SketchExportPolicy.maxOutputBytes) {
      return _result(firstBytes, first);
    }
    final fallback = SketchExportPolicy.fallbackFor(doc, first);
    if (fallback == null) {
      throw const SketchExportException('sketchExportTooLarge');
    }
    final fallbackBytes = await _render(doc, backgroundImage, fallback);
    if (fallbackBytes.length > SketchExportPolicy.maxOutputBytes) {
      throw const SketchExportException('sketchExportTooLarge');
    }
    return _result(fallbackBytes, fallback);
  }

  static SketchExportResult _result(Uint8List bytes, SketchExportSpec spec) {
    if (spec.format == SketchExportFormat.png) {
      return SketchExportResult(bytes: bytes, ext: 'png', mime: 'image/png');
    }
    return SketchExportResult(bytes: bytes, ext: 'jpg', mime: 'image/jpeg');
  }

  static Future<Uint8List> _render(
    SketchDocument doc,
    ui.Image? backgroundImage,
    SketchExportSpec spec,
  ) async {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(
      recorder,
      ui.Rect.fromLTWH(0, 0, spec.width.toDouble(), spec.height.toDouble()),
    );
    canvas.scale(spec.width / doc.paper.width, spec.height / doc.paper.height);
    final ui.Picture picture;
    try {
      paintSketchScene(canvas, doc, backgroundImage, showSelection: false);
      picture = recorder.endRecording();
    } catch (_) {
      throw const SketchExportException('sketchExportFailed');
    }
    try {
      ui.Image image;
      try {
        image = await picture.toImage(spec.width, spec.height);
      } catch (_) {
        throw const SketchExportException('sketchExportFailed');
      }
      try {
        if (spec.format == SketchExportFormat.png) {
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          if (data == null) {
            throw const SketchExportException('sketchExportFailed');
          }
          return Uint8List.fromList(
            data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          );
        }
        final raw = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        if (raw == null) {
          throw const SketchExportException('sketchExportFailed');
        }
        final rawBytes = Uint8List.fromList(
          raw.buffer.asUint8List(raw.offsetInBytes, raw.lengthInBytes),
        );
        final width = spec.width;
        final height = spec.height;
        final quality = spec.quality;
        return await Isolate.run(
          () => encodeJpeg(rawBytes, width, height, quality),
        );
      } on SketchExportException {
        rethrow;
      } catch (_) {
        throw const SketchExportException('sketchExportFailed');
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  }
}
