import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/services/backup/backup_encryption.dart';

void main() {
  const password = 'correct horse battery staple';
  const payload =
      '{"provider_configs_v1":"{\\"openai\\":{\\"apiKey\\":\\"sk-test\\"}}"}';

  test('encrypt/decrypt round-trips the settings payload', () {
    final envelope = BackupCipher.encryptSettings(payload, password);
    expect(BackupCipher.decryptSettings(envelope, password), payload);
  });

  test('wrong password is rejected', () {
    final envelope = BackupCipher.encryptSettings(payload, password);
    expect(
      () => BackupCipher.decryptSettings(envelope, 'not-the-password'),
      throwsA(isA<BackupWrongPasswordException>()),
    );
  });

  test('tampered ciphertext is rejected', () {
    final envelope = BackupCipher.encryptSettings(payload, password);
    final json = jsonDecode(utf8.decode(envelope)) as Map<String, dynamic>;
    final cipherText = base64Decode(json['ciphertext'] as String);
    cipherText[0] ^= 0xff;
    json['ciphertext'] = base64Encode(cipherText);
    expect(
      () =>
          BackupCipher.decryptSettings(utf8.encode(jsonEncode(json)), password),
      throwsA(isA<BackupWrongPasswordException>()),
    );
  });

  test('envelope is versioned and names the KDF parameters', () {
    final json = jsonDecode(
      utf8.decode(BackupCipher.encryptSettings(payload, password)),
    ) as Map<String, dynamic>;
    expect(json['format'], BackupCipher.envelopeFormat);
    expect(json['version'], BackupCipher.envelopeVersion);
    expect(json['alg'], 'AES-256-GCM');
    final kdf = json['kdf'] as Map<String, dynamic>;
    expect(kdf['name'], 'argon2id');
    expect(kdf['memoryKiB'], BackupCipher.kdfMemoryKiB);
    expect(kdf['iterations'], BackupCipher.kdfIterations);
    expect(kdf['lanes'], BackupCipher.kdfLanes);
    expect((kdf['salt'] as String).isNotEmpty, isTrue);
    expect((json['nonce'] as String).isNotEmpty, isTrue);
  });

  test('empty password is rejected at encryption time', () {
    expect(
      () => BackupCipher.encryptSettings(payload, ''),
      throwsA(isA<BackupEncryptionFormatException>()),
    );
  });

  test('plaintext payloads are not mistaken for an envelope', () {
    final json = jsonDecode(payload) as Map<String, dynamic>;
    expect(BackupCipher.isEncryptedPayload(json), isFalse);
  });
}
