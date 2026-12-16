// Plan §D: same-batch duplicate detection uses the canonical SOURCE PATH, not
// `name|length`. Two different files that happen to share a name and size must
// both survive; the same source dragged twice is kept once; the Android share
// import (`names != null`) is unaffected.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:OmniChat/features/home/services/file_upload_service.dart';
import 'package:OmniChat/features/home/widgets/chat_input_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _FakePathProviderPlatform extends PathProviderPlatform {
  _FakePathProviderPlatform(this.path);

  final String path;

  @override
  Future<String?> getApplicationDocumentsPath() async => path;

  @override
  Future<String?> getApplicationSupportPath() async => path;

  @override
  Future<String?> getApplicationCachePath() async => '$path/cache';

  @override
  Future<String?> getTemporaryPath() async => '$path/tmp';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late PathProviderPlatform previous;
  late FileUploadService service;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('omnichat_upload_dedupe_');
    previous = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _FakePathProviderPlatform(root.path);
    service = FileUploadService(
      mediaController: ChatInputBarController(),
      onScrollToBottom: () {},
    );
  });

  tearDown(() async {
    PathProviderPlatform.instance = previous;
    if (await root.exists()) await root.delete(recursive: true);
  });

  Future<File> writeFile(String dirName, String name, List<int> bytes) async {
    final dir = Directory('${root.path}/$dirName');
    await dir.create(recursive: true);
    final file = File('${dir.path}/$name');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  test('same name + same size but different content: both are kept', () async {
    final a = await writeFile('a', 'photo.png', utf8.encode('AAAA'));
    final b = await writeFile('b', 'photo.png', utf8.encode('BBBB'));

    final saved = await service.copyPickedFiles([XFile(a.path), XFile(b.path)]);

    expect(saved, hasLength(2));
    expect(await File(saved[0]).readAsBytes(), utf8.encode('AAAA'));
    expect(await File(saved[1]).readAsBytes(), utf8.encode('BBBB'));
    expect(saved[1], endsWith('photo (1).png'));
  });

  test('the same source path twice in one batch is kept once', () async {
    final a = await writeFile('a', 'photo.png', utf8.encode('AAAA'));

    final saved = await service.copyPickedFiles([XFile(a.path), XFile(a.path)]);

    expect(saved, hasLength(1));
    expect(await File(saved.single).readAsBytes(), utf8.encode('AAAA'));
  });

  test('override names (Android share import) keep both files', () async {
    final a = await writeFile('a', 'a.png', utf8.encode('AAAA'));
    final b = await writeFile('b', 'b.png', utf8.encode('BBBB'));

    final saved = await service.copyPickedFiles(
      [XFile(a.path), XFile(b.path)],
      names: const ['shared.png', 'shared.png'],
    );

    expect(saved, hasLength(2));
    expect(saved[0], endsWith('shared.png'));
    expect(saved[1], endsWith('shared (1).png'));
    expect(await File(saved[0]).readAsBytes(), utf8.encode('AAAA'));
    expect(await File(saved[1]).readAsBytes(), utf8.encode('BBBB'));
  });

  test('large files are copied intact (streamed copy path)', () async {
    final big = await writeFile(
      'a',
      'big.bin',
      Uint8List.fromList(List<int>.filled(2 * 1024 * 1024, 7)),
    );

    final saved = await service.copyPickedFiles([XFile(big.path)]);

    expect(saved, hasLength(1));
    expect(await File(saved.single).length(), 2 * 1024 * 1024);
  });
}
