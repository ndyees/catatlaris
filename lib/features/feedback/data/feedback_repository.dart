import 'dart:io';

import 'package:catat_laris/core/constants/app_constants.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/core/logging/app_logger.dart';
import 'package:catat_laris/core/services/file_storage_service.dart';
import 'package:catat_laris/core/utils/id_generator.dart';
import 'package:catat_laris/features/feedback/domain/feedback_models.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final connectivityCheckerProvider = Provider<ConnectivityChecker>((ref) {
  return DeviceConnectivityChecker();
});

final feedbackRemoteClientProvider = Provider<FeedbackRemoteClient>((ref) {
  return SupabaseFeedbackRemoteClient();
});

final feedbackRepositoryProvider = Provider<FeedbackRepository>((ref) {
  return FeedbackRepository(
    db: ref.watch(appDatabaseProvider),
    fileStorage: ref.watch(fileStorageServiceProvider),
    connectivityChecker: ref.watch(connectivityCheckerProvider),
    remoteClient: ref.watch(feedbackRemoteClientProvider),
  );
});

final feedbackDraftsProvider = StreamProvider<List<FeedbackDraftRecord>>((ref) {
  return ref.watch(operationsDaoProvider).watchFeedbackDrafts();
});

final feedbackConnectivityProvider = FutureProvider<bool>((ref) {
  return ref.watch(connectivityCheckerProvider).hasInternetConnection();
});

/// Repository modul Kritik & Saran (PRD v1.1 §4.6).
///
/// Menjamin:
/// - Draf selalu dapat disimpan lokal di SQLite (`feedback_drafts`) saat offline.
/// - Validasi input ketat sebelum pengiriman online.
/// - Deteksi koneksi internet yang jelas; tidak pernah mengganggu modul offline.
class FeedbackRepository {
  FeedbackRepository({
    required this.db,
    required this.fileStorage,
    required this.connectivityChecker,
    required this.remoteClient,
  });

  final AppDatabase db;
  final FileStorageService fileStorage;
  final ConnectivityChecker connectivityChecker;
  final FeedbackRemoteClient remoteClient;

  /// Validasi standar PRD untuk subjek & deskripsi masukan.
  static void validateInput({
    required String subject,
    required String description,
  }) {
    final cleanSubject = subject.trim();
    final cleanDesc = description.trim();
    if (cleanSubject.length < 3 || cleanSubject.length > 160) {
      throw const ValidationException(
        'Judul masukan harus terdiri dari 3 hingga 160 karakter.',
      );
    }
    if (cleanDesc.length < 10 || cleanDesc.length > 4000) {
      throw const ValidationException(
        'Deskripsi masukan minimal 10 karakter dan maksimal 4.000 karakter.',
      );
    }
  }

  /// Menyimpan atau memperbarui draf Kritik & Saran secara lokal di SQLite.
  Future<String> saveDraft({
    String? id,
    required FeedbackCategory category,
    required String subject,
    required String description,
    String? screenshotSourcePath,
    String? existingScreenshotRelativePath,
  }) async {
    final cleanSubject = subject.trim();
    final cleanDesc = description.trim();
    if (cleanSubject.isEmpty && cleanDesc.isEmpty) {
      throw const ValidationException(
        'Isi minimal judul atau deskripsi sebelum menyimpan draf.',
      );
    }

    String? storedScreenshot = existingScreenshotRelativePath;
    if (screenshotSourcePath != null && screenshotSourcePath.trim().isNotEmpty) {
      final file = File(screenshotSourcePath);
      if (file.existsSync()) {
        storedScreenshot = await fileStorage.saveImageToLocalPhotos(file);
      }
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final draftId = (id != null && id.isNotEmpty) ? id : IdGenerator.newId();
    final existing = await (db.select(db.feedbackDrafts)
          ..where((t) => t.id.equals(draftId)))
        .getSingleOrNull();

    await db.operationsDao.upsertFeedbackDraft(
      FeedbackDraftsCompanion.insert(
        id: draftId,
        category: category.value,
        subject: cleanSubject.isEmpty ? '(Tanpa Judul)' : cleanSubject,
        description: cleanDesc,
        screenshotPath: Value(storedScreenshot),
        appVersion: AppConstants.appVersion,
        platform: resolveFeedbackPlatformName(),
        status: const Value('draft'),
        remoteId: const Value(null),
        errorMessage: const Value(null),
        sentAt: const Value(null),
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
      ),
    );
    return draftId;
  }

  /// Mengirim masukan ke Supabase secara online.
  ///
  /// Selalu menyimpan draf lokal terlebih dahulu agar ketikan pengguna tidak hilang
  /// bila koneksi terputus atau konfigurasi server belum tersedia.
  Future<FeedbackSubmissionResult> submitFeedback({
    String? draftId,
    required FeedbackCategory category,
    required String subject,
    required String description,
    String? screenshotSourcePath,
    String? existingScreenshotRelativePath,
  }) async {
    validateInput(subject: subject, description: description);

    // 1. Pastikan tersimpan lokal terlebih dahulu
    final savedId = await saveDraft(
      id: draftId,
      category: category,
      subject: subject,
      description: description,
      screenshotSourcePath: screenshotSourcePath,
      existingScreenshotRelativePath: existingScreenshotRelativePath,
    );

    final record = await (db.select(db.feedbackDrafts)
          ..where((t) => t.id.equals(savedId)))
        .getSingle();

    // 2. Cek konektivitas internet (PRD §4.6)
    final online = await connectivityChecker.hasInternetConnection();
    if (!online) {
      const msg =
          'Tidak ada koneksi internet. Masukan Anda disimpan sebagai draf lokal dan dapat dikirim saat online.';
      await _updateDraftStatus(
        record: record,
        status: 'draft',
        errorMessage: msg,
      );
      throw const NetworkAppException(msg, code: 'OFFLINE');
    }

    // 3. Cek kesiapan konfigurasi Supabase
    if (!remoteClient.isConfigured) {
      const msg =
          'Server Kritik & Saran (Supabase) belum dikonfigurasi pada build ini. Draf tetap tersimpan lokal.';
      await _updateDraftStatus(
        record: record,
        status: 'draft',
        errorMessage: msg,
      );
      throw const NetworkAppException(msg, code: 'SUPABASE_NOT_CONFIGURED');
    }

    // 4. Tandai sedang mengirim & kirim ke Supabase
    await _updateDraftStatus(record: record, status: 'sending');

    try {
      final absScreenshot = await fileStorage.resolveRelativePath(
        record.screenshotPath,
      );
      final result = await remoteClient.submit(
        clientDraftId: record.id,
        category: FeedbackCategory.fromValue(record.category),
        subject: record.subject,
        description: record.description,
        appVersion: record.appVersion,
        platform: record.platform,
        screenshotFilePath: absScreenshot,
      );

      await _updateDraftStatus(
        record: record,
        status: 'sent',
        remoteId: result.remoteId,
        sentAt: result.sentAt.millisecondsSinceEpoch,
      );

      AppLogger.info(
        'Kritik & Saran berhasil dikirim ke server',
        tag: 'Feedback',
        data: {'category': record.category, 'remoteId': result.remoteId},
      );
      return result;
    } on AppException catch (e) {
      await _updateDraftStatus(
        record: record,
        status: 'failed',
        errorMessage: e.message,
      );
      rethrow;
    } catch (e) {
      final msg = 'Pengiriman gagal: $e';
      await _updateDraftStatus(
        record: record,
        status: 'failed',
        errorMessage: msg,
      );
      throw NetworkAppException(msg, cause: e);
    }
  }

  /// Mengirim ulang draf/entri yang gagal atau tersimpan offline.
  Future<FeedbackSubmissionResult> resendDraft(FeedbackDraftRecord draft) {
    return submitFeedback(
      draftId: draft.id,
      category: FeedbackCategory.fromValue(draft.category),
      subject: draft.subject,
      description: draft.description,
      existingScreenshotRelativePath: draft.screenshotPath,
    );
  }

  Future<void> deleteDraft(FeedbackDraftRecord draft) async {
    await db.operationsDao.deleteFeedbackDraft(draft.id);
    if (draft.screenshotPath != null) {
      await fileStorage.deleteRelativeFile(draft.screenshotPath);
    }
  }

  Future<void> _updateDraftStatus({
    required FeedbackDraftRecord record,
    required String status,
    String? remoteId,
    String? errorMessage,
    int? sentAt,
  }) async {
    await db.operationsDao.upsertFeedbackDraft(
      FeedbackDraftsCompanion.insert(
        id: record.id,
        category: record.category,
        subject: record.subject,
        description: record.description,
        screenshotPath: Value(record.screenshotPath),
        appVersion: record.appVersion,
        platform: record.platform,
        status: Value(status),
        remoteId: Value(remoteId ?? record.remoteId),
        errorMessage: Value(errorMessage),
        sentAt: Value(sentAt ?? record.sentAt),
        createdAt: record.createdAt,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }
}
