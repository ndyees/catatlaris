import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:catat_laris/core/constants/app_constants.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/database_connection.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/core/logging/app_logger.dart';
import 'package:catat_laris/core/security/crypto_service.dart';
import 'package:catat_laris/core/security/secure_storage_service.dart';
import 'package:catat_laris/core/services/file_storage_service.dart';
import 'package:catat_laris/core/utils/id_generator.dart';
import 'package:catat_laris/features/backup/domain/backup_models.dart';
import 'package:cryptography/cryptography.dart' show SecretBoxAuthenticationError;
import 'package:drift/drift.dart';
import 'package:drift/native.dart' show NativeDatabase;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sqlite3_pkg;

/// Layanan Backup & Restore lokal (PRD v1.1 §8).
///
/// Menjamin:
/// - Snapshot database SQLite bersih (`VACUUM INTO`) + folder `photos/` + preferensi non-sensitif.
/// - **PIN, salt, hash, dan recovery key TIDAK PERNAH dimasukkan ke arsip backup.**
/// - Checksum SHA-256 untuk setiap file dalam `manifest.json` + checksum arsip keseluruhan.
/// - Opsi enkripsi AES-256-GCM (format `CLBK` + PBKDF2-HMAC-SHA256).
/// - Verifikasi ulang file hasil tulis di disk sebelum mengklaim backup berhasil.
/// - Restore atomik dengan mekanisme `.rollback` jika terjadi kegagalan.
class BackupService {
  BackupService({
    required this.dbGetter,
    required this.fileStorage,
    required this.crypto,
    Future<File> Function()? databaseFileResolver,
    this.closeCurrentDatabase,
    this.reloadDatabaseProviders,
  }) : _databaseFileResolver = databaseFileResolver ?? resolveDatabaseFile;

  final AppDatabase Function() dbGetter;
  final FileStorageService fileStorage;
  final CryptoService crypto;
  final Future<File> Function() _databaseFileResolver;
  final Future<void> Function()? closeCurrentDatabase;
  final void Function()? reloadDatabaseProviders;

  static const int _manifestFormatVersion = 1;
  static const String _databaseEntryPath =
      'database/${AppConstants.databaseFileName}';
  static const String _preferencesEntryPath = 'config/preferences.json';
  static const String _manifestEntryPath = 'manifest.json';

  /// Daftar key `app_settings` non-sensitif yang boleh ikut dibackup.
  /// PIN, salt, recovery key, dan kunci autentikasi dilarang keras masuk daftar ini.
  static const Set<String> _exportableSettingKeys = {
    AppSettingKeys.themeMode,
    AppSettingKeys.hideFinancialAmounts,
    AppSettingKeys.autoBackupEnabled,
    AppSettingKeys.autoBackupIntervalDays,
    AppSettingKeys.onboardingCompleted,
  };

  /// Mendeteksi apakah raw bytes memiliki header enkripsi Catat Laris (`CLBK`).
  static bool isEncryptedBytes(Uint8List bytes) {
    return bytes.length >= 4 &&
        bytes[0] == 0x43 &&
        bytes[1] == 0x4C &&
        bytes[2] == 0x42 &&
        bytes[3] == 0x4B;
  }

  /// Mendeteksi apakah raw bytes adalah arsip ZIP standar (`PK`).
  static bool isZipBytes(Uint8List bytes) {
    return bytes.length >= 2 && bytes[0] == 0x50 && bytes[1] == 0x4B;
  }

  /// Memeriksa cepat apakah file backup terenkripsi AES-256-GCM.
  Future<bool> isEncryptedFile(File file) async {
    if (!file.existsSync()) {
      throw const NotFoundException('File backup tidak ditemukan.');
    }
    final raf = await file.open();
    try {
      final header = await raf.read(4);
      return isEncryptedBytes(Uint8List.fromList(header));
    } finally {
      await raf.close();
    }
  }

  /// Membuat file backup lokal ZIP (atau `.clbackup.enc` jika dienkripsi AES-256-GCM)
  /// dan memverifikasi hasil tulisnya di disk sebelum menyatakan berhasil.
  Future<BackupExecutionResult> createBackup({
    String backupType = 'manual', // manual, auto, pre_restore
    String? customDirectoryPath,
    bool encrypt = false,
    String? passphrase,
  }) async {
    if (encrypt) {
      if (passphrase == null || passphrase.trim().length < 6) {
        throw const ValidationException(
          'Kata sandi enkripsi backup minimal 6 karakter.',
        );
      }
    }

    final db = dbGetter();
    final now = DateTime.now();
    final stamp = DateFormat('yyyyMMdd_HHmmss').format(now);
    final prefix = switch (backupType) {
      'auto' => 'catat_laris_auto',
      'pre_restore' => 'catat_laris_prerestore',
      _ => 'catat_laris_backup',
    };
    final ext = encrypt
        ? AppConstants.encryptedBackupExtension
        : AppConstants.backupFileExtension;
    final fileName = '${prefix}_$stamp$ext';

    final targetDir = customDirectoryPath != null &&
            customDirectoryPath.trim().isNotEmpty
        ? Directory(customDirectoryPath.trim())
        : await fileStorage.getBackupsDirectory();
    if (!targetDir.existsSync()) {
      await targetDir.create(recursive: true);
    }
    final finalPath = p.join(targetDir.path, fileName);
    final tempWorkDir =
        await Directory.systemTemp.createTemp('catat_laris_backup_work_');

    try {
      // 1. Export snapshot SQLite yang bersih & terbebas dari WAL parsial
      final stagedDbPath =
          p.join(tempWorkDir.path, AppConstants.databaseFileName);
      await db.exportCleanSnapshot(stagedDbPath);
      final stagedDbFile = File(stagedDbPath);
      if (!stagedDbFile.existsSync() || await stagedDbFile.length() == 0) {
        throw const BackupAppException(
          'Snapshot database kosong atau gagal dibuat.',
        );
      }

      // 2. Pastikan snapshot SQLite lolos PRAGMA integrity_check
      final snapshotOk = await _verifySqliteFileIntegrity(stagedDbFile);
      if (!snapshotOk) {
        throw const BackupAppException(
          'Snapshot database gagal pemeriksaan integritas SQLite.',
        );
      }

      final dbBytes = await stagedDbFile.readAsBytes();
      final archive = Archive();
      final checksums = <String, String>{};

      // Tambahkan file database
      archive.addFile(ArchiveFile(_databaseEntryPath, dbBytes.length, dbBytes));
      checksums[_databaseEntryPath] = crypto.sha256Hex(dbBytes);

      // 3. Tambahkan foto produk dari folder lokal photos/
      var photoCount = 0;
      final photosDir = await fileStorage.getPhotosDirectory();
      if (photosDir.existsSync()) {
        final entities = photosDir
            .listSync()
            .whereType<File>()
            .toList()
          ..sort((a, b) => p.basename(a.path).compareTo(p.basename(b.path)));
        for (final photoFile in entities) {
          final photoBytes = await photoFile.readAsBytes();
          final entryName =
              '${AppConstants.photosDirectoryName}/${p.basename(photoFile.path)}';
          archive.addFile(
            ArchiveFile(entryName, photoBytes.length, photoBytes),
          );
          checksums[entryName] = crypto.sha256Hex(photoBytes);
          photoCount++;
        }
      }

      // 4. Tambahkan preferensi non-sensitif (STRICTLY EXCLUDING PIN/SALT/RECOVERY)
      final safePreferences = <String, String>{};
      for (final key in _exportableSettingKeys) {
        final val = await db.getSetting(key);
        if (val != null) {
          safePreferences[key] = val;
        }
      }
      final prefBytes = Uint8List.fromList(
        utf8.encode(const JsonEncoder.withIndent('  ').convert(safePreferences)),
      );
      archive.addFile(
        ArchiveFile(_preferencesEntryPath, prefBytes.length, prefBytes),
      );
      checksums[_preferencesEntryPath] = crypto.sha256Hex(prefBytes);

      // 5. Bangun manifest.json dengan checksum SHA-256 setiap file
      final manifest = BackupManifest(
        formatVersion: _manifestFormatVersion,
        appName: AppConstants.appName,
        appVersion: AppConstants.appVersion,
        schemaVersion: db.schemaVersion,
        createdAtIso: now.toIso8601String(),
        platform: Platform.operatingSystem,
        databaseEntry: _databaseEntryPath,
        databaseSizeBytes: dbBytes.length,
        photoCount: photoCount,
        fileChecksums: checksums,
      );
      final manifestBytes = Uint8List.fromList(
        utf8.encode(
          const JsonEncoder.withIndent('  ').convert(manifest.toJson()),
        ),
      );
      archive.addFile(
        ArchiveFile(_manifestEntryPath, manifestBytes.length, manifestBytes),
      );

      // 6. Kompres ZIP
      final rawZip = ZipEncoder().encode(archive);
      if (rawZip == null || rawZip.isEmpty) {
        throw const BackupAppException('Gagal mengompres arsip ZIP backup.');
      }
      final zipBytes = Uint8List.fromList(rawZip);

      // 7. Enkripsi opsional AES-256-GCM
      final outputBytes = encrypt
          ? await crypto.encryptAes256Gcm(
              plaintext: zipBytes,
              passphrase: passphrase!,
            )
          : zipBytes;

      // 8. Tulis file secara atomik (.tmp -> rename)
      final tmpOutputFile = File('$finalPath.tmp');
      await tmpOutputFile.writeAsBytes(outputBytes, flush: true);
      final finalFile = File(finalPath);
      if (finalFile.existsSync()) {
        await finalFile.delete();
      }
      await tmpOutputFile.rename(finalPath);

      // 9. WAJIB VERIFIKASI ULANG FILE DI DISK SEBELUM MENGKLAIM BERHASIL (PRD §8)
      final verified = await inspectBackupFile(
        file: finalFile,
        passphrase: encrypt ? passphrase : null,
      );

      await db.operationsDao.insertBackupHistory(
        BackupHistoryCompanion.insert(
          id: IdGenerator.newId(),
          backupType: backupType,
          action: 'backup',
          fileName: fileName,
          filePath: finalPath,
          fileSizeBytes: Value(verified.fileSizeBytes),
          isEncrypted: Value(encrypt),
          checksumSha256: Value(verified.archiveChecksumSha256),
          schemaVersion: verified.manifest.schemaVersion,
          status: 'verified',
          createdAt: now.millisecondsSinceEpoch,
        ),
      );

      AppLogger.info(
        'Backup lokal berhasil dibuat dan terverifikasi',
        tag: 'Backup',
        data: {
          'type': backupType,
          'encrypted': encrypt,
          'sizeBytes': verified.fileSizeBytes,
          'photoCount': photoCount,
        },
      );

      return BackupExecutionResult(
        filePath: finalPath,
        fileName: fileName,
        fileSizeBytes: verified.fileSizeBytes,
        isEncrypted: encrypt,
        archiveChecksumSha256: verified.archiveChecksumSha256,
        photoCount: photoCount,
        schemaVersion: verified.manifest.schemaVersion,
        verified: true,
        createdAt: now,
      );
    } catch (e, st) {
      // Hapus file target jika setengah jadi
      final broken = File(finalPath);
      if (broken.existsSync()) {
        try {
          await broken.delete();
        } catch (_) {}
      }
      final brokenTmp = File('$finalPath.tmp');
      if (brokenTmp.existsSync()) {
        try {
          await brokenTmp.delete();
        } catch (_) {}
      }

      // Catat kegagalan pada riwayat backup
      try {
        await db.operationsDao.insertBackupHistory(
          BackupHistoryCompanion.insert(
            id: IdGenerator.newId(),
            backupType: backupType,
            action: 'backup',
            fileName: fileName,
            filePath: finalPath,
            fileSizeBytes: const Value(0),
            isEncrypted: Value(encrypt),
            schemaVersion: db.schemaVersion,
            status: 'failed',
            errorMessage: Value(e.toString()),
            createdAt: now.millisecondsSinceEpoch,
          ),
        );
      } catch (_) {}

      AppLogger.error(
        'Gagal membuat backup lokal',
        tag: 'Backup',
        error: e,
        stackTrace: st,
      );
      rethrow;
    } finally {
      if (tempWorkDir.existsSync()) {
        try {
          await tempWorkDir.delete(recursive: true);
        } catch (_) {}
      }
    }
  }

  /// Memvalidasi struktur, enkripsi, manifest, versi skema, dan seluruh checksum SHA-256 arsip backup.
  Future<BackupVerificationResult> inspectBackupFile({
    required File file,
    String? passphrase,
  }) async {
    final decoded = await _decodeAndVerifyArchive(
      file: file,
      passphrase: passphrase,
    );
    return decoded.verification;
  }

  /// Mendekripsi (jika terenkripsi), mendekompresi ZIP, dan memverifikasi manifest + SHA-256
  /// dalam **satu kali jalan** (menghindari dekripsi PBKDF2 berulang kali).
  Future<({BackupVerificationResult verification, Archive archive})>
      _decodeAndVerifyArchive({
    required File file,
    String? passphrase,
  }) async {
    if (!file.existsSync()) {
      throw const NotFoundException('File backup tidak ditemukan.');
    }

    final rawBytes = await file.readAsBytes();
    if (rawBytes.isEmpty) {
      throw const ValidationException('File backup kosong (0 byte).');
    }

    final archiveChecksum = crypto.sha256Hex(rawBytes);
    final encrypted = isEncryptedBytes(rawBytes);

    Uint8List zipBytes;
    if (encrypted) {
      if (passphrase == null || passphrase.isEmpty) {
        throw backupPassphraseRequiredException();
      }
      try {
        zipBytes = await crypto.decryptAes256Gcm(
          encryptedPayload: rawBytes,
          passphrase: passphrase,
        );
      } on SecretBoxAuthenticationError {
        throw const ValidationException(
          'Kata sandi backup salah atau file telah rusak/dimodifikasi.',
        );
      } on FormatException catch (e) {
        throw ValidationException(e.message);
      }
    } else if (isZipBytes(rawBytes)) {
      zipBytes = rawBytes;
    } else {
      throw const ValidationException(
        'Format file tidak dikenali sebagai arsip backup Catat Laris.',
      );
    }

    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(zipBytes, verify: true);
    } catch (_) {
      throw const ValidationException(
        'Arsip ZIP backup rusak atau tidak dapat dibaca.',
      );
    }

    final filesByName = <String, ArchiveFile>{
      for (final f in archive.files)
        if (f.isFile) f.name.replaceAll('\\', '/'): f,
    };

    final manifestFile = filesByName[_manifestEntryPath];
    if (manifestFile == null) {
      throw const ValidationException(
        'File backup tidak memiliki manifest.json yang valid.',
      );
    }

    final BackupManifest manifest;
    try {
      final decoded =
          jsonDecode(utf8.decode(manifestFile.content as List<int>));
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Manifest bukan objek JSON.');
      }
      manifest = BackupManifest.fromJson(decoded);
    } on AppException {
      rethrow;
    } catch (_) {
      throw const ValidationException(
        'Isi manifest.json rusak atau tidak valid.',
      );
    }

    final normalizedDbEntry = manifest.databaseEntry.replaceAll('\\', '/');

    // Pastikan database entry ada dan seluruh checksum file di manifest cocok
    if (!filesByName.containsKey(normalizedDbEntry)) {
      throw const ValidationException(
        'File database SQLite tidak ditemukan di dalam arsip backup.',
      );
    }

    var verifiedCount = 0;
    for (final entry in manifest.fileChecksums.entries) {
      final normalizedKey = entry.key.replaceAll('\\', '/');
      final archiveFile = filesByName[normalizedKey];
      if (archiveFile == null) {
        throw ValidationException(
          'File "${entry.key}" yang tercatat di manifest hilang dari arsip backup.',
        );
      }
      final actualHash = crypto.sha256Hex(archiveFile.content as List<int>);
      if (actualHash != entry.value) {
        throw ValidationException(
          'Verifikasi checksum SHA-256 gagal untuk "${entry.key}". File backup korup.',
        );
      }
      verifiedCount++;
    }

    final verification = BackupVerificationResult(
      filePath: file.path,
      fileName: p.basename(file.path),
      fileSizeBytes: rawBytes.length,
      isEncrypted: encrypted,
      archiveChecksumSha256: archiveChecksum,
      manifest: manifest,
      verifiedEntryCount: verifiedCount,
    );
    return (verification: verification, archive: archive);
  }

  /// Memulihkan database dan foto produk dari file backup yang terverifikasi secara aman.
  ///
  /// Menggunakan `.rollback` untuk memulihkan kondisi semula jika terjadi error di tengah jalan.
  Future<BackupVerificationResult> restoreFromBackup({
    required File backupFile,
    String? passphrase,
  }) async {
    var currentStep = 'verifikasi arsip backup';
    try {
      // 1. Validasi & dekode arsip backup dalam satu kali jalan
      final decoded = await _decodeAndVerifyArchive(
        file: backupFile,
        passphrase: passphrase,
      );
      final verification = decoded.verification;
      final archive = decoded.archive;

      if (!verification.isSchemaCompatible) {
        throw ValidationException(
          'Versi database backup (v${verification.manifest.schemaVersion}) lebih baru '
          'dari versi aplikasi saat ini (v${AppConstants.databaseSchemaVersion}). '
          'Perbarui aplikasi Catat Laris terlebih dahulu.',
        );
      }

      final stageDir =
          await Directory.systemTemp.createTemp('catat_laris_restore_stage_');
      final stagedDbFile =
          File(p.join(stageDir.path, AppConstants.databaseFileName));
      final stagedPhotosDir =
          Directory(p.join(stageDir.path, AppConstants.photosDirectoryName));
      await stagedPhotosDir.create(recursive: true);

      try {
        // 2. Ekstrak database & foto ke direktori staging sementara (normalisasi separator lintas OS)
        currentStep = 'ekstraksi file arsip';
        final targetDbEntry =
            verification.manifest.databaseEntry.replaceAll('\\', '/');
        for (final item in archive.files) {
          if (!item.isFile) continue;
          final normalizedName = item.name.replaceAll('\\', '/');
          final content = item.content as List<int>;
          if (normalizedName == targetDbEntry) {
            await stagedDbFile.writeAsBytes(content, flush: true);
          } else if (normalizedName
              .startsWith('${AppConstants.photosDirectoryName}/')) {
            final safeBase = p.posix.basename(normalizedName);
            if (safeBase.isEmpty || safeBase == '.' || safeBase == '..') {
              continue;
            }
            final outPhoto = File(p.join(stagedPhotosDir.path, safeBase));
            await outPhoto.writeAsBytes(content, flush: true);
          }
        }

        if (!stagedDbFile.existsSync()) {
          throw const ValidationException(
            'Gagal mengekstrak database dari arsip backup.',
          );
        }

        // 3. Verifikasi integritas database hasil ekstraksi sebelum menimpa DB live
        currentStep = 'pemeriksaan integritas SQLite';
        final stagedOk = await _verifySqliteFileIntegrity(stagedDbFile);
        if (!stagedOk) {
          throw const ValidationException(
            'Database di dalam file backup rusak (gagal integrity_check).',
          );
        }

        // 4. Tutup koneksi database aktif sebelum menukar file fisik
        currentStep = 'menutup koneksi database aktif';
        final liveDbFile = await _databaseFileResolver();
        final photosDir = await fileStorage.getPhotosDirectory();
        final rollbackDbFile = File('${liveDbFile.path}.rollback');
        final rollbackPhotosDir = Directory('${photosDir.path}.rollback');

        if (closeCurrentDatabase != null) {
          await closeCurrentDatabase!().timeout(
            const Duration(seconds: 5),
            onTimeout: () async {
              AppLogger.warning(
                'Timeout menutup database aktif, memaksa tutup instance SQLite',
                tag: 'Backup',
              );
              // ignore: experimental_member_use
              await NativeDatabase.closeExistingInstances();
            },
          );
        } else {
          await dbGetter().close().timeout(
            const Duration(seconds: 5),
            onTimeout: () {},
          );
        }

        try {
          // 5. Simpan salinan rollback dari kondisi saat ini
          currentStep = 'menyiapkan salinan rollback';
          if (liveDbFile.existsSync()) {
            await _retryFileOp(() => liveDbFile.copy(rollbackDbFile.path));
          }
          if (rollbackPhotosDir.existsSync()) {
            await rollbackPhotosDir.delete(recursive: true);
          }
          if (photosDir.existsSync()) {
            await _copyDirectory(photosDir, rollbackPhotosDir);
          }

          // 6. Hapus file WAL/SHM lama agar tidak merusak DB hasil restore
          currentStep = 'membersihkan file WAL/SHM lama';
          for (final suffix in const ['-wal', '-shm']) {
            final sidecar = File('${liveDbFile.path}$suffix');
            if (sidecar.existsSync()) {
              await _retryFileOp(() async {
                if (sidecar.existsSync()) await sidecar.delete();
              });
            }
          }

          // 7. Hapus file database lama lalu salin database baru ke lokasi live
          currentStep = 'menyalin database hasil restore';
          if (!liveDbFile.parent.existsSync()) {
            await liveDbFile.parent.create(recursive: true);
          }
          if (liveDbFile.existsSync()) {
            await _retryFileOp(() async {
              if (liveDbFile.existsSync()) await liveDbFile.delete();
            });
          }
          await _retryFileOp(() => stagedDbFile.copy(liveDbFile.path));

          // 8. Sinkronkan folder foto produk
          currentStep = 'menyinkronkan foto produk';
          if (photosDir.existsSync()) {
            await photosDir.delete(recursive: true);
          }
          await photosDir.create(recursive: true);
          await _copyDirectory(stagedPhotosDir, photosDir);

          // 9. Verifikasi akhir & catat riwayat restore langsung via sqlite3 (cepat & bebas deadlock)
          currentStep = 'verifikasi akhir database & pencatatan riwayat';
          _verifyAndRecordRestoreHistorySync(
            liveDbFile: liveDbFile,
            verification: verification,
          );

          // 10. Hapus salinan rollback setelah sukses
          currentStep = 'membersihkan file rollback';
          if (rollbackDbFile.existsSync()) {
            await rollbackDbFile.delete();
          }
          if (rollbackPhotosDir.existsSync()) {
            await rollbackPhotosDir.delete(recursive: true);
          }
        } catch (e) {
          // ROLLBACK OTOMATIS jika gagal saat pertukaran file
          AppLogger.warning(
            'Restore gagal pada tahap "$currentStep", menjalankan rollback otomatis',
            tag: 'Backup',
            data: {'error': e.toString()},
          );
          if (rollbackDbFile.existsSync()) {
            await _retryFileOp(() => rollbackDbFile.copy(liveDbFile.path));
            await rollbackDbFile.delete();
          }
          if (rollbackPhotosDir.existsSync()) {
            if (photosDir.existsSync()) {
              await photosDir.delete(recursive: true);
            }
            await _copyDirectory(rollbackPhotosDir, photosDir);
            await rollbackPhotosDir.delete(recursive: true);
          }
          rethrow;
        } finally {
          // Muat ulang provider database agar UI & DAO selalu memakai koneksi segar
          reloadDatabaseProviders?.call();
        }

        AppLogger.info(
          'Restore data lokal berhasil dan terverifikasi',
          tag: 'Backup',
          data: {
            'fileName': verification.fileName,
            'schemaVersion': verification.manifest.schemaVersion,
            'photoCount': verification.manifest.photoCount,
          },
        );
        return verification;
      } finally {
        if (stageDir.existsSync()) {
          try {
            await stageDir.delete(recursive: true);
          } catch (_) {}
        }
      }
    } on AppException {
      rethrow;
    } catch (e) {
      throw BackupAppException('Gagal pada tahap $currentStep: $e');
    }
  }

  /// Verifikasi integritas akhir dan tulis catatan restore langsung dengan `sqlite3`
  /// tanpa membuka instance Drift kedua (menghindari overhead/lock WAL).
  void _verifyAndRecordRestoreHistorySync({
    required File liveDbFile,
    required BackupVerificationResult verification,
  }) {
    sqlite3_pkg.Database? rawDb;
    try {
      rawDb = sqlite3_pkg.sqlite3.open(liveDbFile.path);
      final check = rawDb.select('PRAGMA integrity_check;');
      final ok = check.isNotEmpty &&
          check.first.values.first?.toString().toLowerCase() == 'ok';
      if (!ok) {
        throw const DatabaseAppException(
          'Database setelah restore gagal verifikasi integritas.',
        );
      }
      rawDb.execute(
        '''
        INSERT INTO backup_history (
          id, backup_type, action, file_name, file_path,
          file_size_bytes, is_encrypted, checksum_sha256,
          schema_version, status, created_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        [
          IdGenerator.newId(),
          'manual',
          'restore',
          verification.fileName,
          verification.filePath,
          verification.fileSizeBytes,
          verification.isEncrypted ? 1 : 0,
          verification.archiveChecksumSha256,
          verification.manifest.schemaVersion,
          'verified',
          DateTime.now().millisecondsSinceEpoch,
        ],
      );
    } finally {
      rawDb?.close();
    }
  }

  /// Membaca konfigurasi auto-backup saat aplikasi aktif dari `app_settings`.
  Future<AutoBackupSettings> getAutoBackupSettings() async {
    final db = dbGetter();
    final enabledRaw = await db.getSetting(AppSettingKeys.autoBackupEnabled);
    final intervalRaw =
        await db.getSetting(AppSettingKeys.autoBackupIntervalDays);
    final lastRaw = await db.getSetting(AppSettingKeys.lastAutoBackupAt);

    final interval = int.tryParse(intervalRaw ?? '') ?? 1;
    final lastMs = int.tryParse(lastRaw ?? '');
    return AutoBackupSettings(
      enabled: enabledRaw == 'true',
      intervalDays: interval < 1 ? 1 : interval,
      retentionCount: AppConstants.defaultAutoBackupRetention,
      lastAutoBackupAt: lastMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(lastMs),
    );
  }

  /// Menyimpan konfigurasi auto-backup saat aplikasi aktif.
  Future<void> updateAutoBackupSettings({
    required bool enabled,
    required int intervalDays,
  }) async {
    final db = dbGetter();
    final safeInterval = intervalDays < 1 ? 1 : intervalDays;
    await db.upsertSetting(
      AppSettingKeys.autoBackupEnabled,
      enabled ? 'true' : 'false',
    );
    await db.upsertSetting(
      AppSettingKeys.autoBackupIntervalDays,
      safeInterval.toString(),
    );
  }

  /// Menjalankan auto-backup secara diam-diam saat aplikasi aktif jika jadwalnya telah tiba,
  /// lalu memangkas file auto-backup lama melebihi batas retensi.
  Future<BackupExecutionResult?> runAutoBackupIfDue({
    DateTime? now,
    int retentionCount = AppConstants.defaultAutoBackupRetention,
  }) async {
    final settings = await getAutoBackupSettings();
    final current = now ?? DateTime.now();
    if (!settings.isDue(now: current)) {
      return null;
    }

    final result = await createBackup(backupType: 'auto');
    await dbGetter().upsertSetting(
      AppSettingKeys.lastAutoBackupAt,
      current.millisecondsSinceEpoch.toString(),
    );
    await pruneOldAutoBackups(keepCount: retentionCount);
    return result;
  }

  /// Memangkas file `catat_laris_auto_*` lama pada folder backup internal agar penyimpanan hemat.
  Future<int> pruneOldAutoBackups({
    int keepCount = AppConstants.defaultAutoBackupRetention,
  }) async {
    final dir = await fileStorage.getBackupsDirectory();
    if (!dir.existsSync()) return 0;

    final autoFiles = dir
        .listSync()
        .whereType<File>()
        .where((f) => p.basename(f.path).startsWith('catat_laris_auto_'))
        .toList()
      ..sort((a, b) => p.basename(b.path).compareTo(p.basename(a.path)));

    var deleted = 0;
    if (autoFiles.length > keepCount) {
      for (final file in autoFiles.skip(keepCount)) {
        try {
          await file.delete();
          deleted++;
        } catch (_) {}
      }
    }
    return deleted;
  }

  Future<bool> _verifySqliteFileIntegrity(File dbFile) async {
    sqlite3_pkg.Database? rawDb;
    try {
      rawDb = sqlite3_pkg.sqlite3.open(
        dbFile.path,
        mode: sqlite3_pkg.OpenMode.readOnly,
      );
      final result = rawDb.select('PRAGMA integrity_check;');
      if (result.isEmpty) return false;
      final value = result.first.values.first?.toString().toLowerCase();
      return value == 'ok';
    } catch (_) {
      return false;
    } finally {
      rawDb?.close();
    }
  }

  /// Mengulang operasi file singkat untuk mengantisipasi jeda pelepasan
  /// file handle SQLite di Windows setelah koneksi background isolate ditutup.
  Future<T> _retryFileOp<T>(
    Future<T> Function() action, {
    int maxAttempts = 6,
  }) async {
    Object? lastError;
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      try {
        return await action();
      } on FileSystemException catch (e) {
        lastError = e;
        if (attempt == maxAttempts - 1) rethrow;
        await Future<void>.delayed(Duration(milliseconds: 80 * (attempt + 1)));
      }
    }
    throw lastError!;
  }

  Future<void> _copyDirectory(Directory source, Directory destination) async {
    if (!destination.existsSync()) {
      await destination.create(recursive: true);
    }
    if (!source.existsSync()) return;
    for (final entity in source.listSync()) {
      final base = p.basename(entity.path);
      if (entity is File) {
        await entity.copy(p.join(destination.path, base));
      } else if (entity is Directory) {
        await _copyDirectory(entity, Directory(p.join(destination.path, base)));
      }
    }
  }
}

final Provider<BackupService> backupServiceProvider = Provider<BackupService>(
  (ref) {
    return BackupService(
      dbGetter: () => ref.read(appDatabaseProvider),
      fileStorage: ref.read(fileStorageServiceProvider),
      crypto: ref.read(cryptoServiceProvider),
      closeCurrentDatabase: () async {
        try {
          await ref
              .read(appDatabaseProvider)
              .close()
              .timeout(const Duration(seconds: 4));
        } catch (_) {
          // ignore: experimental_member_use
          await NativeDatabase.closeExistingInstances();
        }
      },
      reloadDatabaseProviders: () {
        ref.invalidate(appDatabaseProvider);
      },
    );
  },
);

final backupHistoryProvider = StreamProvider<List<BackupHistoryRecord>>((ref) {
  return ref.watch(operationsDaoProvider).watchBackupHistory();
});

final autoBackupSettingsProvider = FutureProvider<AutoBackupSettings>((ref) {
  ref.watch(appDatabaseProvider);
  return ref.read(backupServiceProvider).getAutoBackupSettings();
});
