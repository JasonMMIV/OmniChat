import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:OmniChat/core/services/api/inline_media_budget.dart';
import 'package:OmniChat/core/services/api/native_input_parts.dart';
import 'package:OmniChat/core/services/api/tool_result_images.dart';
import 'package:OmniChat/core/services/api/vision_image_codec.dart';
import 'package:OmniChat/core/services/api/vision_request_image_planner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

/// Returns a deterministic oversized payload so budget math can be tested
/// without building multi-megabyte real images.
class _FixedSizeCodec extends VisionImageCodec {
  _FixedSizeCodec(this.rawBytes) : _bytes = Uint8List(rawBytes);
  final int rawBytes;
  final Uint8List _bytes;

  VisionImageEncoded _encoded() => VisionImageEncoded(
    bytes: _bytes,
    mime: 'image/jpeg',
    width: 100,
    height: 100,
    wasPassThrough: true,
  );

  @override
  Future<VisionImageEncoded> normalizeFile({
    required String path,
    required VisionImageTarget target,
    VisionImageProfile profile = VisionImageProfile.tool,
    String? modelId,
    int? maxRawBytesOverride,
  }) async => _encoded();

  @override
  Future<VisionImageEncoded> normalizeBytes({
    required Uint8List bytes,
    required VisionImageTarget target,
    VisionImageProfile profile = VisionImageProfile.tool,
    String? modelId,
    int? maxRawBytesOverride,
  }) async => _encoded();
}

class _CountingCodec extends VisionImageCodec {
  int fileCalls = 0;

  @override
  Future<VisionImageEncoded> normalizeFile({
    required String path,
    required VisionImageTarget target,
    VisionImageProfile profile = VisionImageProfile.tool,
    String? modelId,
    int? maxRawBytesOverride,
  }) {
    fileCalls++;
    return super.normalizeFile(
      path: path,
      target: target,
      profile: profile,
      modelId: modelId,
      maxRawBytesOverride: maxRawBytesOverride,
    );
  }
}

class _FailingCodec extends VisionImageCodec {
  @override
  Future<VisionImageEncoded> normalizeFile({
    required String path,
    required VisionImageTarget target,
    VisionImageProfile profile = VisionImageProfile.tool,
    String? modelId,
    int? maxRawBytesOverride,
  }) {
    throw const VisionImageCodecException(
      'image_encode_failed',
      'worker isolate failed',
    );
  }
}

void main() {
  setUp(VisionImageCache.clear);
  tearDown(VisionImageCache.clear);

  late Directory workspace;

  setUp(() async {
    workspace = await Directory.systemTemp.createTemp('omnichat_vision_plan');
  });

  tearDown(() async {
    if (await workspace.exists()) {
      await workspace.delete(recursive: true);
    }
  });

  Future<String> writePng(
    String name, {
    int width = 24,
    int height = 16,
  }) async {
    final path = p.join(workspace.path, name);
    final image = img.Image(width: width, height: height, numChannels: 3);
    img.fill(image, color: img.ColorRgb8(200, 30, 40));
    await File(path).writeAsBytes(img.encodePng(image));
    return path;
  }

  /// Creates a sparse file of [size] bytes without allocating/writing them.
  Future<String> writeSparse(String name, int size) async {
    final path = p.join(workspace.path, name);
    final raf = await File(path).open(mode: FileMode.write);
    await raf.truncate(size);
    await raf.close();
    return path;
  }

  String dataUri(String b64, {String mime = 'image/png'}) =>
      'data:$mime;base64,$b64';

  test('shares the 18 MB budget with _native_input attachments', () async {
    final nativeBytes = 12 * 1000 * 1000;
    final native = <String, dynamic>{
      'protocol': NativeInputProtocol.responses.name,
      'parts': <Map<String, dynamic>>[
        <String, dynamic>{
          'type': 'input_file',
          'filename': 'big.pdf',
          'file_data': 'data:application/pdf;base64,${'A' * nativeBytes}',
        },
      ],
    };
    final messages = <Map<String, dynamic>>[
      <String, dynamic>{
        'role': 'user',
        'content': 'first [image:${dataUri('AAAA')}]',
      },
      <String, dynamic>{'role': 'assistant', 'content': 'ok'},
      <String, dynamic>{
        'role': 'user',
        'content': 'second [image:${dataUri('BBBB')}]',
        '_native_input': native,
      },
    ];

    // 3_750_000 raw bytes -> exactly 5_000_000 base64 chars per image.
    final plan = await VisionRequestImagePlanner.build(
      messages: messages,
      target: VisionImageTarget.responses,
      profile: VisionImageProfile.user,
      canImageInput: true,
      nativeProtocol: NativeInputProtocol.responses,
      codec: _FixedSizeCodec(3750000),
    );

    expect(plan.nativeUsedBase64Bytes, nativeBytes);
    // 18_874_368 - 12_000_000 = 6_874_368 -> one 5 MB image fits.
    expect(plan.messageImageCount, 1);
    expect(plan.byMessageIndex[2]!.images, hasLength(1));
    expect(plan.byMessageIndex[0]!.images, isEmpty);
    expect(
      plan.byMessageIndex[0]!.cleanText,
      contains('earlier image omitted'),
    );
    expect(plan.omittedCount, 1);
  });

  test(
    'ToolImagePlan reports totalBase64Bytes and shares the combined slot cap',
    () async {
      final userPaths = <String>[
        for (var i = 0; i < 6; i++) await writePng('user_$i.png'),
      ];
      final toolPaths = <String>[
        for (var i = 0; i < 3; i++) await writePng('tool_$i.png'),
      ];
      final messages = <Map<String, dynamic>>[
        <String, dynamic>{
          'role': 'user',
          'content': userPaths.map((x) => '![x]($x)').join('\n'),
        },
        <String, dynamic>{
          'role': 'assistant',
          'content': '\n\n',
          'tool_calls': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'call_1',
              'type': 'function',
              'function': <String, dynamic>{
                'name': 'file_view_image',
                'arguments': '{}',
              },
            },
          ],
        },
        <String, dynamic>{
          'role': 'tool',
          'name': 'file_view_image',
          'tool_call_id': 'call_1',
          'content': toolPaths.map((x) => '[image:$x]').join('\n'),
        },
      ];
      final policy = ToolImagePolicy(workspaceRoot: workspace.path).resolve();

      final plan = await VisionRequestImagePlanner.build(
        messages: messages,
        target: VisionImageTarget.openAiChat,
        profile: VisionImageProfile.user,
        canImageInput: true,
        toolImageTarget: VisionImageTarget.openAiChat,
        toolImagePolicy: policy,
      );

      expect(plan.toolImagePlan.totalImages, 3);
      expect(plan.toolImagePlan.totalBase64Bytes, greaterThan(0));
      // Combined user+tool cap: openAiChat user spec allows 8 images.
      expect(plan.totalImages, 8);
      expect(plan.messageImageCount, 5);
      expect(plan.byMessageIndex[0]!.images, hasLength(5));
      expect(plan.omittedCount, 1);
    },
  );

  test('ToolImagePlan without maxImages keeps the legacy tool caps', () async {
    final paths = <String>[
      for (var i = 0; i < 9; i++) await writePng('cap_$i.png'),
    ];
    final messages = <Map<String, dynamic>>[
      for (var i = 0; i < paths.length; i++)
        <String, dynamic>{
          'role': 'tool',
          'name': 'file_view_image',
          'tool_call_id': 'call_$i',
          'content': '[image:${paths[i]}]',
        },
    ];
    final policy = ToolImagePolicy(workspaceRoot: workspace.path).resolve();
    final plan = await ToolImagePlan.build(
      messages: messages,
      policy: policy,
      target: VisionImageTarget.claude,
      canImageInput: true,
    );
    expect(plan.totalImages, 8);
    expect(plan.totalBase64Bytes, greaterThan(0));
  });

  test(
    'ToolImagePlan marks limitReached when the shared byte budget is 0',
    () async {
      final path = await writePng('budget.png');
      final policy = ToolImagePolicy(workspaceRoot: workspace.path).resolve();
      final plan = await ToolImagePlan.build(
        messages: <Map<String, dynamic>>[
          <String, dynamic>{
            'role': 'tool',
            'name': 'file_view_image',
            'tool_call_id': 'call_1',
            'content': '[image:$path]',
          },
        ],
        policy: policy,
        target: VisionImageTarget.claude,
        canImageInput: true,
        maxTotalBase64Bytes: 0,
      );
      expect(plan.totalImages, 0);
      expect(plan.totalBase64Bytes, 0);
      expect(
        plan.statusesByToolCallId['call_1']?.state,
        ToolImageSendState.limitReached,
      );
    },
  );

  test('maps image_too_many_pixels to ToolImageSendState.tooLarge', () async {
    final path = p.join(workspace.path, 'bomb.png');
    await File(path).writeAsBytes(_pngHeaderOnlyPng(8500, 8500));
    final policy = ToolImagePolicy(workspaceRoot: workspace.path).resolve();
    final plan = await ToolImagePlan.build(
      messages: <Map<String, dynamic>>[
        <String, dynamic>{
          'role': 'tool',
          'name': 'file_view_image',
          'tool_call_id': 'call_bomb',
          'content': '[image:$path]',
        },
      ],
      policy: policy,
      target: VisionImageTarget.claude,
      canImageInput: true,
    );
    expect(plan.totalImages, 0);
    expect(plan.errors.single.code, 'image_too_many_pixels');
    expect(plan.errors.single.detail, contains('8500x8500'));
    expect(
      plan.statusesByToolCallId['call_bomb']?.state,
      ToolImageSendState.tooLarge,
    );
  });

  test('maps image_encode_failed to ToolImageSendState.decodeFailed', () async {
    final path = await writePng('encode_fail.png');
    final policy = ToolImagePolicy(workspaceRoot: workspace.path).resolve();
    final plan = await ToolImagePlan.build(
      messages: <Map<String, dynamic>>[
        <String, dynamic>{
          'role': 'tool',
          'name': 'file_view_image',
          'tool_call_id': 'call_fail',
          'content': '[image:$path]',
        },
      ],
      policy: policy,
      target: VisionImageTarget.claude,
      canImageInput: true,
      codec: _FailingCodec(),
    );
    expect(plan.totalImages, 0);
    expect(plan.errors.single.code, 'image_encode_failed');
    expect(
      plan.statusesByToolCallId['call_fail']?.state,
      ToolImageSendState.decodeFailed,
    );
  });

  test(
    'newest-first allocation keeps recent images and omits older ones',
    () async {
      final messages = <Map<String, dynamic>>[
        for (var i = 0; i < 4; i++)
          <String, dynamic>{
            'role': 'user',
            'content': 'msg $i [image:${dataUri('AAAA')}]',
          },
      ];
      final plan = await VisionRequestImagePlanner.build(
        messages: messages,
        target: VisionImageTarget.responses,
        profile: VisionImageProfile.user,
        canImageInput: true,
        codec: _FixedSizeCodec(3750000),
      );

      expect(plan.messageImageCount, 3);
      expect(plan.byMessageIndex[3]!.images, hasLength(1));
      expect(plan.byMessageIndex[2]!.images, hasLength(1));
      expect(plan.byMessageIndex[1]!.images, hasLength(1));
      expect(plan.byMessageIndex[0]!.images, isEmpty);
      expect(
        plan.byMessageIndex[0]!.cleanText,
        contains('earlier image omitted'),
      );
      expect(plan.omittedCount, 1);
    },
  );

  test('userImagePaths separates videos from images when allowed', () async {
    final imagePath = await writePng('shot.png');
    final mp4 = await writeSparse('clip.mp4', 1024);
    final mov = await writeSparse('clip.mov', 1024);
    final plan = await VisionRequestImagePlanner.build(
      messages: <Map<String, dynamic>>[
        <String, dynamic>{'role': 'user', 'content': 'look'},
      ],
      target: VisionImageTarget.openAiChat,
      profile: VisionImageProfile.user,
      canImageInput: true,
      allowNativeVideo: true,
      userImagePaths: <String>[mp4, mov, imagePath],
    );

    final entry = plan.byMessageIndex[0]!;
    expect(entry.videos, <String>[mp4, mov]);
    expect(entry.images, hasLength(1));
    expect(entry.images.single.mime, 'image/png');
  });

  test('native video defaults off: no videos, video_unsupported issue, no placeholder', () async {
    final mp4 = await writeSparse('clip.mp4', 1024);
    final plan = await VisionRequestImagePlanner.build(
      messages: <Map<String, dynamic>>[
        <String, dynamic>{'role': 'user', 'content': 'describe this'},
      ],
      target: VisionImageTarget.openAiChat,
      profile: VisionImageProfile.user,
      canImageInput: true,
      userImagePaths: <String>[mp4],
    );
    // No images/markup: no draft entry, but the video issue is still recorded
    // and no `[video: name]` placeholder text is ever produced.
    expect(plan.byMessageIndex[0], isNull);
    expect(plan.totalImages, 0);
    expect(plan.issues.map((e) => e.code), contains('video_unsupported'));
  });

  test(
    'responses target never takes planner videos even when allowed',
    () async {
      final mp4 = await writeSparse('clip.mp4', 1024);
      final plan = await VisionRequestImagePlanner.build(
        messages: <Map<String, dynamic>>[
          <String, dynamic>{'role': 'user', 'content': 'describe this'},
        ],
        target: VisionImageTarget.responses,
        profile: VisionImageProfile.user,
        canImageInput: true,
        allowNativeVideo: true,
        userImagePaths: <String>[mp4],
      );
      expect(plan.byMessageIndex[0], isNull);
      expect(plan.totalImages, 0);
      expect(plan.issues.map((e) => e.code), contains('video_unsupported'));
    },
  );

  test(
    '12 MiB video is charged first against the 24 MiB media budget',
    () async {
      final mp4 = await writeSparse('clip.mp4', 12 * 1024 * 1024);
      final png1 = await writePng('one.png', width: 8, height: 8);
      final png2 = await writePng('two.png', width: 9, height: 9);
      final plan = await VisionRequestImagePlanner.build(
        messages: <Map<String, dynamic>>[
          <String, dynamic>{'role': 'user', 'content': 'look'},
        ],
        target: VisionImageTarget.openAiChat,
        profile: VisionImageProfile.user,
        canImageInput: true,
        allowNativeVideo: true,
        userImagePaths: <String>[mp4, png1, png2],
        // 3_750_000 raw -> 5_000_000 base64 chars per image. Image budget =
        // min(12 MiB spec, 24 MiB - 16 MiB video) = 8 MiB -> one image fits.
        codec: _FixedSizeCodec(3750000),
      );
      final entry = plan.byMessageIndex[0]!;
      expect(entry.videos, <String>[mp4]);
      expect(plan.messageImageCount, 1);
      expect(plan.messageImageBase64Bytes, 5000000);
      expect(plan.omittedCount, 1);
      expect(entry.cleanText, contains('earlier image omitted'));
    },
  );

  test(
    'single video over the 24 MiB encoded budget throws typed error',
    () async {
      final mp4 = await writeSparse('big.mp4', 19 * 1024 * 1024);
      await expectLater(
        VisionRequestImagePlanner.build(
          messages: <Map<String, dynamic>>[
            <String, dynamic>{'role': 'user', 'content': 'look'},
          ],
          target: VisionImageTarget.gemini,
          profile: VisionImageProfile.user,
          canImageInput: true,
          allowNativeVideo: true,
          userImagePaths: <String>[mp4],
        ),
        throwsA(
          isA<InlineMediaBudgetExceededException>()
              .having((e) => e.code, 'code', 'inline_media_too_large')
              .having(
                (e) => e.budgetBytes,
                'budgetBytes',
                inlineMediaBudgetBytes,
              ),
        ),
      );
    },
  );

  test('multiple videos share the same 24 MiB budget', () async {
    final a = await writeSparse('a.mp4', 13 * 1024 * 1024);
    final b = await writeSparse('b.mp4', 12 * 1024 * 1024);
    await expectLater(
      VisionRequestImagePlanner.build(
        messages: <Map<String, dynamic>>[
          <String, dynamic>{'role': 'user', 'content': 'look'},
        ],
        target: VisionImageTarget.gemini,
        profile: VisionImageProfile.user,
        canImageInput: true,
        allowNativeVideo: true,
        userImagePaths: <String>[a, b],
      ),
      throwsA(isA<InlineMediaBudgetExceededException>()),
    );
  });

  test('data URI videos count by base64 length; remote URLs count 0', () async {
    final dataVideo = 'data:video/mp4;base64,${'A' * 128}';
    final plan = await VisionRequestImagePlanner.build(
      messages: <Map<String, dynamic>>[
        <String, dynamic>{'role': 'user', 'content': 'look'},
      ],
      target: VisionImageTarget.gemini,
      profile: VisionImageProfile.user,
      canImageInput: true,
      allowNativeVideo: true,
      userImagePaths: <String>[dataVideo, 'https://example.com/clip.mp4'],
    );
    final entry = plan.byMessageIndex[0]!;
    expect(entry.videos, <String>[dataVideo, 'https://example.com/clip.mp4']);
  });

  test(
    'native input plus video fills the shared budget; images get zero',
    () async {
      // 12 MiB raw -> 16 MiB base64; 8 MiB native + 16 MiB video = 24 MiB exactly.
      final mp4 = await writeSparse('clip.mp4', 12 * 1024 * 1024);
      final native = <String, dynamic>{
        'protocol': NativeInputProtocol.gemini.name,
        'parts': <Map<String, dynamic>>[
          <String, dynamic>{
            'inline_data': <String, dynamic>{
              'mime_type': 'application/pdf',
              'data': 'A' * (8 * 1024 * 1024),
            },
          },
        ],
      };
      final plan = await VisionRequestImagePlanner.build(
        messages: <Map<String, dynamic>>[
          <String, dynamic>{
            'role': 'user',
            'content': 'see [image:${dataUri('AAAA')}]',
            '_native_input': native,
          },
        ],
        target: VisionImageTarget.gemini,
        profile: VisionImageProfile.user,
        canImageInput: true,
        allowNativeVideo: true,
        nativeProtocol: NativeInputProtocol.gemini,
        userImagePaths: <String>[mp4],
        codec: _FixedSizeCodec(3750000),
      );
      // 8 MiB native + 16 MiB video = 24 MiB exactly -> zero image budget.
      expect(plan.nativeUsedBase64Bytes, 8 * 1024 * 1024);
      expect(plan.byMessageIndex[0]!.videos, <String>[mp4]);
      expect(plan.messageImageCount, 0);
      expect(plan.omittedCount, 1);
    },
  );

  test('native input plus oversized video exceeds the shared budget', () async {
    // 13 MiB raw -> ~17.3 MiB base64 > 16 MiB remaining after 8 MiB native.
    final mp4 = await writeSparse('clip.mp4', 13 * 1024 * 1024);
    final native = <String, dynamic>{
      'protocol': NativeInputProtocol.gemini.name,
      'parts': <Map<String, dynamic>>[
        <String, dynamic>{
          'inline_data': <String, dynamic>{
            'mime_type': 'application/pdf',
            'data': 'A' * (8 * 1024 * 1024),
          },
        },
      ],
    };
    await expectLater(
      VisionRequestImagePlanner.build(
        messages: <Map<String, dynamic>>[
          <String, dynamic>{
            'role': 'user',
            'content': 'see',
            '_native_input': native,
          },
        ],
        target: VisionImageTarget.gemini,
        profile: VisionImageProfile.user,
        canImageInput: true,
        allowNativeVideo: true,
        nativeProtocol: NativeInputProtocol.gemini,
        userImagePaths: <String>[mp4],
      ),
      throwsA(isA<InlineMediaBudgetExceededException>()),
    );
  });

  test('unreadable video throws InlineMediaUnreadableException', () async {
    final missing = p.join(workspace.path, 'missing.mp4');
    await expectLater(
      VisionRequestImagePlanner.build(
        messages: <Map<String, dynamic>>[
          <String, dynamic>{'role': 'user', 'content': 'look'},
        ],
        target: VisionImageTarget.gemini,
        profile: VisionImageProfile.user,
        canImageInput: true,
        allowNativeVideo: true,
        userImagePaths: <String>[missing],
      ),
      throwsA(
        isA<InlineMediaUnreadableException>().having(
          (e) => e.code,
          'code',
          'video_unreadable',
        ),
      ),
    );
  });

  test(
    'dedups [image:path], Markdown local image and userImagePaths',
    () async {
      final path = await writePng('dup.png');
      final plan = await VisionRequestImagePlanner.build(
        messages: <Map<String, dynamic>>[
          <String, dynamic>{
            'role': 'user',
            'content': 'see [image:$path]\n![chart]($path)\nand this',
          },
        ],
        target: VisionImageTarget.claude,
        profile: VisionImageProfile.user,
        canImageInput: true,
        userImagePaths: <String>[path],
      );

      final entry = plan.byMessageIndex[0]!;
      expect(entry.images, hasLength(1));
      expect(entry.cleanText, isNot(contains('[image:')));
      expect(entry.cleanText, isNot(contains('![')));
      expect(plan.totalImages, 1);
    },
  );

  test('data URIs: rejects oversized payloads before decode', () async {
    final hugePayload = 'A' * (base64EncodedLength(12 * 1024 * 1024) + 4);
    final uri = dataUri(hugePayload);
    final plan = await VisionRequestImagePlanner.build(
      messages: <Map<String, dynamic>>[
        <String, dynamic>{'role': 'user', 'content': 'x [image:$uri]'},
      ],
      target: VisionImageTarget.claude,
      profile: VisionImageProfile.tool,
      canImageInput: true,
    );
    final entry = plan.byMessageIndex[0]!;
    expect(entry.images, isEmpty);
    expect(entry.cleanText, contains('[image skipped (image_too_large)'));
    expect(plan.issues.single.code, 'image_too_large');
  });

  test('data URIs: non-base64 and SVG stay plain text', () async {
    const raw =
        'A ![x](data:image/svg+xml;base64,PHN2Zz48L3N2Zz4=) '
        'B [image:data:image/png,rawstuff] C';
    final plan = await VisionRequestImagePlanner.build(
      messages: <Map<String, dynamic>>[
        <String, dynamic>{'role': 'user', 'content': raw},
      ],
      target: VisionImageTarget.responses,
      profile: VisionImageProfile.user,
      canImageInput: true,
    );
    final entry = plan.byMessageIndex[0]!;
    expect(entry.images, isEmpty);
    expect(entry.cleanText, raw);
  });

  test('data URIs: declared MIME is corrected from magic bytes', () async {
    final jpeg = img.encodeJpg(
      img.Image(width: 24, height: 16, numChannels: 3),
    );
    final uri = dataUri(base64Encode(jpeg), mime: 'image/png');
    final plan = await VisionRequestImagePlanner.build(
      messages: <Map<String, dynamic>>[
        <String, dynamic>{'role': 'user', 'content': '[image:$uri]'},
      ],
      target: VisionImageTarget.responses,
      profile: VisionImageProfile.user,
      canImageInput: true,
    );
    final entry = plan.byMessageIndex[0]!;
    expect(entry.images, hasLength(1));
    expect(entry.images.single.mime, 'image/jpeg');
  });

  test(
    'canImageInput=false blocks tool images but keeps user attachments',
    () async {
      final path = await writePng('tool.png');
      final toolPath = p.join(workspace.path, 'tool_extra.png');
      await File(toolPath).writeAsBytes(await File(path).readAsBytes());
      final policy = ToolImagePolicy(workspaceRoot: workspace.path).resolve();
      final plan = await VisionRequestImagePlanner.build(
        messages: <Map<String, dynamic>>[
          <String, dynamic>{'role': 'user', 'content': 'look [image:$path]'},
          <String, dynamic>{
            'role': 'assistant',
            'content': '\n\n',
            'tool_calls': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'call_1',
                'type': 'function',
                'function': <String, dynamic>{
                  'name': 'file_view_image',
                  'arguments': '{}',
                },
              },
            ],
          },
          <String, dynamic>{
            'role': 'tool',
            'name': 'file_view_image',
            'tool_call_id': 'call_1',
            'content': '[image:$toolPath]',
          },
        ],
        target: VisionImageTarget.claude,
        profile: VisionImageProfile.user,
        canImageInput: false,
        toolImageTarget: VisionImageTarget.claude,
        toolImagePolicy: policy,
      );

      expect(
        plan.toolImagePlan.statusesByToolCallId['call_1']?.state,
        ToolImageSendState.modelUnsupported,
      );
      expect(plan.toolImagePlan.totalImages, 0);
      expect(plan.byMessageIndex[0]!.images, hasLength(1));
    },
  );

  test(
    'Responses dedups an assistant image already attached to the tail user',
    () async {
      final path = await writePng('gen.png');
      final plan = await VisionRequestImagePlanner.build(
        messages: <Map<String, dynamic>>[
          <String, dynamic>{'role': 'user', 'content': 'draw'},
          <String, dynamic>{
            'role': 'assistant',
            'content': 'here ![gen]($path)',
          },
          <String, dynamic>{'role': 'user', 'content': 'look [image:$path]'},
        ],
        target: VisionImageTarget.responses,
        profile: VisionImageProfile.user,
        canImageInput: true,
      );
      expect(plan.byMessageIndex[2]!.images, hasLength(1));
      expect(plan.messageImageCount, 1);
      expect(plan.totalImages, 1);
    },
  );

  test('Responses only normalizes the newest assistant image', () async {
    final older = await writePng('older.png');
    final newer = await writePng('newer.png');
    final codec = _CountingCodec();
    final plan = await VisionRequestImagePlanner.build(
      messages: <Map<String, dynamic>>[
        <String, dynamic>{'role': 'user', 'content': 'start'},
        <String, dynamic>{'role': 'assistant', 'content': 'older ![a]($older)'},
        <String, dynamic>{'role': 'user', 'content': 'middle'},
        <String, dynamic>{'role': 'assistant', 'content': 'newer ![b]($newer)'},
        <String, dynamic>{'role': 'user', 'content': 'final'},
      ],
      target: VisionImageTarget.responses,
      profile: VisionImageProfile.user,
      canImageInput: true,
      codec: codec,
    );
    expect(codec.fileCalls, 1);
    expect(plan.messageImageCount, 1);
    expect(plan.totalImages, 1);
    expect(plan.byMessageIndex[4]!.images, hasLength(1));
    expect(
      plan.byMessageIndex[1]!.cleanText,
      contains('[assistant image: older.png]'),
    );
    expect(
      plan.byMessageIndex[3]!.cleanText,
      contains('[assistant image: newer.png]'),
    );
  });

  test(
    'remote markdown images stay plain text without probing across targets',
    () async {
      const raw = 'see ![alt](https://example.com/x.png)';
      for (final target in VisionImageTarget.values) {
        final plan = await VisionRequestImagePlanner.build(
          messages: <Map<String, dynamic>>[
            <String, dynamic>{'role': 'user', 'content': raw},
          ],
          target: target,
          profile: VisionImageProfile.user,
          canImageInput: true,
        );
        final entry = plan.byMessageIndex[0]!;
        expect(entry.remoteImageUrls, isEmpty);
        expect(entry.images, isEmpty);
        expect(entry.cleanText, raw);
      }
    },
  );

  test(
    'explicit remote markers and userImagePaths attach where supported',
    () async {
      const raw = 'see [image:https://example.com/x.png]';
      for (final target in const <VisionImageTarget>[
        VisionImageTarget.responses,
        VisionImageTarget.claude,
        VisionImageTarget.openAiChat,
      ]) {
        final plan = await VisionRequestImagePlanner.build(
          messages: <Map<String, dynamic>>[
            <String, dynamic>{'role': 'user', 'content': raw},
          ],
          target: target,
          profile: VisionImageProfile.user,
          canImageInput: true,
          userImagePaths: const <String>['https://example.com/y.png'],
        );
        final entry = plan.byMessageIndex[0]!;
        expect(entry.remoteImageUrls, <String>[
          'https://example.com/x.png',
          'https://example.com/y.png',
        ]);
        expect(entry.cleanText, 'see');
      }

      final gemini = await VisionRequestImagePlanner.build(
        messages: <Map<String, dynamic>>[
          <String, dynamic>{'role': 'user', 'content': raw},
        ],
        target: VisionImageTarget.gemini,
        profile: VisionImageProfile.user,
        canImageInput: true,
        userImagePaths: const <String>['https://example.com/y.png'],
      );
      expect(gemini.byMessageIndex[0]!.remoteImageUrls, <String>[
        'https://example.com/y.png',
      ]);
      expect(gemini.byMessageIndex[0]!.cleanText, raw);

      final nonVision = await VisionRequestImagePlanner.build(
        messages: <Map<String, dynamic>>[
          <String, dynamic>{'role': 'user', 'content': raw},
        ],
        target: VisionImageTarget.responses,
        profile: VisionImageProfile.user,
        canImageInput: false,
        userImagePaths: const <String>['https://example.com/y.png'],
      );
      expect(nonVision.byMessageIndex[0]!.remoteImageUrls, isEmpty);
      expect(nonVision.byMessageIndex[0]!.cleanText, contains(raw));
      expect(
        nonVision.byMessageIndex[0]!.cleanText,
        contains('[image: https://example.com/y.png]'),
      );
    },
  );

  test(
    'UNC userImagePaths degrade to a placeholder instead of an empty draft',
    () async {
      final plan = await VisionRequestImagePlanner.build(
        messages: <Map<String, dynamic>>[
          <String, dynamic>{'role': 'user', 'content': ''},
        ],
        target: VisionImageTarget.gemini,
        profile: VisionImageProfile.user,
        canImageInput: true,
        userImagePaths: <String>[r'\\server\share\secret.png'],
      );
      final entry = plan.byMessageIndex[0]!;
      expect(entry.images, isEmpty);
      expect(
        entry.cleanText,
        contains('[image skipped (image_not_found): secret.png]'),
      );
    },
  );

  test('Responses does not fall back to an older assistant image when the newest fails', () async {
    final older = await writePng('older.png');
    final missing = p.join(workspace.path, 'missing.png');
    final plan = await VisionRequestImagePlanner.build(
      messages: <Map<String, dynamic>>[
        <String, dynamic>{'role': 'user', 'content': 'start'},
        <String, dynamic>{'role': 'assistant', 'content': 'older ![a]($older)'},
        <String, dynamic>{'role': 'user', 'content': 'middle'},
        <String, dynamic>{
          'role': 'assistant',
          'content': 'newer ![b]($missing)',
        },
        <String, dynamic>{'role': 'user', 'content': 'final'},
      ],
      target: VisionImageTarget.responses,
      profile: VisionImageProfile.user,
      canImageInput: true,
    );
    expect(plan.totalImages, 0);
    expect(plan.messageImageCount, 0);
    expect(plan.byMessageIndex[4], isNull);
    expect(
      plan.byMessageIndex[3]!.cleanText,
      contains('[assistant image: missing.png]'),
    );
    expect(
      plan.byMessageIndex[1]!.cleanText,
      contains('[assistant image: older.png]'),
    );
  });

  test('normalizeUserImages=false leaves message images untouched', () async {
    final path = await writePng('off.png');
    final raw = 'see [image:$path]';
    final plan = await VisionRequestImagePlanner.build(
      messages: <Map<String, dynamic>>[
        <String, dynamic>{'role': 'user', 'content': raw},
      ],
      target: VisionImageTarget.claude,
      profile: VisionImageProfile.user,
      canImageInput: true,
      normalizeUserImages: false,
      userImagePaths: <String>[path],
    );

    expect(plan.normalizeUserImages, isFalse);
    expect(plan.byMessageIndex, isEmpty);
    expect(plan.totalImages, 0);
    expect(plan.messageImageCount, 0);
  });
}

Uint8List _pngHeaderOnlyPng(int width, int height) {
  final ihdrData = <int>[
    (width >> 24) & 0xFF,
    (width >> 16) & 0xFF,
    (width >> 8) & 0xFF,
    width & 0xFF,
    (height >> 24) & 0xFF,
    (height >> 16) & 0xFF,
    (height >> 8) & 0xFF,
    height & 0xFF,
    8,
    2,
    0,
    0,
    0,
  ];
  final out = BytesBuilder();
  out.add(<int>[137, 80, 78, 71, 13, 10, 26, 10]);
  out.add(_pngChunk('IHDR', ihdrData));
  out.add(_pngChunk('IEND', const <int>[]));
  return out.takeBytes();
}

int _crc32(List<int> data) {
  var crc = 0xFFFFFFFF;
  for (final b in data) {
    crc ^= b;
    for (var i = 0; i < 8; i++) {
      if (crc & 1 != 0) {
        crc = (crc >>> 1) ^ 0xEDB88320;
      } else {
        crc >>>= 1;
      }
    }
  }
  return crc ^ 0xFFFFFFFF;
}

List<int> _pngChunk(String type, List<int> data) {
  final out = BytesBuilder();
  final len = data.length;
  out.add(<int>[
    (len >> 24) & 0xFF,
    (len >> 16) & 0xFF,
    (len >> 8) & 0xFF,
    len & 0xFF,
  ]);
  final typeBytes = type.codeUnits;
  out.add(typeBytes);
  out.add(data);
  final crc = _crc32(<int>[...typeBytes, ...data]);
  out.add(<int>[
    (crc >> 24) & 0xFF,
    (crc >> 16) & 0xFF,
    (crc >> 8) & 0xFF,
    crc & 0xFF,
  ]);
  return out.takeBytes();
}
