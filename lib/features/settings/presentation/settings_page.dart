import 'package:catat_laris/app/theme/app_colors.dart';
import 'package:catat_laris/app/theme/app_spacing.dart';
import 'package:catat_laris/app/theme/theme_provider.dart';
import 'package:catat_laris/core/constants/app_constants.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/core/utils/id_generator.dart';
import 'package:catat_laris/core/utils/validators.dart';
import 'package:catat_laris/core/widgets/design_system.dart';
import 'package:catat_laris/features/authentication/presentation/auth_controller.dart';
import 'package:catat_laris/features/authentication/presentation/pin_dialogs.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

final _allPaymentMethodsProvider =
    StreamProvider<List<PaymentMethodRecord>>((ref) {
  return ref.watch(salesDaoProvider).watchPaymentMethods(activeOnly: false);
});

/// Halaman Pengaturan lengkap: Profil Toko, Keamanan PIN & Auto-Lock,
/// Metode Pembayaran Kustom, dan Tampilan Aplikasi.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;
    final themeMode = ref.watch(themeModeProvider);
    final auth = ref.watch(authControllerProvider);
    final storeAsync = ref.watch(storeProfileProvider);
    final methodsAsync = ref.watch(_allPaymentMethodsProvider);

    return ModuleScaffold(
      title: 'Pengaturan',
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: ListView(
            children: [
              // 1. Profil Usaha (terhubung langsung ke tabel store_profile)
              _StoreProfileSection(storeAsync: storeAsync),
              const SizedBox(height: AppSpacing.md),

              // 2. Keamanan PIN & Auto-Lock (PRD §5.1)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            LucideIcons.shieldCheck,
                            size: 20,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(
                              'Keamanan PIN Aplikasi',
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                          StatusBadge(
                            label: auth.isPinEnabled ? 'Aktif' : 'Nonaktif',
                            tone: auth.isPinEnabled
                                ? StatusTone.success
                                : StatusTone.neutral,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (!auth.isPinEnabled)
                        PrimaryButton(
                          label: 'Aktifkan PIN Keamanan',
                          icon: LucideIcons.lock,
                          onPressed: () => showSetupPinDialog(context, ref),
                        )
                      else ...[
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: [
                            PrimaryButton(
                              label: 'Kunci Sekarang',
                              icon: LucideIcons.lock,
                              onPressed: () => ref
                                  .read(authControllerProvider.notifier)
                                  .lockNow(),
                            ),
                            SecondaryButton(
                              label: 'Ganti PIN',
                              icon: LucideIcons.keyRound,
                              onPressed: () =>
                                  showChangePinDialog(context, ref),
                            ),
                            SecondaryButton(
                              label: 'Buat Kode Pemulihan Baru',
                              icon: LucideIcons.refreshCw,
                              onPressed: () async {
                                final pin = await showVerifyCurrentPinDialog(
                                  context,
                                  title: 'Buat Kode Pemulihan Baru',
                                  subtitle:
                                      'Kode Pemulihan lama akan diganti. Verifikasi PIN Anda.',
                                  confirmLabel: 'Buat Kode Baru',
                                );
                                if (pin == null || !context.mounted) return;
                                try {
                                  final nextKey = await ref
                                      .read(authControllerProvider.notifier)
                                      .regenerateRecoveryKey(pin);
                                  if (context.mounted) {
                                    await showRecoveryKeyNoticeDialog(
                                      context,
                                      recoveryKey: nextKey,
                                    );
                                  }
                                } on AppException catch (e) {
                                  if (context.mounted) {
                                    AppSnackbar.showError(context, e.message);
                                  }
                                }
                              },
                            ),
                            SecondaryButton(
                              label: 'Nonaktifkan PIN',
                              icon: LucideIcons.lockOpen,
                              onPressed: () async {
                                final pin = await showVerifyCurrentPinDialog(
                                  context,
                                  title: 'Nonaktifkan Keamanan PIN',
                                  subtitle:
                                      'Masukkan PIN saat ini untuk menonaktifkan kunci aplikasi.',
                                  confirmLabel: 'Nonaktifkan',
                                  isDestructive: true,
                                );
                                if (pin == null || !context.mounted) return;
                                try {
                                  await ref
                                      .read(authControllerProvider.notifier)
                                      .disablePin(pin);
                                  if (context.mounted) {
                                    AppSnackbar.showSuccess(
                                      context,
                                      'Keamanan PIN dinonaktifkan.',
                                    );
                                  }
                                } on AppException catch (e) {
                                  if (context.mounted) {
                                    AppSnackbar.showError(context, e.message);
                                  }
                                }
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        const Divider(),
                        const SizedBox(height: AppSpacing.sm),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Penguncian Otomatis (Auto-Lock)',
                                style: theme.textTheme.titleSmall,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surface,
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.radiusSm,
                                ),
                                border: Border.all(color: semantic.border),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<int>(
                                  value: const [0, 1, 5, 15, 30]
                                          .contains(auth.autoLockMinutes)
                                      ? auth.autoLockMinutes
                                      : 5,
                                  focusColor: Colors.transparent,
                                  borderRadius: BorderRadius.circular(
                                    AppSpacing.radiusSm,
                                  ),
                                  items: const [
                                    DropdownMenuItem(
                                      value: 1,
                                      child: Text('1 menit'),
                                    ),
                                    DropdownMenuItem(
                                      value: 5,
                                      child: Text('5 menit'),
                                    ),
                                    DropdownMenuItem(
                                      value: 15,
                                      child: Text('15 menit'),
                                    ),
                                    DropdownMenuItem(
                                      value: 30,
                                      child: Text('30 menit'),
                                    ),
                                    DropdownMenuItem(
                                      value: 0,
                                      child: Text('Nonaktif'),
                                    ),
                                  ],
                                  onChanged: (value) {
                                    FocusManager.instance.primaryFocus
                                        ?.unfocus();
                                    if (value == null) return;
                                    ref
                                        .read(authControllerProvider.notifier)
                                        .setAutoLockMinutes(value);
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // 3. Metode Pembayaran (PRD §4.2)
              _PaymentMethodsSection(methodsAsync: methodsAsync),
              const SizedBox(height: AppSpacing.md),

              // 4. Tampilan Aplikasi
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            LucideIcons.palette,
                            size: 20,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Text(
                            'Tampilan Aplikasi',
                            style: theme.textTheme.titleMedium,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      SegmentedButton<ThemeMode>(
                        segments: const [
                          ButtonSegment(
                            value: ThemeMode.light,
                            label: Text('Terang'),
                            icon: Icon(LucideIcons.sun, size: 16),
                          ),
                          ButtonSegment(
                            value: ThemeMode.dark,
                            label: Text('Gelap'),
                            icon: Icon(LucideIcons.moon, size: 16),
                          ),
                          ButtonSegment(
                            value: ThemeMode.system,
                            label: Text('Sistem'),
                            icon: Icon(LucideIcons.monitor, size: 16),
                          ),
                        ],
                        selected: {themeMode},
                        onSelectionChanged: (selection) {
                          ref
                              .read(themeModeProvider.notifier)
                              .setThemeMode(selection.first);
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Card(
                child: ListTile(
                  leading: Icon(
                    LucideIcons.info,
                    color: semantic.textSecondary,
                  ),
                  title: const Text(AppConstants.appName),
                  subtitle: const Text('Versi ${AppConstants.appVersion}'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StoreProfileSection extends ConsumerWidget {
  const _StoreProfileSection({required this.storeAsync});

  final AsyncValue<StoreProfileRecord?> storeAsync;

  Future<void> _openEditDialog(
    BuildContext context,
    WidgetRef ref,
    StoreProfileRecord? store,
  ) async {
    final nameCtrl = TextEditingController(text: store?.name ?? '');
    final typeCtrl = TextEditingController(text: store?.businessType ?? '');
    final phoneCtrl = TextEditingController(text: store?.phone ?? '');
    final addressCtrl = TextEditingController(text: store?.address ?? '');
    final footerCtrl = TextEditingController(text: store?.receiptFooter ?? '');
    final formKey = GlobalKey<FormState>();

    await AppModal.show<void>(
      context,
      title: 'Ubah Profil Toko',
      subtitle: 'Informasi ini ditampilkan pada Dashboard dan struk transaksi.',
      body: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppInputField(
              label: 'Nama Usaha / Toko',
              controller: nameCtrl,
              isRequired: true,
              hintText: 'Contoh: Kedai Kopi Nusantara',
              validator: (v) =>
                  AppValidators.requiredText(v, fieldName: 'Nama usaha'),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppInputField(
              label: 'Jenis Usaha Kuliner',
              controller: typeCtrl,
              hintText: 'Warung Makan, Kedai Kopi, Bakery, dll.',
            ),
            const SizedBox(height: AppSpacing.sm),
            AppInputField(
              label: 'Nomor Telepon / WhatsApp',
              controller: phoneCtrl,
              hintText: '08xxxxxxxxxx',
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppInputField(
              label: 'Alamat Usaha',
              controller: addressCtrl,
              maxLines: 2,
              hintText: 'Jl. Merdeka No. 10, Kota...',
            ),
            const SizedBox(height: AppSpacing.sm),
            AppInputField(
              label: 'Catatan Footer Struk',
              controller: footerCtrl,
              maxLines: 2,
              hintText: 'Terima kasih telah berbelanja!',
            ),
          ],
        ),
      ),
      actions: [
        Builder(
          builder: (modalContext) => SecondaryButton(
            label: 'Batal',
            onPressed: () => Navigator.of(modalContext).pop(),
          ),
        ),
        Builder(
          builder: (modalContext) => PrimaryButton(
            label: 'Simpan Profil',
            icon: LucideIcons.check,
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              await ref.read(appDatabaseProvider).updateStoreProfile(
                    StoreProfilesCompanion(
                      name: Value(nameCtrl.text.trim()),
                      businessType: Value(
                        typeCtrl.text.trim().isEmpty
                            ? null
                            : typeCtrl.text.trim(),
                      ),
                      phone: Value(
                        phoneCtrl.text.trim().isEmpty
                            ? null
                            : phoneCtrl.text.trim(),
                      ),
                      address: Value(
                        addressCtrl.text.trim().isEmpty
                            ? null
                            : addressCtrl.text.trim(),
                      ),
                      receiptFooter: Value(
                        footerCtrl.text.trim().isEmpty
                            ? null
                            : footerCtrl.text.trim(),
                      ),
                    ),
                  );
              if (modalContext.mounted) {
                Navigator.of(modalContext).pop();
              }
              if (context.mounted) {
                AppSnackbar.showSuccess(context, 'Profil toko diperbarui.');
              }
            },
          ),
        ),
      ],
    );

    nameCtrl.dispose();
    typeCtrl.dispose();
    phoneCtrl.dispose();
    addressCtrl.dispose();
    footerCtrl.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: storeAsync.when(
          data: (store) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    LucideIcons.store,
                    size: 20,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      'Profil Toko',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  SecondaryButton(
                    label: 'Ubah',
                    icon: LucideIcons.pencil,
                    onPressed: () => _openEditDialog(context, ref, store),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                (store?.name.trim().isNotEmpty ?? false)
                    ? store!.name
                    : 'Belum diisi',
                style: theme.textTheme.titleLarge,
              ),
              if (store?.businessType != null)
                Text(store!.businessType!, style: theme.textTheme.bodySmall),
              if (store?.address != null && store!.address!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(store.address!, style: theme.textTheme.bodyMedium),
              ],
              if (store?.phone != null && store!.phone!.isNotEmpty)
                Text(store.phone!, style: theme.textTheme.bodySmall),
            ],
          ),
          loading: () => const AppSkeletonBox(height: 72),
          error: (e, _) => AppErrorState(message: e.toString()),
        ),
      ),
    );
  }
}

class _PaymentMethodsSection extends ConsumerWidget {
  const _PaymentMethodsSection({required this.methodsAsync});

  final AsyncValue<List<PaymentMethodRecord>> methodsAsync;

  Future<void> _addMethod(BuildContext context, WidgetRef ref) async {
    final nameCtrl = TextEditingController();
    var selectedType = 'other';
    final formKey = GlobalKey<FormState>();

    await AppModal.show<void>(
      context,
      title: 'Tambah Metode Pembayaran',
      body: StatefulBuilder(
        builder: (modalCtx, setModalState) => Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppInputField(
                label: 'Nama Metode',
                controller: nameCtrl,
                hintText: 'Contoh: GoPay, OVO, Debit BCA',
                isRequired: true,
                validator: (v) =>
                    AppValidators.requiredText(v, fieldName: 'Nama metode'),
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<String>(
                initialValue: selectedType,
                decoration: const InputDecoration(labelText: 'Tipe'),
                items: const [
                  DropdownMenuItem(value: 'cash', child: Text('Tunai')),
                  DropdownMenuItem(
                    value: 'bank_transfer',
                    child: Text('Transfer Bank'),
                  ),
                  DropdownMenuItem(value: 'qris', child: Text('QRIS')),
                  DropdownMenuItem(value: 'other', child: Text('Lainnya')),
                ],
                onChanged: (v) {
                  if (v != null) setModalState(() => selectedType = v);
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        Builder(
          builder: (modalContext) => SecondaryButton(
            label: 'Batal',
            onPressed: () => Navigator.of(modalContext).pop(),
          ),
        ),
        Builder(
          builder: (modalContext) => PrimaryButton(
            label: 'Tambah',
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              await ref.read(salesDaoProvider).insertPaymentMethod(
                    PaymentMethodsCompanion.insert(
                      id: IdGenerator.newId(),
                      name: nameCtrl.text.trim(),
                      type: selectedType,
                      sortOrder: const Value(10),
                      createdAt: DateTime.now().millisecondsSinceEpoch,
                    ),
                  );
              if (modalContext.mounted) {
                Navigator.of(modalContext).pop();
              }
              if (context.mounted) {
                AppSnackbar.showSuccess(
                  context,
                  'Metode pembayaran ditambahkan.',
                );
              }
            },
          ),
        ),
      ],
    );

    nameCtrl.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  LucideIcons.creditCard,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    'Metode Pembayaran',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                SecondaryButton(
                  label: 'Tambah',
                  icon: LucideIcons.plus,
                  onPressed: () => _addMethod(context, ref),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            methodsAsync.when(
              data: (methods) => Column(
                children: [
                  for (final m in methods)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(m.name),
                      value: m.isActive,
                      onChanged: m.isDefault
                          ? null
                          : (active) {
                              ref.read(salesDaoProvider).updatePaymentMethod(
                                    m.id,
                                    PaymentMethodsCompanion(
                                      isActive: Value(active),
                                    ),
                                  );
                            },
                    ),
                ],
              ),
              loading: () => const AppSkeletonBox(height: 60),
              error: (e, _) => AppErrorState(message: e.toString()),
            ),
          ],
        ),
      ),
    );
  }
}
