import 'dart:io';

import 'package:catat_laris/core/constants/app_constants.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';

/// Kategori masukan modul Kritik & Saran sesuai PRD v1.1 §4.6.
enum FeedbackCategory {
  criticism('criticism', 'Kritik'),
  suggestion('suggestion', 'Saran'),
  complaint('complaint', 'Keluhan'),
  bugReport('bug_report', 'Laporan Bug'),
  featureRequest('feature_request', 'Permintaan Fitur');

  const FeedbackCategory(this.value, this.label);

  final String value;
  final String label;

  static FeedbackCategory fromValue(String raw) {
    return FeedbackCategory.values.firstWhere(
      (c) => c.value == raw,
      orElse: () => FeedbackCategory.suggestion,
    );
  }
}

/// Hasil pengiriman masukan yang telah diterima oleh backend Supabase.
class FeedbackSubmissionResult {
  const FeedbackSubmissionResult({
    required this.remoteId,
    required this.sentAt,
    this.screenshotUrl,
  });

  final String remoteId;
  final DateTime sentAt;
  final String? screenshotUrl;
}

/// Kontrak deteksi konektivitas internet (dapat di-override pada pengujian).
abstract class ConnectivityChecker {
  Future<bool> hasInternetConnection();
}

/// Implementasi konektivitas perangkat berbasis `connectivity_plus`.
/// Mengembalikan `false` secara aman jika perangkat offline atau plugin tidak tersedia.
class DeviceConnectivityChecker implements ConnectivityChecker {
  DeviceConnectivityChecker({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  @override
  Future<bool> hasInternetConnection() async {
    try {
      final results = await _connectivity.checkConnectivity();
      if (results.isEmpty) return false;
      return results.any((r) => r != ConnectivityResult.none);
    } catch (_) {
      return false;
    }
  }
}

/// Kontrak klien remote khusus pengiriman Kritik & Saran (PRD §4.6 & §9.1).
abstract class FeedbackRemoteClient {
  bool get isConfigured;

  Future<FeedbackSubmissionResult> submit({
    required String clientDraftId,
    required FeedbackCategory category,
    required String subject,
    required String description,
    required String appVersion,
    required String platform,
    String? screenshotFilePath,
  });
}

/// Implementasi Supabase online-only khusus modul Kritik & Saran.
///
/// Kredensial dibaca wyłącznie dari `--dart-define=SUPABASE_URL` &
/// `--dart-define=SUPABASE_ANON_KEY`, dan klien dibuat secara *lazy* hanya
/// saat pengguna mengirim masukan sehingga modul offline tidak pernah terpengaruh.
class SupabaseFeedbackRemoteClient implements FeedbackRemoteClient {
  SupabaseFeedbackRemoteClient({
    String? supabaseUrl,
    String? supabaseAnonKey,
  })  : _url = supabaseUrl ?? AppConstants.supabaseUrl,
        _anonKey = supabaseAnonKey ?? AppConstants.supabaseAnonKey;

  final String _url;
  final String _anonKey;

  @override
  bool get isConfigured => _url.isNotEmpty && _anonKey.isNotEmpty;

  @override
  Future<FeedbackSubmissionResult> submit({
    required String clientDraftId,
    required FeedbackCategory category,
    required String subject,
    required String description,
    required String appVersion,
    required String platform,
    String? screenshotFilePath,
  }) async {
    if (!isConfigured) {
      throw const NetworkAppException(
        'Konfigurasi server Kritik & Saran (Supabase) belum diatur pada build ini. '
        'Draf Anda tetap aman tersimpan secara lokal.',
        code: 'SUPABASE_NOT_CONFIGURED',
      );
    }

    final client = SupabaseClient(_url, _anonKey);
    try {
      String? screenshotUrl;
      if (screenshotFilePath != null && screenshotFilePath.trim().isNotEmpty) {
        final file = File(screenshotFilePath);
        if (file.existsSync()) {
          try {
            final ext = p.extension(file.path).toLowerCase();
            final safeExt = ext.isEmpty ? '.png' : ext;
            final objectPath = 'screenshots/$clientDraftId$safeExt';
            final bytes = await file.readAsBytes();
            await client.storage
                .from('feedback-screenshots')
                .uploadBinary(
                  objectPath,
                  bytes,
                  fileOptions: const FileOptions(upsert: true),
                );
            screenshotUrl = client.storage
                .from('feedback-screenshots')
                .getPublicUrl(objectPath);
          } catch (_) {
            // Kegagalan upload lampiran opsional tidak menggagalkan pengiriman teks feedback.
            screenshotUrl = null;
          }
        }
      }

      final payload = <String, dynamic>{
        'client_draft_id': clientDraftId,
        'category': category.value,
        'subject': subject,
        'description': description,
        'screenshot_url': screenshotUrl,
        'app_version': appVersion,
        'platform': platform,
      };

      final response = await client
          .from('app_feedback')
          .insert(payload)
          .select('id, created_at')
          .maybeSingle();

      final remoteId = response?['id']?.toString() ?? clientDraftId;
      final createdAtRaw = response?['created_at']?.toString();
      final sentAt = (createdAtRaw != null ? DateTime.tryParse(createdAtRaw) : null) ??
          DateTime.now();

      return FeedbackSubmissionResult(
        remoteId: remoteId,
        sentAt: sentAt,
        screenshotUrl: screenshotUrl,
      );
    } on PostgrestException catch (e) {
      throw NetworkAppException(
        'Server menolak pengiriman masukan: ${e.message}',
        code: e.code,
        cause: e,
      );
    } catch (e) {
      throw NetworkAppException(
        'Gagal terhubung ke server Kritik & Saran. Periksa koneksi internet Anda.',
        cause: e,
      );
    } finally {
      await client.dispose();
    }
  }
}

/// Helper normalisasi nama platform sesuai constraint `docs/supabase_feedback_schema.sql`.
String resolveFeedbackPlatformName() {
  if (Platform.isAndroid) return 'android';
  if (Platform.isIOS) return 'ios';
  return 'windows';
}
