import 'package:catat_laris/app/theme/app_colors.dart';
import 'package:catat_laris/app/theme/app_spacing.dart';
import 'package:catat_laris/core/constants/app_constants.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/core/utils/validators.dart';
import 'package:catat_laris/core/widgets/design_system.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Halaman awal untuk pengguna baru mengisi nama toko sebelum memulai aplikasi.
class StoreSetupScreen extends ConsumerStatefulWidget {
  const StoreSetupScreen({super.key});

  @override
  ConsumerState<StoreSetupScreen> createState() => _StoreSetupScreenState();
}

class _StoreSetupScreenState extends ConsumerState<StoreSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  bool _isSaving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final storeName = _nameCtrl.text.trim();
    setState(() => _isSaving = true);
    try {
      final db = ref.read(appDatabaseProvider);
      await db.updateStoreProfile(
        StoreProfilesCompanion(
          name: Value(storeName),
        ),
      );
      await db.upsertSetting(AppSettingKeys.onboardingCompleted, 'true');
      ref.invalidate(storeProfileProvider);
    } catch (e) {
      if (mounted) {
        AppSnackbar.showError(context, 'Gagal menyimpan nama toko: $e');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: ClipRRect(
                            borderRadius:
                                BorderRadius.circular(AppSpacing.radiusMd),
                            child: Image.asset(
                              'assets/images/logo.png',
                              width: 68,
                              height: 68,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                width: 68,
                                height: 68,
                                color: AppBrandColors.warmCream,
                                alignment: Alignment.center,
                                child: const Icon(
                                  LucideIcons.store,
                                  color: AppBrandColors.darkBrown,
                                  size: 32,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'Selamat Datang di ${AppConstants.appName}',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Masukkan nama toko atau usaha Anda untuk mulai menggunakan aplikasi.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: semantic.textSecondary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        AppInputField(
                          label: 'Nama Toko / Usaha',
                          controller: _nameCtrl,
                          hintText: 'Contoh: Warung Kopi Nusantara',
                          prefixIcon: LucideIcons.store,
                          isRequired: true,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _submit(),
                          validator: (v) => AppValidators.requiredText(
                            v,
                            fieldName: 'Nama toko',
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        PrimaryButton(
                          label: 'Mulai Aplikasi',
                          icon: LucideIcons.arrowRight,
                          isLoading: _isSaving,
                          onPressed: _isSaving ? null : _submit,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
