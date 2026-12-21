import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:catat_laris/core/constants/app_constants.dart';
import 'package:crypto/crypto.dart' as crypto_pkg;
import 'package:cryptography/cryptography.dart';

/// Hasil derivasi hash aman beserta salt ter-encode Base64.
class HashedSecret {
  const HashedSecret({
    required this.hashBase64,
    required this.saltBase64,
    required this.iterations,
  });

  final String hashBase64;
  final String saltBase64;
  final int iterations;
}

/// Layanan kriptografi lintas platform untuk Catat Laris:
/// - PBKDF2-HMAC-SHA256 untuk hashing PIN & Kode Pemulihan (PRD §5.1).
/// - AES-256-GCM untuk enkripsi file Backup (PRD §8.1).
/// - SHA-256 untuk checksum integritas arsip Backup.
class CryptoService {
  CryptoService({
    int? pinIterations,
    int? backupIterations,
  })  : _pinIterations = pinIterations ?? AppConstants.pbkdf2PinIterations,
        _backupIterations =
            backupIterations ?? AppConstants.pbkdf2BackupIterations;

  final int _pinIterations;
  final int _backupIterations;
  final Random _secureRandom = Random.secure();

  static const String _recoveryAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static const List<int> _encryptedBackupMagic = [0x43, 0x4C, 0x42, 0x4B]; // CLBK
  static const int _encryptedBackupFormatVersion = 1;

  /// Menghasilkan byte acak kriptografis.
  Uint8List generateRandomBytes(int length) {
    final bytes = Uint8List(length);
    for (var i = 0; i < length; i++) {
      bytes[i] = _secureRandom.nextInt(256);
    }
    return bytes;
  }

  /// Menghasilkan Kode Pemulihan offline 16 karakter format `XXXX-XXXX-XXXX-XXXX`.
  String generateRecoveryKey() {
    final buffer = StringBuffer();
    for (var i = 0; i < 16; i++) {
      if (i > 0 && i % 4 == 0) {
        buffer.write('-');
      }
      final idx = _secureRandom.nextInt(_recoveryAlphabet.length);
      buffer.write(_recoveryAlphabet[idx]);
    }
    return buffer.toString();
  }

  /// Menormalkan input kode pemulihan (hapus spasi/tanda hubung, kapitalisasi).
  String normalizeRecoveryKey(String input) {
    return input.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
  }

  /// Melakukan hashing secret (PIN atau Recovery Key) memakai PBKDF2-HMAC-SHA256 + salt 16 byte.
  Future<HashedSecret> hashSecret(String secret) async {
    final salt = generateRandomBytes(16);
    final derived = await _deriveKey(
      secret: secret,
      salt: salt,
      iterations: _pinIterations,
    );
    return HashedSecret(
      hashBase64: base64Encode(derived),
      saltBase64: base64Encode(salt),
      iterations: _pinIterations,
    );
  }

  /// Memverifikasi secret terhadap hash & salt tersimpan dengan constant-time comparison.
  Future<bool> verifySecret({
    required String secret,
    required String expectedHashBase64,
    required String saltBase64,
    required int iterations,
  }) async {
    final salt = base64Decode(saltBase64);
    final expected = base64Decode(expectedHashBase64);
    final actual = await _deriveKey(
      secret: secret,
      salt: salt,
      iterations: iterations,
    );
    return _constantTimeEquals(actual, expected);
  }

  /// Menghitung checksum SHA-256 hex untuk verifikasi integritas file backup.
  String sha256Hex(List<int> bytes) {
    return crypto_pkg.sha256.convert(bytes).toString();
  }

  /// Mengenkripsi payload bytes menggunakan AES-256-GCM dengan key dari PBKDF2 passphrase.
  /// Format output: `[4B magic "CLBK"][1B version][16B salt][12B nonce][ciphertext][16B MAC]`.
  Future<Uint8List> encryptAes256Gcm({
    required Uint8List plaintext,
    required String passphrase,
  }) async {
    final salt = generateRandomBytes(16);
    final nonce = generateRandomBytes(12);
    final keyBytes = await _deriveKey(
      secret: passphrase,
      salt: salt,
      iterations: _backupIterations,
    );

    final algorithm = AesGcm.with256bits();
    final secretKey = SecretKey(keyBytes);
    final secretBox = await algorithm.encrypt(
      plaintext,
      secretKey: secretKey,
      nonce: nonce,
    );

    final builder = BytesBuilder(copy: false)
      ..add(_encryptedBackupMagic)
      ..addByte(_encryptedBackupFormatVersion)
      ..add(salt)
      ..add(nonce)
      ..add(secretBox.cipherText)
      ..add(secretBox.mac.bytes);
    return builder.toBytes();
  }

  /// Mendekripsi payload AES-256-GCM Catat Laris; melempar [FormatException] / [SecretBoxAuthenticationError] jika salah.
  Future<Uint8List> decryptAes256Gcm({
    required Uint8List encryptedPayload,
    required String passphrase,
  }) async {
    const minLength = 4 + 1 + 16 + 12 + 16;
    if (encryptedPayload.length < minLength) {
      throw const FormatException('Format file backup terenkripsi tidak valid.');
    }
    for (var i = 0; i < 4; i++) {
      if (encryptedPayload[i] != _encryptedBackupMagic[i]) {
        throw const FormatException('Header file backup terenkripsi tidak dikenali.');
      }
    }
    final version = encryptedPayload[4];
    if (version != _encryptedBackupFormatVersion) {
      throw FormatException('Versi enkripsi backup ($version) tidak didukung.');
    }

    final salt = encryptedPayload.sublist(5, 21);
    final nonce = encryptedPayload.sublist(21, 33);
    final macStart = encryptedPayload.length - 16;
    final cipherText = encryptedPayload.sublist(33, macStart);
    final macBytes = encryptedPayload.sublist(macStart);

    final keyBytes = await _deriveKey(
      secret: passphrase,
      salt: salt,
      iterations: _backupIterations,
    );

    final algorithm = AesGcm.with256bits();
    final secretKey = SecretKey(keyBytes);
    final clearBytes = await algorithm.decrypt(
      SecretBox(cipherText, nonce: nonce, mac: Mac(macBytes)),
      secretKey: secretKey,
    );
    return Uint8List.fromList(clearBytes);
  }

  Future<List<int>> _deriveKey({
    required String secret,
    required List<int> salt,
    required int iterations,
  }) async {
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: 256,
    );
    final secretKey = await pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(secret)),
      nonce: salt,
    );
    return secretKey.extractBytes();
  }

  bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}
