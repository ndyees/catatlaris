import 'dart:io';

import 'package:catat_laris/app/theme/app_colors.dart';
import 'package:catat_laris/core/constants/app_constants.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/core/utils/date_formatter.dart';
import 'package:catat_laris/core/widgets/design_system.dart';
import 'package:catat_laris/features/backup/data/backup_service.dart';
import 'package:catat_laris/features/backup/domain/backup_models.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Halaman Backup & Restore Lokal Catat Laris (PRD v1.1 §8).
///
/// Mendukung:
/// - Backup manual ke folder default atau lokasi pilihan pengguna
/// - Arsip ZIP berisi database SQLite (`VACUUM INTO`), foto produk, dan `manifest.json` SHA-256
/// - Opsi enkripsi AES-256-GCM
/// - Pengaturan backup otomatis saat aplikasi aktif
/// - Restore dengan saran backup pengaman terlebih dahulu, verifikasi checksum & versi skema
/// - Riwayat backup & restore persisten dari `backup_history`
class BackupPage extends ConsumerStatefulWidget {
  const BackupPage({super.key});

  @override
  ConsumerState<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends ConsumerState<BackupPage> {
  String? _customDirectoryPath;
  bool _encryptBackup = false;
  final _passphraseCtrl = TextEditingController();
  final _confirmPassphraseCtrl = TextEditingController();
  bool _obscurePassphrase = true;
  bool _isBackingUp = false;
  bool _isRestoring = false;
  BackupExecutionResult? _lastVerifiedResult;

  @override
  void dispose() {
    _passphraseCtrl.dispose();
    _confirmPassphraseCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickTargetDirectory() async {
    try {
      final uri = await FilePicker.pickDirectory(
        dialogTitle: 'Pilih Folder Tujuan Backup Catat Laris',
      );
      if (uri != null && mounted) {
        final resolved =
            uri.scheme == 'file' ? uri.toFilePath() : uri.toString();
        setState(() => _customDirectoryPath = resolved);
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.showError(context, 'Gagal memilih folder tujuan: $e');
      }
    }
  }

  Future<void> _runManualBackup() async {
    if (_encryptBackup) {
      final pass = _passphraseCtrl.text.trim();
      final confirm = _confirmPassphraseCtrl.text.trim();
      if (pass.length < 6) {
        AppSnackbar.showWarning(
          context,
          'Kata sandi enkripsi minimal 6 karakter.',
        );
        return;
      }
      if (pass != confirm) {
        AppSnackbar.showWarning(
          context,
          'Konfirmasi kata sandi enkripsi tidak cocok.',
        );
        return;
      }
    }

    setState(() => _isBackingUp = true);
    try {
      final result = await ref.read(backupServiceProvider).createBackup(
            backupType: 'manual',
            customDirectoryPath: _customDirectoryPath,
            encrypt: _encryptBackup,
            passphrase: _encryptBackup ? _passphraseCtrl.text.trim() : null,
          );
      if (!mounted) return;
      setState(() {
        _lastVerifiedResult = result;
        if (_encryptBackup) {
          _passphraseCtrl.clear();
          _confirmPassphraseCtrl.clear();
        }
      });
      AppSnackbar.showSuccess(
        context,
        'Backup berhasil dibuat & diverifikasi (${_formatBytes(result.fileSizeBytes)}).',
      );
    } on AppException catch (e) {
      if (mounted) AppSnackbar.showError(context, e.message);
    } catch (e) {
      if (mounted) AppSnackbar.showError(context, 'Gagal membuat backup: $e');
    } finally {
      if (mounted) setState(() => _isBackingUp = false);
    }
  }

  Future<void> _updateAutoBackup({
    required bool enabled,
    required int intervalDays,
  }) async {
    try {
      await ref.read(backupServiceProvider).updateAutoBackupSettings(
            enabled: enabled,
            intervalDays: intervalDays,
          );
      ref.invalidate(autoBackupSettingsProvider);
      if (mounted) {
        AppSnackbar.showSuccess(
          context,
          enabled
              ? 'Backup otomatis aktif setiap $intervalDays hari saat aplikasi digunakan.'
              : 'Backup otomatis dinonaktifkan.',
        );
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.showError(
          context,
          'Gagal menyimpan pengaturan auto-backup: $e',
        );
      }
    }
  }

  Future<void> _triggerAutoBackupCheck() async {
    setState(() => _isBackingUp = true);
    try {
      final result = await ref.read(backupServiceProvider).runAutoBackupIfDue();
      ref.invalidate(autoBackupSettingsProvider);
      if (!mounted) return;
      if (result == null) {
        AppSnackbar.showInfo(
          context,
          'Backup otomatis belum jatuh tempo atau sedang nonaktif.',
        );
      } else {
        setState(() => _lastVerifiedResult = result);
        AppSnackbar.showSuccess(
          context,
          'Backup otomatis berhasil dibuat & diverifikasi.',
        );
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.showError(context, 'Gagal menjalankan auto-backup: $e');
      }
    } finally {
      if (mounted) setState(() => _isBackingUp = false);
    }
  }

  /// Alur Restore sesuai PRD §8:
  /// 1. Sarankan pengguna membuat backup pengaman dari data saat ini terlebih dahulu.
  /// 2. Pilih file backup (`.clbackup` / `.clbackup.enc`) atau gunakan file dari riwayat.
  /// 3. Inspeksi & verifikasi checksum SHA-256 + versi skema (minta kata sandi jika terenkripsi).
  /// 4. Konfirmasi akhir & jalankan restore atomik dengan rollback otomatis.
  Future<void> _startRestoreFlow({File? presetFile}) async {
    // Langkah 1: Saran backup pengaman sebelum restore
    final preAction = await _showPreRestoreAdviceDialog();
    if (preAction == null || !mounted) return;

    if (preAction == _PreRestoreChoice.backupFirst) {
      setState(() => _isBackingUp = true);
      try {
        final safeBackup = await ref
            .read(backupServiceProvider)
            .createBackup(backupType: 'pre_restore');
        if (!mounted) return;
        setState(() => _lastVerifiedResult = safeBackup);
        AppSnackbar.showSuccess(
          context,
          'Backup pengaman selesai dibuat: ${safeBackup.fileName}',
        );
      } catch (e) {
        if (mounted) {
          AppSnackbar.showError(context, 'Gagal membuat backup pengaman: $e');
        }
        return;
      } finally {
        if (mounted) setState(() => _isBackingUp = false);
      }
    }

    // Langkah 2: Pilih file backup
    File? targetFile = presetFile;
    if (targetFile == null) {
      final picked = await FilePicker.pickFiles(
        dialogTitle:
            'Pilih File Backup Catat Laris (.clbackup / .clbackup.enc)',
        type: FileType.any,
      );
      if (picked.isEmpty || picked.first.path == null || !mounted) return;
      targetFile = File(picked.first.path!);
    }

    // Langkah 3: Verifikasi file backup (cek enkripsi + checksum + versi skema)
    String? passphrase;
    BackupVerificationResult? verification;

    try {
      verification = await ref
          .read(backupServiceProvider)
          .inspectBackupFile(file: targetFile);
    } on BackupAppException catch (e) {
      if (e.code != backupPassphraseRequiredCode) {
        if (mounted) AppSnackbar.showError(context, e.message);
        return;
      }
      if (!mounted) return;
      passphrase = await _showPassphrasePromptModal(targetFile.path);
      if (passphrase == null || !mounted) return;
      try {
        verification = await ref.read(backupServiceProvider).inspectBackupFile(
              file: targetFile,
              passphrase: passphrase,
            );
      } on AppException catch (inner) {
        if (mounted) AppSnackbar.showError(context, inner.message);
        return;
      }
    } on AppException catch (e) {
      if (mounted) AppSnackbar.showError(context, e.message);
      return;
    } catch (e) {
      if (mounted) AppSnackbar.showError(context, 'File backup tidak valid: $e');
      return;
    }

    if (!mounted) return;
    if (!verification.isSchemaCompatible) {
      AppSnackbar.showError(
        context,
        'Versi database backup (v${verification.manifest.schemaVersion}) lebih baru '
        'dari aplikasi saat ini (v${AppConstants.databaseSchemaVersion}). '
        'Perbarui aplikasi terlebih dahulu.',
      );
      return;
    }

    // Langkah 4: Konfirmasi akhir dengan ringkasan manifest terverifikasi
    final confirmed = await _showRestoreConfirmationModal(verification);
    if (!confirmed || !mounted) return;

    setState(() => _isRestoring = true);
    try {
      await ref.read(backupServiceProvider).restoreFromBackup(
            backupFile: targetFile,
            passphrase: passphrase,
          );
      if (!mounted) return;
      ref.invalidate(autoBackupSettingsProvider);
      AppSnackbar.showSuccess(
        context,
        'Restore selesai! Seluruh database dan foto produk telah dipulihkan.',
      );
    } on AppException catch (e) {
      if (mounted) AppSnackbar.showError(context, e.message);
    } catch (e) {
      if (mounted) {
        AppSnackbar.showError(
          context,
          'Restore gagal dan data sebelumnya tetap aman: $e',
        );
      }
    } finally {
      if (mounted) setState(() => _isRestoring = false);
    }
  }

  Future<_PreRestoreChoice?> _showPreRestoreAdviceDialog() {
    return AppModal.show<_PreRestoreChoice>(
      context,
      title: 'Sarankan Backup Data Saat Ini',
      subtitle:
          'Proses restore akan menggantikan seluruh database dan foto produk aktif.',
      maxWidth: 480,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const AppInfoBanner(
            title: 'Lindungi Data Aktif Sebelum Restore',
            message:
                'Sangat disarankan membuat backup pengaman terhadap data saat ini '
                'agar Anda tetap bisa kembali jika file restore yang dipilih keliru.',
            tone: StatusTone.warning,
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            label: 'Buat Backup Pengaman Dulu (Disarankan)',
            icon: LucideIcons.shieldCheck,
            onPressed: () =>
                Navigator.of(context).pop(_PreRestoreChoice.backupFirst),
          ),
          const SizedBox(height: 10),
          SecondaryButton(
            label: 'Lewati & Lanjut Pilih File Backup',
            icon: LucideIcons.folderOpen,
            onPressed: () =>
                Navigator.of(context).pop(_PreRestoreChoice.continueDirectly),
          ),
        ],
      ),
    );
  }

  Future<String?> _showPassphrasePromptModal(String filePath) {
    return AppModal.show<String>(
      context,
      title: 'Masukkan Kata Sandi Backup',
      subtitle: 'Arsip ini dienkripsi dengan AES-256-GCM.',
      maxWidth: 440,
      body: _BackupPassphraseForm(filePath: filePath),
    );
  }

  Future<bool> _showRestoreConfirmationModal(
    BackupVerificationResult verification,
  ) async {
    final m = verification.manifest;
    final createdText = m.createdAt != null
        ? DateFormatter.formatDateTime(m.createdAt!)
        : m.createdAtIso;
    final result = await AppModal.show<bool>(
      context,
      title: 'Konfirmasi Restore Data',
      subtitle: 'File backup lolos verifikasi checksum SHA-256.',
      maxWidth: 500,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const AppInfoBanner(
            title: 'Verifikasi Integritas Berhasil',
            message:
                'Seluruh file di dalam arsip cocok dengan checksum SHA-256 dan '
                'kompatibel dengan versi skema aplikasi.',
            tone: StatusTone.success,
          ),
          const SizedBox(height: 14),
          _ManifestSummaryRow(label: 'Nama File', value: verification.fileName),
          _ManifestSummaryRow(
            label: 'Ukuran File',
            value: _formatBytes(verification.fileSizeBytes),
          ),
          _ManifestSummaryRow(label: 'Tanggal Backup', value: createdText),
          _ManifestSummaryRow(
            label: 'Versi Skema DB',
            value: 'v${m.schemaVersion} (Kompatibel)',
          ),
          _ManifestSummaryRow(
            label: 'Jumlah Foto Produk',
            value: '${m.photoCount} foto',
          ),
          _ManifestSummaryRow(
            label: 'File Terverifikasi',
            value: '${verification.verifiedEntryCount} entri SHA-256',
          ),
          _ManifestSummaryRow(
            label: 'Enkripsi',
            value: verification.isEncrypted ? 'AES-256-GCM' : 'ZIP Standar',
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              SecondaryButton(
                label: 'Batal',
                onPressed: () => Navigator.of(context).pop(false),
              ),
              const SizedBox(width: 10),
              PrimaryButton(
                label: 'Ya, Pulihkan Data',
                icon: LucideIcons.rotateCcw,
                onPressed: () => Navigator.of(context).pop(true),
              ),
            ],
          ),
        ],
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final historyAsync = ref.watch(backupHistoryProvider);
    final autoSettingsAsync = ref.watch(autoBackupSettingsProvider);

    return ModuleScaffold(
      title: 'Backup & Restore',
      subtitle:
          'Pencadangan lokal ZIP (database + foto), checksum SHA-256, dan enkripsi AES-256',
      actions: [
        SecondaryButton(
          label: 'Restore Backup',
          icon: LucideIcons.rotateCcw,
          isLoading: _isRestoring,
          onPressed: _isBackingUp || _isRestoring
              ? null
              : () => _startRestoreFlow(),
        ),
      ],
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 900;
          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AppInfoBanner(
                  title: 'Keamanan Data & Privasi PIN',
                  message:
                      'Backup mencakup database SQLite bersih dan seluruh foto produk. '
                      'PIN aplikasi dan Kode Pemulihan TIDAK pernah disertakan ke dalam file backup.',
                  tone: StatusTone.info,
                ),
                const SizedBox(height: 16),
                if (isWide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 6, child: _buildManualBackupCard(context)),
                      const SizedBox(width: 16),
                      Expanded(
                        flex: 5,
                        child: Column(
                          children: [
                            _buildAutoBackupCard(context, autoSettingsAsync),
                            const SizedBox(height: 16),
                            _buildRestoreQuickCard(context),
                          ],
                        ),
                      ),
                    ],
                  )
                else ...[
                  _buildManualBackupCard(context),
                  const SizedBox(height: 16),
                  _buildAutoBackupCard(context, autoSettingsAsync),
                  const SizedBox(height: 16),
                  _buildRestoreQuickCard(context),
                ],
                const SizedBox(height: 20),
                _buildHistorySection(context, historyAsync),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildManualBackupCard(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  LucideIcons.databaseBackup,
                  color: AppBrandColors.coffeeBrown,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Backup Manual Lokal',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const StatusBadge(
                  label: 'SHA-256 Verified',
                  tone: StatusTone.success,
                  icon: LucideIcons.shieldCheck,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Buat arsip ZIP terverifikasi yang dapat disimpan di folder perangkat atau dipindahkan ke media penyimpanan lain.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: theme.colorScheme.outlineVariant),
              ),
              child: Row(
                children: [
                  const Icon(LucideIcons.folder, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Lokasi Penyimpanan',
                          style: theme.textTheme.labelSmall,
                        ),
                        Text(
                          _customDirectoryPath ??
                              'Folder Backup Internal Aplikasi (Default)',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  SecondaryButton(
                    label: 'Pilih Folder',
                    icon: LucideIcons.folderOpen,
                    onPressed: _isBackingUp ? null : _pickTargetDirectory,
                  ),
                  if (_customDirectoryPath != null) ...[
                    const SizedBox(width: 6),
                    AppIconActionButton(
                      icon: LucideIcons.x,
                      tooltip: 'Gunakan folder default',
                      onPressed: () =>
                          setState(() => _customDirectoryPath = null),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Enkripsi File Backup (AES-256-GCM)'),
              subtitle: const Text(
                'Lindungi arsip dengan kata sandi agar tidak dapat dibuka pihak lain.',
              ),
              value: _encryptBackup,
              onChanged: _isBackingUp
                  ? null
                  : (v) => setState(() => _encryptBackup = v),
            ),
            if (_encryptBackup) ...[
              const SizedBox(height: 10),
              AppInputField(
                controller: _passphraseCtrl,
                label: 'Kata Sandi Enkripsi (min. 6 karakter)',
                hintText: 'Masukkan kata sandi rahasia backup',
                obscureText: _obscurePassphrase,
                prefixIcon: LucideIcons.lock,
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassphrase ? LucideIcons.eye : LucideIcons.eyeOff,
                    size: 18,
                  ),
                  onPressed: () => setState(
                    () => _obscurePassphrase = !_obscurePassphrase,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              AppInputField(
                controller: _confirmPassphraseCtrl,
                label: 'Konfirmasi Kata Sandi Enkripsi',
                hintText: 'Ulangi kata sandi enkripsi',
                obscureText: _obscurePassphrase,
                prefixIcon: LucideIcons.lockKeyhole,
              ),
              const SizedBox(height: 8),
              const AppInfoBanner(
                title: 'Simpan Kata Sandi dengan Aman',
                message:
                    'Kata sandi backup tidak disimpan di aplikasi. Jika lupa, file terenkripsi tidak dapat didekripsi.',
                tone: StatusTone.warning,
              ),
            ],
            const SizedBox(height: 16),
            PrimaryButton(
              label: _encryptBackup
                  ? 'Buat Backup Terenkripsi (AES-256)'
                  : 'Buat Backup Sekarang',
              icon: _encryptBackup
                  ? LucideIcons.shieldCheck
                  : LucideIcons.download,
              isLoading: _isBackingUp,
              onPressed: _isBackingUp || _isRestoring ? null : _runManualBackup,
            ),
            if (_lastVerifiedResult != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: semantic.successContainer,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: semantic.success.withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          LucideIcons.circleCheck,
                          color: semantic.success,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Backup Terakhir Terverifikasi: ${_lastVerifiedResult!.fileName}',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: semantic.success,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Ukuran: ${_formatBytes(_lastVerifiedResult!.fileSizeBytes)} • '
                      'Foto: ${_lastVerifiedResult!.photoCount} • '
                      'SHA-256: ${_lastVerifiedResult!.archiveChecksumSha256.substring(0, 16)}…',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _lastVerifiedResult!.filePath,
                      style: theme.textTheme.labelSmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAutoBackupCard(
    BuildContext context,
    AsyncValue<AutoBackupSettings> settingsAsync,
  ) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: settingsAsync.when(
          loading: () => const AppLoadingState(
            message: 'Memuat pengaturan backup otomatis...',
          ),
          error: (e, _) => AppErrorState(
            message: 'Gagal memuat pengaturan auto-backup: $e',
            onRetry: () => ref.invalidate(autoBackupSettingsProvider),
          ),
          data: (settings) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(
                      LucideIcons.clock,
                      color: AppBrandColors.coffeeBrown,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Backup Otomatis Saat Aplikasi Aktif',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    StatusBadge(
                      label: settings.enabled ? 'Aktif' : 'Nonaktif',
                      tone: settings.enabled
                          ? StatusTone.success
                          : StatusTone.neutral,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Berjalan otomatis di folder internal aplikasi ketika aplikasi dibuka dan interval tercapai (maks. ${settings.retentionCount} file otomatis disimpan).',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Aktifkan Backup Otomatis'),
                  value: settings.enabled,
                  onChanged: (v) => _updateAutoBackup(
                    enabled: v,
                    intervalDays: settings.intervalDays,
                  ),
                ),
                const SizedBox(height: 8),
                Text('Interval Pencadangan', style: theme.textTheme.labelMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final days in const [1, 3, 7])
                      ChoiceChip(
                        label: Text(
                          days == 1 ? 'Setiap Hari' : 'Setiap $days Hari',
                        ),
                        selected: settings.intervalDays == days,
                        onSelected: (_) => _updateAutoBackup(
                          enabled: settings.enabled,
                          intervalDays: days,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  settings.lastAutoBackupAt == null
                      ? 'Auto-backup terakhir: Belum pernah berjalan'
                      : 'Auto-backup terakhir: ${DateFormatter.formatDateTime(settings.lastAutoBackupAt!)}',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                SecondaryButton(
                  label: 'Cek & Jalankan Jika Jatuh Tempo',
                  icon: LucideIcons.play,
                  onPressed: _isBackingUp || _isRestoring
                      ? null
                      : _triggerAutoBackupCheck,
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildRestoreQuickCard(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  LucideIcons.rotateCcw,
                  color: AppBrandColors.caramel,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Restore Data dari File Backup',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Memulihkan database dan foto produk dari arsip .clbackup atau .clbackup.enc. '
              'Setiap file diverifikasi checksum SHA-256 & versi skema sebelum diterapkan.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            SecondaryButton(
              label: 'Pilih File Backup untuk Restore',
              icon: LucideIcons.folderInput,
              isLoading: _isRestoring,
              onPressed: _isBackingUp || _isRestoring
                  ? null
                  : () => _startRestoreFlow(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHistorySection(
    BuildContext context,
    AsyncValue<List<BackupHistoryRecord>> historyAsync,
  ) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  LucideIcons.history,
                  color: AppBrandColors.coffeeBrown,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Riwayat Backup & Restore',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            historyAsync.when(
              loading: () => const AppLoadingState(
                message: 'Memuat riwayat backup...',
              ),
              error: (e, _) => AppErrorState(
                message: 'Gagal memuat riwayat backup: $e',
              ),
              data: (items) {
                if (items.isEmpty) {
                  return const AppEmptyState(
                    icon: LucideIcons.databaseBackup,
                    title: 'Belum Ada Riwayat Backup',
                    subtitle:
                        'Buat backup manual pertama Anda untuk melindungi seluruh data penjualan, keuangan, dan foto produk.',
                  );
                }

                return ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const Divider(height: 16),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final isRestore = item.action == 'restore';
                    final isFailed = item.status == 'failed';
                    final fileExists = !isFailed &&
                        !isRestore &&
                        File(item.filePath).existsSync();
                    final createdAt = DateTime.fromMillisecondsSinceEpoch(
                      item.createdAt,
                    );
                    final typeLabel = switch (item.backupType) {
                      'auto' => 'Otomatis',
                      'pre_restore' => 'Pra-Restore',
                      _ => 'Manual',
                    };

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          backgroundColor: isFailed
                              ? semantic.dangerContainer
                              : isRestore
                                  ? semantic.infoContainer
                                  : semantic.successContainer,
                          child: Icon(
                            isRestore
                                ? LucideIcons.rotateCcw
                                : item.isEncrypted
                                    ? LucideIcons.lock
                                    : LucideIcons.archive,
                            size: 18,
                            color: isFailed
                                ? semantic.danger
                                : isRestore
                                    ? semantic.info
                                    : semantic.success,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    item.fileName,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  StatusBadge(
                                    label: isRestore ? 'Restore' : typeLabel,
                                    tone: isRestore
                                        ? StatusTone.info
                                        : StatusTone.neutral,
                                  ),
                                  StatusBadge(
                                    label: isFailed
                                        ? 'Gagal'
                                        : item.status == 'verified'
                                            ? 'Terverifikasi'
                                            : 'Sukses',
                                    tone: isFailed
                                        ? StatusTone.danger
                                        : StatusTone.success,
                                  ),
                                  if (item.isEncrypted)
                                    const StatusBadge(
                                      label: 'AES-256',
                                      tone: StatusTone.warning,
                                      icon: LucideIcons.lock,
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${DateFormatter.formatDateTime(createdAt)} • '
                                '${_formatBytes(item.fileSizeBytes)} • '
                                'Skema v${item.schemaVersion}'
                                '${item.checksumSha256 != null ? ' • SHA-256: ${item.checksumSha256!.substring(0, 12)}…' : ''}',
                                style: theme.textTheme.bodySmall,
                              ),
                              if (item.errorMessage != null &&
                                  item.errorMessage!.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  item.errorMessage!,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: semantic.danger,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (fileExists)
                          AppIconActionButton(
                            icon: LucideIcons.rotateCcw,
                            tooltip: 'Restore dari file ini',
                            onPressed: _isBackingUp || _isRestoring
                                ? null
                                : () => _startRestoreFlow(
                                      presetFile: File(item.filePath),
                                    ),
                          ),
                      ],
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}

enum _PreRestoreChoice { backupFirst, continueDirectly }

class _BackupPassphraseForm extends StatefulWidget {
  const _BackupPassphraseForm({required this.filePath});

  final String filePath;

  @override
  State<_BackupPassphraseForm> createState() => _BackupPassphraseFormState();
}

class _BackupPassphraseFormState extends State<_BackupPassphraseForm> {
  final _ctrl = TextEditingController();
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final val = _ctrl.text.trim();
    if (val.isEmpty) {
      setState(() => _error = 'Masukkan kata sandi enkripsi backup.');
      return;
    }
    Navigator.of(context).pop(val);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.filePath,
          style: Theme.of(context).textTheme.bodySmall,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 12),
        AppInputField(
          controller: _ctrl,
          label: 'Kata Sandi Enkripsi',
          hintText: 'Masukkan kata sandi yang dipakai saat backup',
          obscureText: _obscure,
          prefixIcon: LucideIcons.lock,
          onFieldSubmitted: (_) => _submit(),
          suffixIcon: IconButton(
            icon: Icon(
              _obscure ? LucideIcons.eye : LucideIcons.eyeOff,
              size: 18,
            ),
            onPressed: () => setState(() => _obscure = !_obscure),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 6),
          Text(
            _error!,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: context.semanticColors.danger,
                ),
          ),
        ],
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            SecondaryButton(
              label: 'Batal',
              onPressed: () => Navigator.of(context).pop(),
            ),
            const SizedBox(width: 10),
            PrimaryButton(
              label: 'Buka & Verifikasi',
              icon: LucideIcons.lockOpen,
              onPressed: _submit,
            ),
          ],
        ),
      ],
    );
  }
}

class _ManifestSummaryRow extends StatelessWidget {
  const _ManifestSummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 145,
            child: Text(label, style: theme.textTheme.bodySmall),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}
