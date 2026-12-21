/// Konstanta global aplikasi Catat Laris.
abstract final class AppConstants {
  static const String appName = 'Catat Laris';
  static const String appTagline =
      'Catat Penjualan, Pantau Keuntungan, Kembangkan Usaha.';
  static const String appVersion = '1.0.0';

  // Database
  static const String databaseFileName = 'catat_laris.sqlite';
  static const int databaseSchemaVersion = 1;
  static const String photosDirectoryName = 'photos';
  static const String backupsDirectoryName = 'backups';
  static const String exportsDirectoryName = 'exports';

  // Security (PIN)
  static const int pinLength = 6;
  static const int pbkdf2PinIterations = 120000;
  static const int pbkdf2BackupIterations = 150000;
  static const int maxAttemptsBeforeShortLock = 5;
  static const int maxAttemptsBeforeMediumLock = 8;
  static const int maxAttemptsBeforeLongLock = 10;

  // Backup format
  static const String backupFileExtension = '.clbackup';
  static const String encryptedBackupExtension = '.clbackup.enc';
  static const int defaultAutoBackupRetention = 5;

  // Supabase (online-only untuk modul Kritik & Saran; jangan hardcode secret)
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
  );
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );

  static bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}

/// Kunci pengaturan non-sensitif pada tabel `app_settings`.
/// Catatan: PIN, salt, dan recovery key TIDAK BOLEH disimpan di sini.
abstract final class AppSettingKeys {
  static const String themeMode = 'theme_mode';
  static const String pinEnabled = 'pin_enabled';
  static const String autoLockMinutes = 'auto_lock_minutes';
  static const String hideFinancialAmounts = 'hide_financial_amounts';
  static const String autoBackupEnabled = 'auto_backup_enabled';
  static const String autoBackupIntervalDays = 'auto_backup_interval_days';
  static const String lastAutoBackupAt = 'last_auto_backup_at';
  static const String onboardingCompleted = 'onboarding_completed';
}
