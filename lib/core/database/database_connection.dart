import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:catat_laris/core/constants/app_constants.dart';
import 'package:catat_laris/core/logging/app_logger.dart';

/// Mengembalikan lokasi direktori data lokal aplikasi (database, foto, backup).
Future<Directory> resolveAppDataDirectory() async {
  final dir = await getApplicationSupportDirectory();
  if (!dir.existsSync()) {
    await dir.create(recursive: true);
  }
  return dir;
}

/// Mengembalikan file path absolut SQLite utama.
Future<File> resolveDatabaseFile() async {
  final appDir = await resolveAppDataDirectory();
  return File(p.join(appDir.path, AppConstants.databaseFileName));
}

/// Membuka koneksi SQLite persisten lintas Windows, Android, dan iOS.
///
/// Menggunakan [NativeDatabase] langsung (bukan background isolate) agar
/// penutupan koneksi saat Restore berlangsung instan dan deterministik tanpa
/// deadlock isolate di Android maupun Windows.
QueryExecutor openPersistentDatabase() {
  return LazyDatabase(() async {
    final dbFile = await resolveDatabaseFile();
    AppLogger.info(
      'Membuka database SQLite lokal',
      tag: 'Database',
      data: {'file': dbFile.path},
    );
    return NativeDatabase(dbFile);
  });
}

/// Membuka koneksi SQLite persisten pada file tertentu (untuk pengujian persistensi & restore).
QueryExecutor openDatabaseAtFile(File file) {
  return NativeDatabase(file);
}

/// Membuka koneksi SQLite in-memory khusus untuk unit & widget tests.
QueryExecutor openInMemoryDatabase() {
  return NativeDatabase.memory();
}
