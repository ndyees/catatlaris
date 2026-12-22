import 'dart:io';

import 'package:catat_laris/core/constants/app_constants.dart';
import 'package:catat_laris/core/database/database_connection.dart';
import 'package:catat_laris/core/utils/id_generator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

/// Layanan manajemen file lokal aplikasi (foto produk, logo, ekspor, backup).
/// Menyimpan foto produk sebagai path relatif (`photos/<uuid>.ext`) agar
/// tetap portabel setelah proses Backup & Restore lintas perangkat.
class FileStorageService {
  FileStorageService({Future<Directory> Function()? rootDirectoryResolver})
      : _rootDirectoryResolver =
            rootDirectoryResolver ?? resolveAppDataDirectory;

  final Future<Directory> Function() _rootDirectoryResolver;

  Future<Directory> getRootDirectory() => _rootDirectoryResolver();

  Future<Directory> getPhotosDirectory() async {
    final root = await getRootDirectory();
    final photosDir = Directory(p.join(root.path, AppConstants.photosDirectoryName));
    if (!photosDir.existsSync()) {
      await photosDir.create(recursive: true);
    }
    return photosDir;
  }

  Future<Directory> getBackupsDirectory() async {
    final root = await getRootDirectory();
    final dir = Directory(p.join(root.path, AppConstants.backupsDirectoryName));
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<Directory> getExportsDirectory() async {
    final root = await getRootDirectory();
    final dir = Directory(p.join(root.path, AppConstants.exportsDirectoryName));
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Menyalin gambar ke folder internal `photos/` dan mengembalikan path relatif POSIX
  /// seperti `photos/<uuid>.jpg`.
  Future<String> saveImageToLocalPhotos(File sourceFile) async {
    final photosDir = await getPhotosDirectory();
    final ext = p.extension(sourceFile.path).toLowerCase();
    final safeExt = ext.isEmpty ? '.jpg' : ext;
    final fileName = '${IdGenerator.newId()}$safeExt';
    final destPath = p.join(photosDir.path, fileName);
    await sourceFile.copy(destPath);
    return '${AppConstants.photosDirectoryName}/$fileName';
  }

  /// Mengubah path relatif yang tersimpan di SQLite menjadi path absolut pada perangkat.
  Future<String?> resolveRelativePath(String? relativePath) async {
    if (relativePath == null || relativePath.trim().isEmpty) return null;
    final normalized = relativePath.trim().replaceAll('\\', '/');
    if (p.isAbsolute(relativePath) && File(relativePath).existsSync()) {
      return relativePath;
    }
    final root = await getRootDirectory();
    // Jika path absolut dari platform lain berisi segmen "photos/<nama>", petakan ke folder photos lokal.
    final photosIdx = normalized.lastIndexOf('/${AppConstants.photosDirectoryName}/');
    final effectiveRel = photosIdx >= 0
        ? normalized.substring(photosIdx + 1)
        : normalized;
    final segments = effectiveRel.split('/').where((s) => s.isNotEmpty).toList();
    return p.joinAll([root.path, ...segments]);
  }

  Future<void> deleteRelativeFile(String? relativePath) async {
    final abs = await resolveRelativePath(relativePath);
    if (abs == null) return;
    final file = File(abs);
    if (file.existsSync()) {
      await file.delete();
    }
  }
}

final fileStorageServiceProvider = Provider<FileStorageService>((ref) {
  return FileStorageService();
});
