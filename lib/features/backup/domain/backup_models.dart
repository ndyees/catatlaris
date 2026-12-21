import 'package:catat_laris/core/constants/app_constants.dart';
import 'package:catat_laris/core/errors/app_exception.dart';

/// Kode error khusus saat file backup terenkripsi AES-256-GCM membutuhkan kata sandi.
const String backupPassphraseRequiredCode = 'BACKUP_PASSPHRASE_REQUIRED';

/// Helper pembuat exception saat file backup terenkripsi membutuhkan kata sandi.
BackupAppException backupPassphraseRequiredException() {
  return const BackupAppException(
    'File backup ini terenkripsi. Masukkan kata sandi untuk membukanya.',
    code: backupPassphraseRequiredCode,
  );
}

/// Manifest integritas di dalam arsip ZIP backup Catat Laris (`manifest.json`).
class BackupManifest {
  const BackupManifest({
    required this.formatVersion,
    required this.appName,
    required this.appVersion,
    required this.schemaVersion,
    required this.createdAtIso,
    required this.platform,
    required this.databaseEntry,
    required this.databaseSizeBytes,
    required this.photoCount,
    required this.fileChecksums,
  });

  final int formatVersion;
  final String appName;
  final String appVersion;
  final int schemaVersion;
  final String createdAtIso;
  final String platform;
  final String databaseEntry;
  final int databaseSizeBytes;
  final int photoCount;
  final Map<String, String> fileChecksums;

  DateTime? get createdAt => DateTime.tryParse(createdAtIso);

  bool get isSchemaCompatible =>
      schemaVersion > 0 && schemaVersion <= AppConstants.databaseSchemaVersion;

  Map<String, dynamic> toJson() {
    return {
      'formatVersion': formatVersion,
      'appName': appName,
      'appVersion': appVersion,
      'schemaVersion': schemaVersion,
      'createdAtIso': createdAtIso,
      'platform': platform,
      'databaseEntry': databaseEntry,
      'databaseSizeBytes': databaseSizeBytes,
      'photoCount': photoCount,
      'fileChecksums': fileChecksums,
    };
  }

  factory BackupManifest.fromJson(Map<String, dynamic> json) {
    final rawChecksums = json['fileChecksums'];
    if (rawChecksums is! Map) {
      throw const ValidationException(
        'Manifest backup tidak memiliki daftar checksum file.',
      );
    }
    final checksums = <String, String>{};
    for (final entry in rawChecksums.entries) {
      checksums[entry.key.toString()] = entry.value.toString();
    }

    final formatVersion = (json['formatVersion'] as num?)?.toInt() ?? 0;
    final schemaVersion = (json['schemaVersion'] as num?)?.toInt() ?? 0;
    final databaseEntry = json['databaseEntry']?.toString() ?? '';
    if (formatVersion <= 0 || schemaVersion <= 0 || databaseEntry.isEmpty) {
      throw const ValidationException(
        'Struktur manifest.json pada file backup tidak valid.',
      );
    }

    return BackupManifest(
      formatVersion: formatVersion,
      appName: json['appName']?.toString() ?? AppConstants.appName,
      appVersion: json['appVersion']?.toString() ?? 'unknown',
      schemaVersion: schemaVersion,
      createdAtIso: json['createdAtIso']?.toString() ?? '',
      platform: json['platform']?.toString() ?? 'unknown',
      databaseEntry: databaseEntry,
      databaseSizeBytes: (json['databaseSizeBytes'] as num?)?.toInt() ?? 0,
      photoCount: (json['photoCount'] as num?)?.toInt() ?? 0,
      fileChecksums: checksums,
    );
  }
}

/// Hasil inspeksi & verifikasi integritas file backup sebelum restore atau setelah tulis.
class BackupVerificationResult {
  const BackupVerificationResult({
    required this.filePath,
    required this.fileName,
    required this.fileSizeBytes,
    required this.isEncrypted,
    required this.archiveChecksumSha256,
    required this.manifest,
    required this.verifiedEntryCount,
  });

  final String filePath;
  final String fileName;
  final int fileSizeBytes;
  final bool isEncrypted;
  final String archiveChecksumSha256;
  final BackupManifest manifest;
  final int verifiedEntryCount;

  bool get isSchemaCompatible => manifest.isSchemaCompatible;
}

/// Hasil akhir eksekusi pembuatan backup yang sudah diverifikasi di disk.
class BackupExecutionResult {
  const BackupExecutionResult({
    required this.filePath,
    required this.fileName,
    required this.fileSizeBytes,
    required this.isEncrypted,
    required this.archiveChecksumSha256,
    required this.photoCount,
    required this.schemaVersion,
    required this.verified,
    required this.createdAt,
  });

  final String filePath;
  final String fileName;
  final int fileSizeBytes;
  final bool isEncrypted;
  final String archiveChecksumSha256;
  final int photoCount;
  final int schemaVersion;
  final bool verified;
  final DateTime createdAt;
}

/// Pengaturan backup otomatis saat aplikasi aktif (PRD §8).
class AutoBackupSettings {
  const AutoBackupSettings({
    required this.enabled,
    required this.intervalDays,
    required this.retentionCount,
    this.lastAutoBackupAt,
  });

  final bool enabled;
  final int intervalDays;
  final int retentionCount;
  final DateTime? lastAutoBackupAt;

  bool isDue({DateTime? now}) {
    if (!enabled) return false;
    final current = now ?? DateTime.now();
    if (lastAutoBackupAt == null) return true;
    return current.difference(lastAutoBackupAt!).inHours >= intervalDays * 24;
  }

  AutoBackupSettings copyWith({
    bool? enabled,
    int? intervalDays,
    int? retentionCount,
    DateTime? lastAutoBackupAt,
  }) {
    return AutoBackupSettings(
      enabled: enabled ?? this.enabled,
      intervalDays: intervalDays ?? this.intervalDays,
      retentionCount: retentionCount ?? this.retentionCount,
      lastAutoBackupAt: lastAutoBackupAt ?? this.lastAutoBackupAt,
    );
  }
}
