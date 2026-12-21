import 'package:catat_laris/features/authentication/domain/auth_state.dart';

/// Kontrak domain untuk autentikasi PIN, lockout, auto-lock, dan pemulihan offline.
abstract interface class PinRepository {
  Future<bool> isPinConfigured();
  Future<int> getAutoLockMinutes();
  Future<void> setAutoLockMinutes(int minutes);
  Future<int> getFailedAttempts();
  Future<DateTime?> getLockoutUntil();

  /// Mengaktifkan PIN baru dan mengembalikan Kode Pemulihan 16 karakter satu kali tampil.
  Future<String> setupPin(String pin);

  /// Memverifikasi PIN dengan pencatatan percobaan gagal & lockout progresif.
  Future<PinVerificationResult> verifyPin(String pin);

  /// Mengganti PIN setelah memverifikasi PIN lama (PRD §5.1 Aturan 4).
  Future<void> changePin({
    required String currentPin,
    required String newPin,
  });

  /// Menonaktifkan keamanan PIN setelah memverifikasi PIN saat ini.
  Future<void> disablePin(String currentPin);

  /// Memulihkan akses lupa PIN memakai Kode Pemulihan dan menetapkan PIN baru,
  /// mengembalikan Kode Pemulihan baru untuk disimpan pengguna.
  Future<String> recoverAndResetPin({
    required String recoveryKey,
    required String newPin,
  });

  /// Menghasilkan Kode Pemulihan baru setelah verifikasi PIN aktif.
  Future<String> regenerateRecoveryKey(String currentPin);
}
