// Attachment modality gate matrix (multimodal plan C1 / §4).
//
// Only audio can be definitively unsendable. PDF always has the text
// extraction fallback, images follow the existing path, and video keeps the
// userImagePaths path (§7 F5) — none of them may be reported as stripped.

import 'package:OmniChat/core/models/chat_input_data.dart';
import 'package:OmniChat/core/providers/model_provider.dart';
import 'package:OmniChat/features/home/services/attachment_modality_gate.dart';
import 'package:flutter_test/flutter_test.dart';

DocumentAttachment _doc(String name, String mime) =>
    DocumentAttachment(path: '/tmp/$name', fileName: name, mime: mime);

void main() {
  final audio = _doc('voice.mp3', 'audio/mpeg');
  final legacyAudio = _doc('voice.mp3', 'text/plain');
  final pdf = _doc('brief.pdf', 'application/pdf');
  final video = _doc('clip.mp4', 'video/mp4');

  test('model without audio input strips audio (including legacy MIME)', () {
    final info = ModelInfo(
      id: 'text-only',
      displayName: 'text-only',
      input: const [Modality.text, Modality.pdf],
    );
    final stripped = AttachmentModalityGate.unsupported([
      audio,
      legacyAudio,
      pdf,
      video,
    ], info);
    expect(stripped, containsAll(<DocumentAttachment>[audio, legacyAudio]));
    expect(stripped, isNot(contains(pdf)));
    expect(stripped, isNot(contains(video)));
  });

  test('policy gate strips audio even when the model advertises it', () {
    final info = ModelInfo(
      id: 'omni',
      displayName: 'omni',
      input: const [Modality.text, Modality.audio],
    );
    expect(
      AttachmentModalityGate.unsupported(
        [audio],
        info,
        nativeAudioEnabled: false,
      ),
      <DocumentAttachment>[audio],
    );
    expect(AttachmentModalityGate.unsupported([audio], info), isEmpty);
  });

  test('PDF/video/images are never reported by the audio gate', () {
    final info = ModelInfo(id: 'text-only', displayName: 'text-only');
    final stripped = AttachmentModalityGate.unsupported([
      pdf,
      video,
      _doc('photo.png', 'image/png'),
    ], info);
    expect(stripped, isEmpty);
  });

  test('unsupportedVideo fails closed without capability or native policy', () {
    final textOnly = ModelInfo(id: 'text-only', displayName: 'text-only');
    expect(
      AttachmentModalityGate.unsupportedVideo([video, pdf, audio], textOnly),
      <DocumentAttachment>[video],
    );
    final videoModel = ModelInfo(
      id: 'video-model',
      displayName: 'video-model',
      input: const [Modality.text, Modality.video],
    );
    expect(
      AttachmentModalityGate.unsupportedVideo([video], videoModel),
      <DocumentAttachment>[video],
    );
    expect(
      AttachmentModalityGate.unsupportedVideo(
        [video],
        videoModel,
        nativeVideoEnabled: true,
      ),
      isEmpty,
    );
    expect(
      AttachmentModalityGate.unsupportedVideo(
        [video],
        videoModel,
        nativeVideoEnabled: false,
      ),
      <DocumentAttachment>[video],
    );
    // Audio gate still ignores video on a video-capable model.
    expect(AttachmentModalityGate.unsupported([video], videoModel), isEmpty);
  });
}
