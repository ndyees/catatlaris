/// Representasi immutable state keamanan PIN & sesi aplikasi Catat Laris.
class AuthState {
  const AuthState({
    this.isInitialized = false,
    this.isPinEnabled = false,
    this.isLocked = false,
    this.autoLockMinutes = 5,
    this.failedAttempts = 0,
    this.lockoutUntil,
  });

  final bool isInitialized;
  final bool isPinEnabled;
  final bool isLocked;

  /// `0` berarti auto-lock nonaktif; nilai positif dalam menit (1, 5, 15, 30).
  final int autoLockMinutes;
  final int failedAttempts;
  final DateTime? lockoutUntil;

  bool get isLockedOut {
    if (lockoutUntil == null) return false;
    return DateTime.now().isBefore(lockoutUntil!);
  }

  Duration get remainingLockout {
    if (lockoutUntil == null) return Duration.zero;
    final diff = lockoutUntil!.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  AuthState copyWith({
    bool? isInitialized,
    bool? isPinEnabled,
    bool? isLocked,
    int? autoLockMinutes,
    int? failedAttempts,
    DateTime? lockoutUntil,
    bool clearLockout = false,
  }) {
    return AuthState(
      isInitialized: isInitialized ?? this.isInitialized,
      isPinEnabled: isPinEnabled ?? this.isPinEnabled,
      isLocked: isLocked ?? this.isLocked,
      autoLockMinutes: autoLockMinutes ?? this.autoLockMinutes,
      failedAttempts: failedAttempts ?? this.failedAttempts,
      lockoutUntil: clearLockout ? null : (lockoutUntil ?? this.lockoutUntil),
    );
  }
}

/// Hasil verifikasi PIN dengan info sisa percobaan / lockout.
class PinVerificationResult {
  const PinVerificationResult({
    required this.isValid,
    required this.failedAttempts,
    this.lockoutUntil,
    this.message,
  });

  final bool isValid;
  final int failedAttempts;
  final DateTime? lockoutUntil;
  final String? message;
}
