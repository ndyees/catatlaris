import 'package:catat_laris/core/constants/app_constants.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/core/logging/app_logger.dart';
import 'package:catat_laris/core/security/crypto_service.dart';
import 'package:catat_laris/core/security/secure_storage_service.dart';
import 'package:catat_laris/core/utils/validators.dart';
import 'package:catat_laris/features/authentication/domain/auth_state.dart';
import 'package:catat_laris/features/authentication/domain/pin_repository.dart';

/// Implementasi keamanan PIN berbasis PBKDF2-HMAC-SHA256 dan FlutterSecureStorage.
/// PIN, salt, dan hash recovery key TIDAK PERNAH disimpan ke SQLite maupun backup.
class PinRepositoryImpl implements PinRepository {
  PinRepositoryImpl({
    required this.secureStorage,
    required CryptoService cryptoService,
    required this.database,
    DateTime Function()? clock,
  })  : _crypto = cryptoService,
        _clock = clock ?? DateTime.now;

  final SecureStorageService secureStorage;
  final CryptoService _crypto;
  final AppDatabase database;
  final DateTime Function() _clock;

  // Secure storage keys (terpisah total dari SQLite)
  static const String _kPinHash = 'cl_sec_pin_hash';
  static const String _kPinSalt = 'cl_sec_pin_salt';
  static const String _kPinIterations = 'cl_sec_pin_iter';
  static const String _kRecoveryHash = 'cl_sec_recovery_hash';
  static const String _kRecoverySalt = 'cl_sec_recovery_salt';
  static const String _kRecoveryIterations = 'cl_sec_recovery_iter';
  static const String _kFailedAttempts = 'cl_sec_failed_attempts';
  static const String _kLockoutUntilMs = 'cl_sec_lockout_until_ms';

  @override
  Future<bool> isPinConfigured() async {
    final hash = await secureStorage.read(_kPinHash);
    final salt = await secureStorage.read(_kPinSalt);
    return hash != null && hash.isNotEmpty && salt != null && salt.isNotEmpty;
  }

  @override
  Future<int> getAutoLockMinutes() async {
    final raw = await database.getSetting(AppSettingKeys.autoLockMinutes);
    return int.tryParse(raw ?? '') ?? 5;
  }

  @override
  Future<void> setAutoLockMinutes(int minutes) async {
    if (minutes < 0 || minutes > 120) {
      throw const ValidationException(
        'Durasi auto-lock harus antara 0 hingga 120 menit.',
      );
    }
    await database.upsertSetting(
      AppSettingKeys.autoLockMinutes,
      minutes.toString(),
    );
  }

  @override
  Future<int> getFailedAttempts() async {
    final raw = await secureStorage.read(_kFailedAttempts);
    return int.tryParse(raw ?? '') ?? 0;
  }

  @override
  Future<DateTime?> getLockoutUntil() async {
    final raw = await secureStorage.read(_kLockoutUntilMs);
    final ms = int.tryParse(raw ?? '');
    if (ms == null) return null;
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    if (!_clock().isBefore(dt)) return null;
    return dt;
  }

  @override
  Future<String> setupPin(String pin) async {
    _validatePinOrThrow(pin);
    final recoveryKey = _crypto.generateRecoveryKey();
    await _storePinHash(pin);
    await _storeRecoveryHash(recoveryKey);
    await _resetLockoutState();
    await database.upsertSetting(AppSettingKeys.pinEnabled, 'true');
    AppLogger.info('Keamanan PIN berhasil diaktifkan', tag: 'Auth');
    return recoveryKey;
  }

  @override
  Future<PinVerificationResult> verifyPin(String pin) async {
    final lockoutUntil = await getLockoutUntil();
    if (lockoutUntil != null && _clock().isBefore(lockoutUntil)) {
      final remaining = lockoutUntil.difference(_clock());
      final failed = await getFailedAttempts();
      return PinVerificationResult(
        isValid: false,
        failedAttempts: failed,
        lockoutUntil: lockoutUntil,
        message:
            'Terlalu banyak percobaan salah. Coba lagi dalam ${remaining.inSeconds + 1} detik.',
      );
    }

    final hash = await secureStorage.read(_kPinHash);
    final salt = await secureStorage.read(_kPinSalt);
    final iterRaw = await secureStorage.read(_kPinIterations);
    if (hash == null || salt == null) {
      throw const AuthAppException('PIN belum diatur pada perangkat ini.');
    }

    final iterations =
        int.tryParse(iterRaw ?? '') ?? AppConstants.pbkdf2PinIterations;
    final isValid = await _crypto.verifySecret(
      secret: pin,
      expectedHashBase64: hash,
      saltBase64: salt,
      iterations: iterations,
    );

    if (isValid) {
      await _resetLockoutState();
      AppLogger.info('Verifikasi PIN berhasil', tag: 'Auth');
      return const PinVerificationResult(isValid: true, failedAttempts: 0);
    }

    final nextFailed = (await getFailedAttempts()) + 1;
    await secureStorage.write(
      key: _kFailedAttempts,
      value: nextFailed.toString(),
    );

    final lockoutDuration = _computeLockoutDuration(nextFailed);
    DateTime? nextLockoutUntil;
    String message;

    if (lockoutDuration != null) {
      nextLockoutUntil = _clock().add(lockoutDuration);
      await secureStorage.write(
        key: _kLockoutUntilMs,
        value: nextLockoutUntil.millisecondsSinceEpoch.toString(),
      );
      final seconds = lockoutDuration.inSeconds;
      final label =
          seconds >= 60 ? '${lockoutDuration.inMinutes} menit' : '$seconds detik';
      message =
          'PIN salah ($nextFailed kali). Coba kembali dalam $label atau gunakan Kode Pemulihan.';
    } else {
      final remainingBeforeLock =
          AppConstants.maxAttemptsBeforeShortLock - nextFailed;
      message =
          'PIN salah. Sisa $remainingBeforeLock percobaan sebelum jeda pengamanan.';
    }

    AppLogger.warning(
      'Verifikasi PIN gagal',
      tag: 'Auth',
      data: {'failedAttempts': nextFailed},
    );

    return PinVerificationResult(
      isValid: false,
      failedAttempts: nextFailed,
      lockoutUntil: nextLockoutUntil,
      message: message,
    );
  }

  @override
  Future<void> changePin({
    required String currentPin,
    required String newPin,
  }) async {
    _validatePinOrThrow(newPin);
    final verification = await verifyPin(currentPin);
    if (!verification.isValid) {
      throw AuthAppException(
        verification.message ?? 'PIN saat ini tidak sesuai.',
        lockoutRemaining: verification.lockoutUntil?.difference(_clock()),
      );
    }
    if (currentPin == newPin) {
      throw const ValidationException(
        'PIN baru tidak boleh sama dengan PIN saat ini.',
      );
    }
    await _storePinHash(newPin);
    await _resetLockoutState();
    AppLogger.info('PIN aplikasi berhasil diperbarui', tag: 'Auth');
  }

  @override
  Future<void> disablePin(String currentPin) async {
    final verification = await verifyPin(currentPin);
    if (!verification.isValid) {
      throw AuthAppException(
        verification.message ?? 'PIN saat ini tidak sesuai.',
        lockoutRemaining: verification.lockoutUntil?.difference(_clock()),
      );
    }
    await secureStorage.delete(_kPinHash);
    await secureStorage.delete(_kPinSalt);
    await secureStorage.delete(_kPinIterations);
    await secureStorage.delete(_kRecoveryHash);
    await secureStorage.delete(_kRecoverySalt);
    await secureStorage.delete(_kRecoveryIterations);
    await _resetLockoutState();
    await database.upsertSetting(AppSettingKeys.pinEnabled, 'false');
    AppLogger.info('Keamanan PIN dinonaktifkan', tag: 'Auth');
  }

  @override
  Future<String> recoverAndResetPin({
    required String recoveryKey,
    required String newPin,
  }) async {
    _validatePinOrThrow(newPin);
    final normalized = _crypto.normalizeRecoveryKey(recoveryKey);
    if (normalized.length != 16) {
      throw const ValidationException(
        'Kode Pemulihan harus terdiri dari 16 karakter.',
      );
    }

    final expectedHash = await secureStorage.read(_kRecoveryHash);
    final salt = await secureStorage.read(_kRecoverySalt);
    final iterRaw = await secureStorage.read(_kRecoveryIterations);
    if (expectedHash == null || salt == null) {
      throw const AuthAppException(
        'Kode Pemulihan tidak tersedia pada perangkat ini.',
      );
    }

    final isValid = await _crypto.verifySecret(
      secret: normalized,
      expectedHashBase64: expectedHash,
      saltBase64: salt,
      iterations: int.tryParse(iterRaw ?? '') ?? AppConstants.pbkdf2PinIterations,
    );
    if (!isValid) {
      throw const AuthAppException('Kode Pemulihan tidak valid.');
    }

    final newRecoveryKey = _crypto.generateRecoveryKey();
    await _storePinHash(newPin);
    await _storeRecoveryHash(newRecoveryKey);
    await _resetLockoutState();
    AppLogger.info(
      'PIN berhasil dipulihkan menggunakan Kode Pemulihan',
      tag: 'Auth',
    );
    return newRecoveryKey;
  }

  @override
  Future<String> regenerateRecoveryKey(String currentPin) async {
    final verification = await verifyPin(currentPin);
    if (!verification.isValid) {
      throw AuthAppException(
        verification.message ?? 'PIN saat ini tidak sesuai.',
      );
    }
    final newRecoveryKey = _crypto.generateRecoveryKey();
    await _storeRecoveryHash(newRecoveryKey);
    AppLogger.info('Kode Pemulihan baru telah dibuat', tag: 'Auth');
    return newRecoveryKey;
  }

  Future<void> _storePinHash(String pin) async {
    final hashed = await _crypto.hashSecret(pin);
    await secureStorage.write(key: _kPinHash, value: hashed.hashBase64);
    await secureStorage.write(key: _kPinSalt, value: hashed.saltBase64);
    await secureStorage.write(
      key: _kPinIterations,
      value: hashed.iterations.toString(),
    );
  }

  Future<void> _storeRecoveryHash(String recoveryKey) async {
    final normalized = _crypto.normalizeRecoveryKey(recoveryKey);
    final hashed = await _crypto.hashSecret(normalized);
    await secureStorage.write(key: _kRecoveryHash, value: hashed.hashBase64);
    await secureStorage.write(key: _kRecoverySalt, value: hashed.saltBase64);
    await secureStorage.write(
      key: _kRecoveryIterations,
      value: hashed.iterations.toString(),
    );
  }

  Future<void> _resetLockoutState() async {
    await secureStorage.delete(_kFailedAttempts);
    await secureStorage.delete(_kLockoutUntilMs);
  }

  void _validatePinOrThrow(String pin) {
    final error = AppValidators.pin(pin);
    if (error != null) {
      throw ValidationException(error);
    }
  }

  Duration? _computeLockoutDuration(int failedAttempts) {
    if (failedAttempts >= AppConstants.maxAttemptsBeforeLongLock) {
      return const Duration(minutes: 5);
    }
    if (failedAttempts >= AppConstants.maxAttemptsBeforeMediumLock) {
      return const Duration(minutes: 2);
    }
    if (failedAttempts >= AppConstants.maxAttemptsBeforeShortLock) {
      return const Duration(seconds: 30);
    }
    return null;
  }
}
