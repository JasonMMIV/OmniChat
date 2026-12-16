import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/services/backup/backup_encryption.dart';

/// Deterministic [Random] for Golden Vector envelopes: `nextInt(256)` returns
/// 0, 1, 2, ... so the first 16 bytes are the salt and the next 12 the nonce.
class _FixedRandom implements Random {
  _FixedRandom(this._values);

  final List<int> _values;
  int _index = 0;

  @override
  int nextInt(int max) {
    final value = _values[_index % _values.length];
    _index++;
    return value % max;
  }

  @override
  double nextDouble() => 0;

  @override
  bool nextBool() => false;
}

void main() {
  const password = 'correct horse battery staple';
  const payload =
      '{"provider_configs_v1":"{\\"openai\\":{\\"apiKey\\":\\"sk-test\\"}}"}';

  // Golden Vector (v1 envelope). These constants must only be regenerated when
  // the envelope is intentionally bumped to v2; keep this v1 decryption test
  // so backups written by v1 builds stay restorable across dependency
  // upgrades (pubspec.lock is gitignored and pointycastle resolves ^4.0.0).
  const goldenPassword = 'golden-vector-password';
  const goldenPayload =
      '{"provider_configs_v1":"{\\"openai\\":{\\"apiKey\\":\\"sk-golden\\"}}","theme_mode_v1":"dark"}';
  const goldenSaltBase64 = 'AAECAwQFBgcICQoLDA0ODw==';
  const goldenNonceBase64 = 'EBESExQVFhcYGRob';
  const goldenCiphertextBase64 =
      '/TbutJw5xrje2Bbr6i9PnichkPX8zpkczL2USKLnPd0zG1JOd7RwSUBFn903Vu2R25SVTIB4Mu/uPcq5kf/Ds3NVWSq6qlK23Rj2KmslggkNJKx5paRuFsishGO4sJRBN1jx9O60J4I=';
  const goldenEnvelopeJson =
      '{"format":"omnichat-backup-settings","version":1,"alg":"AES-256-GCM","kdf":{"name":"argon2id","memoryKiB":19456,"iterations":2,"lanes":1,"salt":"AAECAwQFBgcICQoLDA0ODw=="},"nonce":"EBESExQVFhcYGRob","ciphertext":"/TbutJw5xrje2Bbr6i9PnichkPX8zpkczL2USKLnPd0zG1JOd7RwSUBFn903Vu2R25SVTIB4Mu/uPcq5kf/Ds3NVWSq6qlK23Rj2KmslggkNJKx5paRuFsishGO4sJRBN1jx9O60J4I="}';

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

  test('v1 golden vector decrypts to the fixed settings JSON', () {
    final bytes = utf8.encode(goldenEnvelopeJson);
    expect(BackupCipher.decryptSettings(bytes, goldenPassword), goldenPayload);
    expect(
      BackupCipher.decodeSettingsEntry(
        bytes,
        encrypted: true,
        password: goldenPassword,
      ),
      jsonDecode(goldenPayload),
    );
    expect(
      () => BackupCipher.decryptSettings(bytes, 'not-the-golden-password'),
      throwsA(isA<BackupWrongPasswordException>()),
    );
  });

  test('v1 golden vector encrypts to the fixed envelope fields', () {
    final envelope = BackupCipher.encryptSettings(
      goldenPayload,
      goldenPassword,
      random: _FixedRandom(List<int>.generate(28, (i) => i)),
    );
    final json = jsonDecode(utf8.decode(envelope)) as Map<String, dynamic>;
    expect(json['format'], 'omnichat-backup-settings');
    expect(json['version'], 1);
    expect(json['alg'], 'AES-256-GCM');
    final kdf = json['kdf'] as Map<String, dynamic>;
    expect(kdf['name'], 'argon2id');
    expect(kdf['memoryKiB'], 19456);
    expect(kdf['iterations'], 2);
    expect(kdf['lanes'], 1);
    expect(kdf['salt'], goldenSaltBase64);
    expect(json['nonce'], goldenNonceBase64);
    expect(json['ciphertext'], goldenCiphertextBase64);
    expect(
      BackupCipher.decryptSettings(envelope, goldenPassword),
      goldenPayload,
    );
  });

  test(
    'async isolate wrapper round-trips and keeps typed exceptions',
    () async {
      final envelope = await BackupCipher.encryptSettingsAsync(
        payload,
        password,
      );
      expect(
        await BackupCipher.decryptSettingsAsync(envelope, password),
        payload,
      );
      await expectLater(
        BackupCipher.decryptSettingsAsync(envelope, 'not-the-password'),
        throwsA(isA<BackupWrongPasswordException>()),
      );
      expect(
        await BackupCipher.decodeSettingsEntryAsync(
          envelope,
          encrypted: true,
          password: password,
        ),
        jsonDecode(payload),
      );
    },
  );

  test('async decode keeps settings entry semantics', () async {
    final plainBytes = utf8.encode(payload);
    expect(
      await BackupCipher.decodeSettingsEntryAsync(plainBytes, encrypted: false),
      jsonDecode(payload),
    );
    await expectLater(
      BackupCipher.decodeSettingsEntryAsync(
        utf8.encode('[1, 2, 3]'),
        encrypted: false,
      ),
      throwsA(isA<FormatException>()),
    );

    // An envelope stored under the plaintext name still asks for the password
    // (B8): it must not fail with an opaque JSON error on the async path.
    final envelope = await BackupCipher.encryptSettingsAsync(payload, password);
    await expectLater(
      BackupCipher.decodeSettingsEntryAsync(
        envelope,
        encrypted: false,
        password: '',
      ),
      throwsA(isA<BackupPasswordRequiredException>()),
    );
    expect(
      await BackupCipher.decodeSettingsEntryAsync(
        envelope,
        encrypted: false,
        password: password,
      ),
      jsonDecode(payload),
    );
  });
}
