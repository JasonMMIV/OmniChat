import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';
import 'package:pointycastle/key_derivators/argon2.dart';

/// §7.3 C-S01: optional password encryption for the backup settings payload.
///
/// The whole `settings.json` document (provider API keys, WebDAV/Dropbox
/// credentials, proxy passwords, ...) is encrypted as one blob. Argon2id
/// (19 MiB, 2 passes, 1 lane) derives a 256-bit key from the user password and
/// AES-256-GCM seals it. The envelope is versioned so a future KDF/cipher
/// upgrade can stay restorable.
///
/// Backups without a password keep writing a plaintext `settings.json`;
/// reading accepts both forms, so older backups stay restorable and the
/// cross-device migration semantics of §7.3 are preserved.
class BackupPasswordRequiredException implements Exception {
  const BackupPasswordRequiredException();

  @override
  String toString() => 'This backup is encrypted; a password is required.';
}

class BackupWrongPasswordException implements Exception {
  const BackupWrongPasswordException();

  @override
  String toString() => 'Wrong password or corrupted backup.';
}

class BackupEncryptionFormatException implements Exception {
  const BackupEncryptionFormatException(this.message);

  final String message;

  @override
  String toString() => 'Invalid encrypted backup: $message';
}

class BackupCipher {
  BackupCipher._();

  static const String plainSettingsEntry = 'settings.json';
  static const String encryptedSettingsEntry = 'settings.enc.json';

  static const String envelopeFormat = 'omnichat-backup-settings';
  static const int envelopeVersion = 1;

  static const String _algorithm = 'AES-256-GCM';
  static const String _kdfName = 'argon2id';

  /// OWASP-recommended Argon2id baseline: m=19 MiB, t=2, p=1.
  static const int kdfMemoryKiB = 19 * 1024;
  static const int kdfIterations = 2;
  static const int kdfLanes = 1;

  static const int _saltLength = 16;
  static const int _nonceLength = 12;
  static const int _keyLength = 32;
  static const int _tagBits = 128;

  // A hostile backup must not be able to demand an unbounded decrypt buffer.
  static const int _maxCiphertextBytes = 64 * 1024 * 1024;

  /// Upper bound for the settings entry read from a backup archive before it
  /// is decompressed. The ciphertext cap (64 MiB) inflates to about 85.3 MiB
  /// once base64 encoded, so 100 MiB keeps the guard consistent with the
  /// existing decryption limits.
  static const int maxSettingsEntryBytes = 100 * 1024 * 1024;

  static bool isEncryptedPayload(Map<String, dynamic> json) =>
      json['format'] == envelopeFormat;

  /// Decodes the settings map from a backup entry.
  ///
  /// [encrypted] is true for `settings.enc.json`. A plaintext entry is also
  /// checked for a mislabeled envelope, so an archive that stores the envelope
  /// under `settings.json` still asks for the password instead of failing with
  /// an opaque JSON error.
  static Map<String, dynamic> decodeSettingsEntry(
    List<int> bytes, {
    required bool encrypted,
    String? password,
  }) {
    // decryptSettings validates the envelope before it asks for a password,
    // so a damaged envelope reports damage instead of prompting first.
    if (encrypted) {
      return _decodeSettingsObject(decryptSettings(bytes, password ?? ''));
    }
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is Map<String, dynamic> && isEncryptedPayload(decoded)) {
      return _decodeSettingsObject(decryptSettings(bytes, password ?? ''));
    }
    if (decoded is! Map<String, dynamic>) {
      // Plaintext settings, not encryption: let callers treat this like any
      // other malformed settings payload instead of an encryption failure.
      throw const FormatException('Settings payload is not a JSON object.');
    }
    return decoded;
  }

  /// Isolate-backed wrapper around [decodeSettingsEntry] for production
  /// callers.
  ///
  /// Preserves the synchronous decoder's behavior for a plaintext entry that
  /// actually holds an encrypted envelope: it still goes through the async
  /// decrypt path instead of failing with an opaque JSON error.
  static Future<Map<String, dynamic>> decodeSettingsEntryAsync(
    List<int> bytes, {
    required bool encrypted,
    String? password,
  }) async {
    if (encrypted) {
      return _decodeSettingsObject(
        await decryptSettingsAsync(bytes, password ?? ''),
      );
    }
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is Map<String, dynamic> && isEncryptedPayload(decoded)) {
      return _decodeSettingsObject(
        await decryptSettingsAsync(bytes, password ?? ''),
      );
    }
    if (decoded is! Map<String, dynamic>) {
      // Plaintext settings, not encryption: let callers treat this like any
      // other malformed settings payload instead of an encryption failure.
      throw const FormatException('Settings payload is not a JSON object.');
    }
    return decoded;
  }

  static Map<String, dynamic> _decodeSettingsObject(String json) {
    final decoded = jsonDecode(json);
    if (decoded is! Map<String, dynamic>) {
      throw const BackupEncryptionFormatException(
        'decrypted settings payload is not an object',
      );
    }
    return decoded;
  }

  /// Encrypts [settingsJson] into a versioned JSON envelope.
  ///
  /// [random] is a test-only seam for deterministic envelopes (Golden Vector
  /// tests). Production callers must omit it so salt/nonce come from
  /// [Random.secure]; [encryptSettingsAsync] intentionally does not expose it.
  static Uint8List encryptSettings(
    String settingsJson,
    String password, {
    Random? random,
  }) {
    final passwordBytes = utf8.encode(password);
    if (passwordBytes.isEmpty) {
      throw const BackupEncryptionFormatException('password is empty');
    }
    final rng = random ?? Random.secure();
    final salt = _randomBytes(_saltLength, rng);
    final nonce = _randomBytes(_nonceLength, rng);
    final key = _deriveKey(
      passwordBytes: passwordBytes,
      salt: salt,
      memoryKiB: kdfMemoryKiB,
      iterations: kdfIterations,
      lanes: kdfLanes,
    );
    final gcm = GCMBlockCipher(AESEngine())
      ..init(
        true,
        AEADParameters<KeyParameter>(
          KeyParameter(key),
          _tagBits,
          nonce,
          Uint8List(0),
        ),
      );
    final cipherText = gcm.process(
      Uint8List.fromList(utf8.encode(settingsJson)),
    );
    final envelope = <String, dynamic>{
      'format': envelopeFormat,
      'version': envelopeVersion,
      'alg': _algorithm,
      'kdf': <String, dynamic>{
        'name': _kdfName,
        'memoryKiB': kdfMemoryKiB,
        'iterations': kdfIterations,
        'lanes': kdfLanes,
        'salt': base64Encode(salt),
      },
      'nonce': base64Encode(nonce),
      'ciphertext': base64Encode(cipherText),
    };
    return Uint8List.fromList(utf8.encode(jsonEncode(envelope)));
  }

  /// Isolate-backed wrapper around [encryptSettings] for production callers.
  ///
  /// Argon2id (19 MiB, 2 passes) can block the UI isolate for 1-3 seconds on
  /// low-end devices, so key derivation runs off the UI isolate. Salt and
  /// nonce always come from [Random.secure]; no [Random] seam is exposed here
  /// because a custom generator is not sendable across isolates.
  static Future<Uint8List> encryptSettingsAsync(
    String settingsJson,
    String password,
  ) => Isolate.run(() => encryptSettings(settingsJson, password));

  /// Isolate-backed wrapper around [decryptSettings] for production callers.
  static Future<String> decryptSettingsAsync(
    List<int> envelopeBytes,
    String password,
  ) => Isolate.run(() => decryptSettings(envelopeBytes, password));

  /// Decrypts an envelope produced by [encryptSettings].
  static String decryptSettings(List<int> envelopeBytes, String password) {
    final Map<String, dynamic> envelope;
    try {
      final decoded = jsonDecode(utf8.decode(envelopeBytes));
      if (decoded is! Map<String, dynamic>) {
        throw const BackupEncryptionFormatException(
          'envelope is not an object',
        );
      }
      envelope = decoded;
    } on FormatException catch (error) {
      throw BackupEncryptionFormatException('envelope is not JSON: $error');
    }

    if (!isEncryptedPayload(envelope)) {
      throw const BackupEncryptionFormatException('unknown format');
    }
    if (envelope['version'] != envelopeVersion) {
      throw BackupEncryptionFormatException(
        'unsupported version ${envelope['version']}',
      );
    }
    if (envelope['alg'] != _algorithm) {
      throw BackupEncryptionFormatException(
        'unsupported cipher ${envelope['alg']}',
      );
    }

    final kdf = envelope['kdf'];
    if (kdf is! Map<String, dynamic> || kdf['name'] != _kdfName) {
      throw const BackupEncryptionFormatException('unsupported KDF');
    }
    final memoryKiB = (kdf['memoryKiB'] as num?)?.toInt() ?? -1;
    final iterations = (kdf['iterations'] as num?)?.toInt() ?? -1;
    final lanes = (kdf['lanes'] as num?)?.toInt() ?? -1;
    // Version 1 defines exactly these parameters. Accepting a wider range
    // would let a hostile envelope demand an arbitrarily expensive KDF.
    if (memoryKiB != kdfMemoryKiB ||
        iterations != kdfIterations ||
        lanes != kdfLanes) {
      throw const BackupEncryptionFormatException(
        'unsupported KDF parameters for version 1',
      );
    }

    final cipherTextB64 = envelope['ciphertext'];
    if (cipherTextB64 is! String ||
        cipherTextB64.length > (_maxCiphertextBytes * 4 ~/ 3) + 4) {
      throw const BackupEncryptionFormatException('invalid ciphertext');
    }

    final Uint8List salt;
    final Uint8List nonce;
    final Uint8List cipherText;
    try {
      salt = base64Decode(kdf['salt'] as String);
      nonce = base64Decode(envelope['nonce'] as String);
      cipherText = base64Decode(cipherTextB64);
    } catch (error) {
      throw BackupEncryptionFormatException('invalid base64: $error');
    }
    if (salt.length != _saltLength) {
      throw const BackupEncryptionFormatException('invalid salt');
    }
    if (nonce.length != _nonceLength) {
      throw const BackupEncryptionFormatException('invalid nonce');
    }
    if (cipherText.isEmpty || cipherText.length > _maxCiphertextBytes) {
      throw const BackupEncryptionFormatException('invalid ciphertext');
    }

    // Validate the envelope before demanding a password, so a damaged file does
    // not look like an ordinary encrypted backup first.
    if (password.isEmpty) {
      throw const BackupPasswordRequiredException();
    }

    final key = _deriveKey(
      passwordBytes: utf8.encode(password),
      salt: salt,
      memoryKiB: memoryKiB,
      iterations: iterations,
      lanes: lanes,
    );
    final gcm = GCMBlockCipher(AESEngine())
      ..init(
        false,
        AEADParameters<KeyParameter>(
          KeyParameter(key),
          _tagBits,
          nonce,
          Uint8List(0),
        ),
      );
    final Uint8List plainText;
    try {
      plainText = gcm.process(cipherText);
    } on InvalidCipherTextException {
      throw const BackupWrongPasswordException();
    }
    try {
      return utf8.decode(plainText);
    } on FormatException catch (error) {
      throw BackupEncryptionFormatException(
        'decrypted payload is not UTF-8: $error',
      );
    }
  }

  /// Argon2id key derivation. The parameters are part of the encryption
  /// format, not a supported public knob.
  static Uint8List _deriveKey({
    required List<int> passwordBytes,
    required Uint8List salt,
    required int memoryKiB,
    required int iterations,
    required int lanes,
  }) {
    final params = Argon2Parameters(
      Argon2Parameters.ARGON2_id,
      Uint8List.fromList(salt),
      desiredKeyLength: _keyLength,
      iterations: iterations,
      memory: memoryKiB,
      lanes: lanes,
    );
    final generator = Argon2BytesGenerator()..init(params);
    final key = Uint8List(_keyLength);
    generator.deriveKey(Uint8List.fromList(passwordBytes), 0, key, 0);
    // NB: Argon2Parameters.clear() calls Uint8List.clear(), which throws on
    // fixed-length typed lists in current SDKs — do not call it here.
    return key;
  }

  static Uint8List _randomBytes(int length, Random random) {
    final bytes = Uint8List(length);
    for (var i = 0; i < length; i++) {
      bytes[i] = random.nextInt(256);
    }
    return bytes;
  }
}
