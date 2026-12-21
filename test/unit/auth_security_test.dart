import 'dart:convert';
import 'dart:typed_data';

import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/core/security/crypto_service.dart';
import 'package:catat_laris/core/security/secure_storage_service.dart';
import 'package:catat_laris/features/authentication/data/pin_repository_impl.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CryptoService', () {
    // Iterasi rendah khusus unit test agar cepat; produksi memakai 120.000/150.000.
    final crypto = CryptoService(pinIterations: 1000, backupIterations: 1000);

    test('hashes and verifies secrets with unique random salts', () async {
      final h1 = await crypto.hashSecret('123456');
      final h2 = await crypto.hashSecret('123456');

      expect(h1.saltBase64, isNot(equals(h2.saltBase64)));
      expect(h1.hashBase64, isNot(equals(h2.hashBase64)));
      expect(h1.hashBase64, isNot(contains('123456')));

      final ok = await crypto.verifySecret(
        secret: '123456',
        expectedHashBase64: h1.hashBase64,
        saltBase64: h1.saltBase64,
        iterations: h1.iterations,
      );
      final wrong = await crypto.verifySecret(
        secret: '654321',
        expectedHashBase64: h1.hashBase64,
        saltBase64: h1.saltBase64,
        iterations: h1.iterations,
      );

      expect(ok, isTrue);
      expect(wrong, isFalse);
    });

    test('encrypts and decrypts AES-256-GCM payloads and rejects wrong passphrase', () async {
      final plain = Uint8List.fromList(utf8.encode('Catat Laris Backup Payload'));
      final encrypted = await crypto.encryptAes256Gcm(
        plaintext: plain,
        passphrase: 'StrongBackupPassword!',
      );

      expect(encrypted, isNot(equals(plain)));

      final decrypted = await crypto.decryptAes256Gcm(
        encryptedPayload: encrypted,
        passphrase: 'StrongBackupPassword!',
      );
      expect(utf8.decode(decrypted), 'Catat Laris Backup Payload');

      await expectLater(
        () => crypto.decryptAes256Gcm(
          encryptedPayload: encrypted,
          passphrase: 'WrongPassword',
        ),
        throwsA(anything),
      );
    });

    test('generates formatted 16-char recovery keys and normalizes input', () {
      final key = crypto.generateRecoveryKey();
      expect(RegExp(r'^[A-Z2-9]{4}-[A-Z2-9]{4}-[A-Z2-9]{4}-[A-Z2-9]{4}$').hasMatch(key), isTrue);
      expect(crypto.normalizeRecoveryKey(' ${key.toLowerCase()} ').length, 16);
    });
  });

  group('PinRepositoryImpl (PRD §5.1 & §15.1)', () {
    late AppDatabase db;
    late InMemorySecureStorageService secureStorage;
    late CryptoService crypto;
    late DateTime now;
    late PinRepositoryImpl repo;

    setUp(() {
      db = AppDatabase.forTesting();
      secureStorage = InMemorySecureStorageService();
      crypto = CryptoService(pinIterations: 1000, backupIterations: 1000);
      now = DateTime(2026, 12, 21, 9, 0);
      repo = PinRepositoryImpl(
        secureStorage: secureStorage,
        cryptoService: crypto,
        database: db,
        clock: () => now,
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('sets up PIN without storing plaintext in SQLite or SecureStorage', () async {
      expect(await repo.isPinConfigured(), isFalse);

      final recoveryKey = await repo.setupPin('246810');
      expect(recoveryKey.replaceAll('-', '').length, 16);
      expect(await repo.isPinConfigured(), isTrue);

      // Pastikan SQLite tidak menyimpan PIN plain text maupun hash PIN
      final sqlSettings = await db.select(db.appSettings).get();
      for (final row in sqlSettings) {
        expect(row.settingValue, isNot(contains('246810')));
        expect(row.settingKey.toLowerCase(), isNot(contains('hash')));
        expect(row.settingKey.toLowerCase(), isNot(contains('salt')));
      }

      final ok = await repo.verifyPin('246810');
      expect(ok.isValid, isTrue);
    });

    test('enforces progressive rate-limit lockout after 5 failed attempts', () async {
      await repo.setupPin('112233');

      for (var i = 1; i <= 4; i++) {
        final res = await repo.verifyPin('999999');
        expect(res.isValid, isFalse);
        expect(res.failedAttempts, i);
        expect(res.lockoutUntil, isNull);
      }

      // Percobaan ke-5 memicu lockout 30 detik
      final fifth = await repo.verifyPin('999999');
      expect(fifth.isValid, isFalse);
      expect(fifth.failedAttempts, 5);
      expect(fifth.lockoutUntil, now.add(const Duration(seconds: 30)));

      // Bahkan PIN benar ditolak selama periode lockout aktif
      final duringLock = await repo.verifyPin('112233');
      expect(duringLock.isValid, isFalse);
      expect(duringLock.lockoutUntil, isNotNull);

      // Setelah 31 detik berlalu, PIN benar diterima & counter ter-reset
      now = now.add(const Duration(seconds: 31));
      final afterLock = await repo.verifyPin('112233');
      expect(afterLock.isValid, isTrue);
      expect(await repo.getFailedAttempts(), 0);
    });

    test('requires old PIN to change or disable PIN', () async {
      await repo.setupPin('123456');

      await expectLater(
        () => repo.changePin(currentPin: '000000', newPin: '654321'),
        throwsA(isA<AuthAppException>()),
      );

      await repo.changePin(currentPin: '123456', newPin: '654321');
      expect((await repo.verifyPin('123456')).isValid, isFalse);
      expect((await repo.verifyPin('654321')).isValid, isTrue);

      await expectLater(
        () => repo.disablePin('123456'),
        throwsA(isA<AuthAppException>()),
      );
      await repo.disablePin('654321');
      expect(await repo.isPinConfigured(), isFalse);
    });

    test('recovers forgotten PIN offline with Recovery Key and rotates key', () async {
      final firstRecovery = await repo.setupPin('123456');

      await expectLater(
        () => repo.recoverAndResetPin(
          recoveryKey: 'AAAA-BBBB-CCCC-DDDD',
          newPin: '987654',
        ),
        throwsA(isA<AuthAppException>()),
      );

      final secondRecovery = await repo.recoverAndResetPin(
        recoveryKey: firstRecovery.toLowerCase().replaceAll('-', ' '),
        newPin: '987654',
      );
      expect(secondRecovery, isNot(equals(firstRecovery)));
      expect((await repo.verifyPin('987654')).isValid, isTrue);

      // Kode pemulihan lama tidak berlaku lagi setelah rotasi
      await expectLater(
        () => repo.recoverAndResetPin(
          recoveryKey: firstRecovery,
          newPin: '111111',
        ),
        throwsA(isA<AuthAppException>()),
      );
    });
  });
}
