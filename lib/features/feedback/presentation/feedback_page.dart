import 'dart:io';

import 'package:catat_laris/app/theme/app_colors.dart';
import 'package:catat_laris/app/theme/app_spacing.dart';
import 'package:catat_laris/core/constants/app_constants.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/core/services/file_storage_service.dart';
import 'package:catat_laris/core/utils/date_formatter.dart';
import 'package:catat_laris/core/widgets/design_system.dart';
import 'package:catat_laris/features/feedback/data/feedback_repository.dart';
import 'package:catat_laris/features/feedback/domain/feedback_models.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Menu Utama 5: Kritik & Saran (PRD v1.1 §4.6).
///
/// - Memerlukan koneksi internet untuk mengirim ke backend Supabase.
/// - Menampilkan status koneksi yang jelas saat offline.
/// - Draf dapat disimpan secara lokal di SQLite (`feedback_drafts`) dan dikirim ulang kapan saja.
class FeedbackPage extends ConsumerStatefulWidget {
  const FeedbackPage({super.key});

  @override
  ConsumerState<FeedbackPage> createState() => _FeedbackPageState();
}

class _FeedbackPageState extends ConsumerState<FeedbackPage> {
  final _formKey = GlobalKey<FormState>();
  final _subjectCtrl = TextEditingController();
  final _descCtrl = TextEditingController();

  FeedbackCategory _category = FeedbackCategory.suggestion;
  String? _editingDraftId;
  String? _selectedScreenshotSourcePath;
  String? _existingScreenshotRelPath;
  bool _isBusy = false;

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _resetForm() {
    setState(() {
      _editingDraftId = null;
      _category = FeedbackCategory.suggestion;
      _subjectCtrl.clear();
      _descCtrl.clear();
      _selectedScreenshotSourcePath = null;
      _existingScreenshotRelPath = null;
    });
  }

  void _loadDraftIntoForm(FeedbackDraftRecord draft) {
    setState(() {
      _editingDraftId = draft.id;
      _category = FeedbackCategory.fromValue(draft.category);
      _subjectCtrl.text = draft.subject == '(Tanpa Judul)' ? '' : draft.subject;
      _descCtrl.text = draft.description;
      _selectedScreenshotSourcePath = null;
      _existingScreenshotRelPath = draft.screenshotPath;
    });
    AppSnackbar.showInfo(context, 'Draf dimuat ke formulir.');
  }

  Future<void> _pickScreenshot() async {
    try {
      final picked = await FilePicker.pickFiles(
        dialogTitle: 'Pilih Screenshot Lampiran (Opsional)',
        type: FileType.image,
      );
      if (picked.isNotEmpty && picked.first.path != null && mounted) {
        setState(() {
          _selectedScreenshotSourcePath = picked.first.path;
          _existingScreenshotRelPath = null;
        });
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.showError(context, 'Gagal memilih screenshot: $e');
      }
    }
  }

  Future<void> _saveDraftOnly() async {
    setState(() => _isBusy = true);
    try {
      await ref.read(feedbackRepositoryProvider).saveDraft(
            id: _editingDraftId,
            category: _category,
            subject: _subjectCtrl.text,
            description: _descCtrl.text,
            screenshotSourcePath: _selectedScreenshotSourcePath,
            existingScreenshotRelativePath: _existingScreenshotRelPath,
          );
      if (!mounted) return;
      _resetForm();
      AppSnackbar.showSuccess(
        context,
        'Draf disimpan secara lokal. Anda dapat mengirimnya kapan saja saat online.',
      );
    } on AppException catch (e) {
      if (mounted) AppSnackbar.showWarning(context, e.message);
    } catch (e) {
      if (mounted) AppSnackbar.showError(context, 'Gagal menyimpan draf: $e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _submitOnline() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isBusy = true);
    try {
      await ref.read(feedbackRepositoryProvider).submitFeedback(
            draftId: _editingDraftId,
            category: _category,
            subject: _subjectCtrl.text,
            description: _descCtrl.text,
            screenshotSourcePath: _selectedScreenshotSourcePath,
            existingScreenshotRelativePath: _existingScreenshotRelPath,
          );
      if (!mounted) return;
      _resetForm();
      ref.invalidate(feedbackConnectivityProvider);
      AppSnackbar.showSuccess(
        context,
        'Terima kasih! Masukan Anda berhasil dikirim ke pengembang.',
      );
    } on AppException catch (e) {
      if (!mounted) return;
      ref.invalidate(feedbackConnectivityProvider);
      if (e is NetworkAppException) {
        AppSnackbar.showWarning(context, e.message);
      } else {
        AppSnackbar.showError(context, e.message);
      }
    } catch (e) {
      if (mounted) AppSnackbar.showError(context, 'Gagal mengirim masukan: $e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _resendDraft(FeedbackDraftRecord draft) async {
    setState(() => _isBusy = true);
    try {
      await ref.read(feedbackRepositoryProvider).resendDraft(draft);
      if (!mounted) return;
      ref.invalidate(feedbackConnectivityProvider);
      AppSnackbar.showSuccess(context, 'Masukan berhasil dikirim.');
    } on AppException catch (e) {
      if (mounted) AppSnackbar.showWarning(context, e.message);
    } catch (e) {
      if (mounted) AppSnackbar.showError(context, 'Gagal mengirim ulang: $e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _deleteDraft(FeedbackDraftRecord draft) async {
    final ok = await AppConfirmationDialog.show(
      context,
      title: 'Hapus Catatan Masukan?',
      message: 'Catatan "${draft.subject}" akan dihapus dari daftar lokal perangkat ini.',
      confirmLabel: 'Hapus',
      isDestructive: true,
    );
    if (!ok || !mounted) return;
    await ref.read(feedbackRepositoryProvider).deleteDraft(draft);
    if (_editingDraftId == draft.id) {
      _resetForm();
    }
    if (mounted) {
      AppSnackbar.showInfo(context, 'Catatan masukan dihapus.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final connectivityAsync = ref.watch(feedbackConnectivityProvider);
    final draftsAsync = ref.watch(feedbackDraftsProvider);
    final remoteClient = ref.watch(feedbackRemoteClientProvider);
    final isOnline = connectivityAsync.value ?? false;

    return ModuleScaffold(
      title: 'Kritik & Saran',
      subtitle:
          'Sampaikan masukan untuk pengembangan Catat Laris (pengiriman memerlukan internet)',
      actions: [
        SecondaryButton(
          label: 'Cek Koneksi',
          icon: LucideIcons.refreshCw,
          onPressed: () => ref.invalidate(feedbackConnectivityProvider),
        ),
      ],
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 920;
          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildConnectivityBanner(
                  context,
                  connectivityAsync: connectivityAsync,
                  isSupabaseConfigured: remoteClient.isConfigured,
                ),
                const SizedBox(height: AppSpacing.md),
                if (isWide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 6,
                        child: _buildFormCard(context, isOnline: isOnline),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        flex: 5,
                        child: _buildDraftHistoryCard(context, draftsAsync),
                      ),
                    ],
                  )
                else ...[
                  _buildFormCard(context, isOnline: isOnline),
                  const SizedBox(height: AppSpacing.md),
                  _buildDraftHistoryCard(context, draftsAsync),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildConnectivityBanner(
    BuildContext context, {
    required AsyncValue<bool> connectivityAsync,
    required bool isSupabaseConfigured,
  }) {
    final isOnline = connectivityAsync.value ?? false;
    if (connectivityAsync.isLoading) {
      return const AppInfoBanner(
        title: 'Memeriksa Koneksi Internet...',
        message:
            'Modul Kritik & Saran memerlukan internet untuk pengiriman. Seluruh fitur usaha lainnya tetap berjalan 100% offline.',
        tone: StatusTone.info,
      );
    }

    if (!isOnline) {
      return const AppInfoBanner(
        title: 'Perangkat Sedang Offline',
        message:
            'Pengiriman Kritik & Saran memerlukan koneksi internet. Anda tetap dapat menulis dan menyimpannya sebagai draf lokal untuk dikirim nanti.',
        tone: StatusTone.warning,
        icon: LucideIcons.wifiOff,
      );
    }

    if (!isSupabaseConfigured) {
      return const AppInfoBanner(
        title: 'Mode Draf Lokal (Konfigurasi Server Belum Aktif)',
        message:
            'Koneksi internet terdeteksi, namun konfigurasi server Supabase (--dart-define) belum diatur pada build ini. Simpan masukan sebagai draf lokal terlebih dahulu.',
        tone: StatusTone.info,
        icon: LucideIcons.serverOff,
      );
    }

    return const AppInfoBanner(
      title: 'Terhubung ke Internet — Siap Mengirim',
      message:
          'Masukan Anda akan dikirim dengan aman ke server pengembang beserta metadata versi aplikasi dan platform.',
      tone: StatusTone.success,
      icon: LucideIcons.wifi,
    );
  }

  Widget _buildFormCard(BuildContext context, {required bool isOnline}) {
    final theme = Theme.of(context);
    final platform = resolveFeedbackPlatformName();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    LucideIcons.messageSquarePlus,
                    color: AppBrandColors.coffeeBrown,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      _editingDraftId == null
                          ? 'Formulir Masukan Baru'
                          : 'Edit Draf Masukan',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (_editingDraftId != null)
                    TextButton(
                      onPressed: _isBusy ? null : _resetForm,
                      child: const Text('Batal Edit'),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Kategori Masukan', style: theme.textTheme.labelLarge),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final cat in FeedbackCategory.values)
                    ChoiceChip(
                      label: Text(cat.label),
                      selected: _category == cat,
                      onSelected: _isBusy
                          ? null
                          : (_) => setState(() => _category = cat),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              AppInputField(
                controller: _subjectCtrl,
                label: 'Judul Singkat',
                hintText: 'Contoh: Tambah shortcut cetak struk di halaman kasir',
                isRequired: true,
                maxLength: 160,
                validator: (val) {
                  final clean = (val ?? '').trim();
                  if (clean.length < 3) {
                    return 'Judul minimal 3 karakter.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              AppInputField(
                controller: _descCtrl,
                label: 'Deskripsi Lengkap',
                hintText:
                    'Ceritakan detail kendala, saran perbaikan, atau fitur yang Anda butuhkan...',
                isRequired: true,
                minLines: 4,
                maxLines: 7,
                maxLength: 4000,
                validator: (val) {
                  final clean = (val ?? '').trim();
                  if (clean.length < 10) {
                    return 'Deskripsi minimal 10 karakter agar mudah dipahami.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              _buildScreenshotPickerRow(context),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  const StatusBadge(
                    label: 'Versi v${AppConstants.appVersion}',
                    tone: StatusTone.neutral,
                    icon: LucideIcons.tag,
                  ),
                  StatusBadge(
                    label: 'Platform: ${platform.toUpperCase()}',
                    tone: StatusTone.neutral,
                    icon: LucideIcons.monitorSmartphone,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                alignment: WrapAlignment.end,
                children: [
                  SecondaryButton(
                    label: 'Simpan Draf Lokal',
                    icon: LucideIcons.save,
                    onPressed: _isBusy ? null : _saveDraftOnly,
                  ),
                  PrimaryButton(
                    label: isOnline
                        ? 'Kirim Masukan'
                        : 'Kirim (Simpan Draf jika Offline)',
                    icon: LucideIcons.send,
                    isLoading: _isBusy,
                    onPressed: _isBusy ? null : _submitOnline,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildScreenshotPickerRow(BuildContext context) {
    final theme = Theme.of(context);
    final hasScreenshot = _selectedScreenshotSourcePath != null ||
        _existingScreenshotRelPath != null;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.image, size: 18),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: hasScreenshot
                ? _ScreenshotPreviewLabel(
                    absolutePath: _selectedScreenshotSourcePath,
                    relativePath: _existingScreenshotRelPath,
                  )
                : Text(
                    'Lampiran Screenshot (Opsional)',
                    style: theme.textTheme.bodySmall,
                  ),
          ),
          SecondaryButton(
            label: hasScreenshot ? 'Ganti' : 'Pilih Gambar',
            icon: LucideIcons.paperclip,
            onPressed: _isBusy ? null : _pickScreenshot,
          ),
          if (hasScreenshot) ...[
            const SizedBox(width: 6),
            AppIconActionButton(
              icon: LucideIcons.x,
              tooltip: 'Hapus lampiran',
              onPressed: () => setState(() {
                _selectedScreenshotSourcePath = null;
                _existingScreenshotRelPath = null;
              }),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDraftHistoryCard(
    BuildContext context,
    AsyncValue<List<FeedbackDraftRecord>> draftsAsync,
  ) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  LucideIcons.history,
                  color: AppBrandColors.coffeeBrown,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    'Draf Lokal & Riwayat Kirim',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            draftsAsync.when(
              loading: () => const AppLoadingState(
                message: 'Memuat draf masukan...',
              ),
              error: (e, _) => AppErrorState(
                message: 'Gagal memuat draf masukan: $e',
              ),
              data: (items) {
                if (items.isEmpty) {
                  return const AppEmptyState(
                    icon: LucideIcons.messageSquareText,
                    title: 'Belum Ada Draf atau Riwayat',
                    subtitle:
                        'Masukan yang Anda simpan sebagai draf maupun yang sudah dikirim akan tampil di sini.',
                  );
                }

                return ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const Divider(height: 16),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final cat = FeedbackCategory.fromValue(item.category);
                    final updatedAt = DateTime.fromMillisecondsSinceEpoch(
                      item.updatedAt,
                    );
                    final (label, tone) = switch (item.status) {
                      'sent' => ('Terkirim', StatusTone.success),
                      'sending' => ('Mengirim...', StatusTone.info),
                      'failed' => ('Gagal Kirim', StatusTone.danger),
                      _ => ('Draf Lokal', StatusTone.warning),
                    };

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: [
                                      StatusBadge(
                                        label: cat.label,
                                        tone: StatusTone.neutral,
                                        compact: true,
                                      ),
                                      StatusBadge(
                                        label: label,
                                        tone: tone,
                                        compact: true,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    item.subject,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    item.description,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${DateFormatter.formatDateTime(updatedAt)} • v${item.appVersion} (${item.platform})',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: semantic.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (item.status != 'sent') ...[
                              AppIconActionButton(
                                icon: LucideIcons.pencil,
                                tooltip: 'Edit draf',
                                onPressed: _isBusy
                                    ? null
                                    : () => _loadDraftIntoForm(item),
                              ),
                              AppIconActionButton(
                                icon: LucideIcons.send,
                                tooltip: 'Kirim sekarang',
                                onPressed: _isBusy
                                    ? null
                                    : () => _resendDraft(item),
                              ),
                            ],
                            AppIconActionButton(
                              icon: LucideIcons.trash2,
                              tooltip: 'Hapus',
                              onPressed:
                                  _isBusy ? null : () => _deleteDraft(item),
                            ),
                          ],
                        ),
                        if (item.errorMessage != null &&
                            item.errorMessage!.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            item.errorMessage!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: item.status == 'failed'
                                  ? semantic.danger
                                  : semantic.warning,
                            ),
                          ),
                        ],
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
}

class _ScreenshotPreviewLabel extends ConsumerWidget {
  const _ScreenshotPreviewLabel({
    required this.absolutePath,
    required this.relativePath,
  });

  final String? absolutePath;
  final String? relativePath;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (absolutePath != null) {
      return _buildRow(context, File(absolutePath!));
    }
    return FutureBuilder<String?>(
      future: ref.read(fileStorageServiceProvider).resolveRelativePath(
            relativePath,
          ),
      builder: (context, snapshot) {
        final path = snapshot.data;
        if (path == null) {
          return const Text('Lampiran tersimpan');
        }
        return _buildRow(context, File(path));
      },
    );
  }

  Widget _buildRow(BuildContext context, File file) {
    final name = file.uri.pathSegments.isEmpty
        ? file.path
        : file.uri.pathSegments.last;
    return Row(
      children: [
        if (file.existsSync())
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Image.file(
              file,
              width: 36,
              height: 36,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const Icon(LucideIcons.image, size: 18),
            ),
          ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
      ],
    );
  }
}
