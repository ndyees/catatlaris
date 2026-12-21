import 'dart:async';

import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/core/logging/app_logger.dart';
import 'package:catat_laris/core/security/secure_storage_service.dart';
import 'package:catat_laris/features/authentication/data/pin_repository_impl.dart';
import 'package:catat_laris/features/authentication/domain/auth_state.dart';
import 'package:catat_laris/features/authentication/domain/pin_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final pinRepositoryProvider = Provider<PinRepository>((ref) {
  return PinRepositoryImpl(
    secureStorage: ref.watch(secureStorageServiceProvider),
    cryptoService: ref.watch(cryptoServiceProvider),
    database: ref.watch(appDatabaseProvider),
  );
});

final authControllerProvider =
    NotifierProvider<AuthController, AuthState>(AuthController.new);

/// Controller sesi keamanan PIN, rate limiting, dan timer auto-lock.
class AuthController extends Notifier<AuthState> {
  Timer? _inactivityTimer;
  bool _initializing = false;

  @override
  AuthState build() {
    ref.onDispose(_cancelInactivityTimer);
    return const AuthState();
  }

  PinRepository get _repo => ref.read(pinRepositoryProvider);

  /// Memuat status PIN & pengaturan auto-lock dari penyimpanan aman saat app dibuka.
  Future<void> initialize() async {
    if (state.isInitialized || _initializing) return;
    _initializing = true;
    try {
      final isConfigured = await _repo.isPinConfigured();
      final autoLockMinutes = await _repo.getAutoLockMinutes();
      final failedAttempts = await _repo.getFailedAttempts();
      final lockoutUntil = await _repo.getLockoutUntil();

      state = AuthState(
        isInitialized: true,
        isPinEnabled: isConfigured,
        isLocked: isConfigured,
        autoLockMinutes: autoLockMinutes,
        failedAttempts: failedAttempts,
        lockoutUntil: lockoutUntil,
      );
      _syncInactivityTimer();
    } catch (e, st) {
      AppLogger.error(
        'Gagal memuat status keamanan PIN',
        tag: 'Auth',
        error: e,
        stackTrace: st,
      );
      state = state.copyWith(isInitialized: true);
    } finally {
      _initializing = false;
    }
  }

  /// Mengaktifkan PIN baru dan mengembalikan Kode Pemulihan 16 karakter satu kali tampil.
  Future<String> setupPin(String pin) async {
    final recoveryKey = await _repo.setupPin(pin);
    state = state.copyWith(
      isInitialized: true,
      isPinEnabled: true,
      isLocked: false,
      failedAttempts: 0,
      clearLockout: true,
    );
    _syncInactivityTimer();
    return recoveryKey;
  }

  /// Memverifikasi PIN pada LockScreen; membuka kunci jika benar.
  Future<PinVerificationResult> verifyAndUnlock(String pin) async {
    final result = await _repo.verifyPin(pin);
    if (result.isValid) {
      state = state.copyWith(
        isLocked: false,
        failedAttempts: 0,
        clearLockout: true,
      );
      _syncInactivityTimer();
    } else {
      state = state.copyWith(
        failedAttempts: result.failedAttempts,
        lockoutUntil: result.lockoutUntil,
      );
    }
    return result;
  }

  /// Mengganti PIN setelah verifikasi PIN lama.
  Future<void> changePin({
    required String currentPin,
    required String newPin,
  }) async {
    await _repo.changePin(currentPin: currentPin, newPin: newPin);
    state = state.copyWith(failedAttempts: 0, clearLockout: true);
  }

  /// Menonaktifkan PIN setelah verifikasi PIN aktif.
  Future<void> disablePin(String currentPin) async {
    await _repo.disablePin(currentPin);
    _cancelInactivityTimer();
    state = state.copyWith(
      isPinEnabled: false,
      isLocked: false,
      failedAttempts: 0,
      clearLockout: true,
    );
  }

  /// Memulihkan akses menggunakan Kode Pemulihan offline dan mengganti PIN.
  Future<String> recoverAndResetPin({
    required String recoveryKey,
    required String newPin,
  }) async {
    final nextRecoveryKey = await _repo.recoverAndResetPin(
      recoveryKey: recoveryKey,
      newPin: newPin,
    );
    state = state.copyWith(
      isPinEnabled: true,
      isLocked: false,
      failedAttempts: 0,
      clearLockout: true,
    );
    _syncInactivityTimer();
    return nextRecoveryKey;
  }

  /// Menghasilkan Kode Pemulihan baru setelah verifikasi PIN aktif.
  Future<String> regenerateRecoveryKey(String currentPin) {
    return _repo.regenerateRecoveryKey(currentPin);
  }

  /// Mengatur durasi auto-lock dalam menit (`0` = nonaktif).
  Future<void> setAutoLockMinutes(int minutes) async {
    await _repo.setAutoLockMinutes(minutes);
    state = state.copyWith(autoLockMinutes: minutes);
    _syncInactivityTimer();
  }

  /// Mengunci aplikasi secara manual (hanya berlaku bila PIN aktif).
  void lockNow() {
    if (!state.isPinEnabled) return;
    _cancelInactivityTimer();
    state = state.copyWith(isLocked: true);
  }

  /// Dipanggil saat pengguna berinteraksi untuk mereset timer auto-lock.
  void recordUserActivity() {
    if (!state.isPinEnabled || state.isLocked || state.autoLockMinutes <= 0) {
      return;
    }
    _syncInactivityTimer();
  }

  /// Dipanggil saat aplikasi kembali aktif dari background.
  void onAppResumedAfter(Duration elapsed) {
    if (!state.isPinEnabled || state.isLocked || state.autoLockMinutes <= 0) {
      return;
    }
    if (elapsed >= Duration(minutes: state.autoLockMinutes)) {
      lockNow();
    } else {
      _syncInactivityTimer();
    }
  }

  void _syncInactivityTimer() {
    _cancelInactivityTimer();
    if (!state.isPinEnabled || state.isLocked || state.autoLockMinutes <= 0) {
      return;
    }
    _inactivityTimer = Timer(
      Duration(minutes: state.autoLockMinutes),
      lockNow,
    );
  }

  void _cancelInactivityTimer() {
    _inactivityTimer?.cancel();
    _inactivityTimer = null;
  }
}
