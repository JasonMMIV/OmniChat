import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

import 'package:OmniChat/core/services/tools/image_tool_source_policy.dart';

Uint8List _png() {
  final image = img.Image(width: 3, height: 3);
  img.fill(image, color: img.ColorRgb8(220, 60, 60));
  return Uint8List.fromList(img.encodePng(image));
}

Future<File> _writeImage(Directory dir, String name) async {
  final file = File(p.join(dir.path, name));
  await file.writeAsBytes(_png(), flush: true);
  return file;
}

void main() {
  late Directory root;
  late Directory workspace;
  late Directory outside;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('omnichat-src-policy-');
    workspace = Directory(p.join(root.path, 'workspace'))..createSync();
    outside = Directory(p.join(root.path, 'outside'))..createSync();
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  test('allows a workspace image', () async {
    final file = await _writeImage(workspace, 'in.png');
    final policy = ImageToolSourcePolicy(workspaceRoot: workspace.path);
    final source = await policy.resolve(file.path);
    expect(source.mime, 'image/png');
    expect(source.width, 3);
  });

  test('allows an exact path recorded in the ledger', () async {
    final file = await _writeImage(outside, 'trusted.png');
    final policy = ImageToolSourcePolicy(
      workspaceRoot: workspace.path,
      trustedPaths: <String>{file.path},
    );
    final source = await policy.resolve(file.path);
    expect(source.canonicalPath, isNotEmpty);
  });

  test('allows a path attached to the current user message', () async {
    final file = await _writeImage(outside, 'attached.png');
    final policy = ImageToolSourcePolicy(
      workspaceRoot: workspace.path,
      currentUserImagePaths: <String>[file.path],
    );
    expect((await policy.resolve(file.path)).mime, 'image/png');
  });

  test('refuses an unlisted path outside the workspace', () async {
    final file = await _writeImage(outside, 'other.png');
    final policy = ImageToolSourcePolicy(workspaceRoot: workspace.path);
    expect(
      () => policy.resolve(file.path),
      throwsA(
        isA<ImageToolSourceException>().having(
          (e) => e.code,
          'code',
          'image_source_not_allowed',
        ),
      ),
    );
  });

  test('refuses network and data URLs', () async {
    final policy = ImageToolSourcePolicy(workspaceRoot: workspace.path);
    for (final raw in <String>[
      'https://example.com/a.png',
      'data:image/png;base64,AAAA',
      r'\\server\share\a.png',
    ]) {
      expect(
        () => policy.resolve(raw),
        throwsA(
          isA<ImageToolSourceException>().having(
            (e) => e.code,
            'code',
            'image_source_not_allowed',
          ),
        ),
        reason: raw,
      );
    }
  });

  test('refuses a missing path', () async {
    final policy = ImageToolSourcePolicy(workspaceRoot: workspace.path);
    expect(
      () => policy.resolve(p.join(workspace.path, 'nope.png')),
      throwsA(
        isA<ImageToolSourceException>().having(
          (e) => e.code,
          'code',
          'image_source_not_found',
        ),
      ),
    );
  });

  test('refuses a non-image file inside the workspace', () async {
    final file = File(p.join(workspace.path, 'notes.txt'));
    await file.writeAsString('hello');
    final policy = ImageToolSourcePolicy(workspaceRoot: workspace.path);
    expect(
      () => policy.resolve(file.path),
      throwsA(
        isA<ImageToolSourceException>().having(
          (e) => e.code,
          'code',
          'image_source_unsupported',
        ),
      ),
    );
  });
}
