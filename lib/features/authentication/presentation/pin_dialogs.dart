import 'package:catat_laris/app/theme/app_spacing.dart';
import 'package:catat_laris/core/constants/app_constants.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/core/utils/validators.dart';
import 'package:catat_laris/core/widgets/design_system.dart';
import 'package:catat_laris/features/authentication/presentation/auth_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Menampilkan dialog Kode Pemulihan 16 karakter sekali tampil agar pemilik usaha
/// mencatatnya secara offline (PRD §5.1 Aturan 6).
Future<void> showRecoveryKeyNoticeDialog(
  BuildContext context, {
  required String recoveryKey,
}) {
  return AppModal.show<void>(
    context,
    title: 'Simpan Kode Pemulihan Anda',
    subtitle:
        'Kode ini hanya ditampilkan sekali dan TIDAK disimpan di dalam file backup.',
    barrierDismissible: false,
    body: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AppInfoBanner(
          tone: StatusTone.warning,
          title: 'Catat di Tempat Aman',
          message:
              'Jika suatu saat Anda lupa PIN, gunakan kode ini untuk memulihkan '
              'akses tanpa menghapus data transaksi usaha Anda.',
        ),
        const SizedBox(height: AppSpacing.md),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          child: SelectableText(
            recoveryKey,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  letterSpacing: 1.8,
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        SecondaryButton(
          label: 'Salin Kode Pemulihan',
          icon: LucideIcons.copy,
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: recoveryKey));
            if (context.mounted) {
              AppSnackbar.showInfo(
                context,
                'Kode Pemulihan disalin ke clipboard.',
              );
            }
          },
        ),
      ],
    ),
    actions: [
      Builder(
        builder: (modalContext) => PrimaryButton(
          label: 'Saya Sudah Mencatatnya',
          icon: LucideIcons.check,
          onPressed: () => Navigator.of(modalContext).pop(),
        ),
      ),
    ],
  );
}

/// Dialog pembuatan PIN baru 6-digit dengan konfirmasi.
Future<void> showSetupPinDialog(BuildContext context, WidgetRef ref) async {
  final generatedRecoveryKey = await AppModal.show<String>(
    context,
    title: 'Aktifkan Keamanan PIN',
    subtitle: 'Buat PIN 6 digit untuk melindungi data kasir dan keuangan usaha.',
    body: const _SetupPinFormBody(),
  );

  if (generatedRecoveryKey != null && context.mounted) {
    AppSnackbar.showSuccess(context, 'Keamanan PIN berhasil diaktifkan.');
    await showRecoveryKeyNoticeDialog(
      context,
      recoveryKey: generatedRecoveryKey,
    );
  }
}

class _SetupPinFormBody extends ConsumerStatefulWidget {
  const _SetupPinFormBody();

  @override
  ConsumerState<_SetupPinFormBody> createState() => _SetupPinFormBodyState();
}

class _SetupPinFormBodyState extends ConsumerState<_SetupPinFormBody> {
  final _formKey = GlobalKey<FormState>();
  final _pinController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _pinController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final recoveryKey = await ref
          .read(authControllerProvider.notifier)
          .setupPin(_pinController.text);
      if (mounted) {
        Navigator.of(context).pop(recoveryKey);
      }
    } on AppException catch (e) {
      if (mounted) {
        AppSnackbar.showError(context, e.message);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppInputField(
            label: 'PIN Baru (6 digit)',
            controller: _pinController,
            hintText: 'Masukkan 6 digit angka',
            isRequired: true,
            obscureText: true,
            keyboardType: TextInputType.number,
            maxLength: AppConstants.pinLength,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            validator: AppValidators.pin,
          ),
          const SizedBox(height: AppSpacing.sm),
          AppInputField(
            label: 'Konfirmasi PIN',
            controller: _confirmController,
            hintText: 'Ulangi 6 digit PIN',
            isRequired: true,
            obscureText: true,
            keyboardType: TextInputType.number,
            maxLength: AppConstants.pinLength,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            validator: (v) {
              if (v != _pinController.text) {
                return 'Konfirmasi PIN tidak cocok';
              }
              return AppValidators.pin(v);
            },
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              SecondaryButton(
                label: 'Batal',
                onPressed: () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: AppSpacing.xs),
              PrimaryButton(
                label: 'Simpan PIN',
                icon: LucideIcons.shieldCheck,
                isLoading: _saving,
                onPressed: _submit,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Dialog penggantian PIN (wajib verifikasi PIN lama sesuai PRD §5.1 Aturan 4).
Future<void> showChangePinDialog(BuildContext context, WidgetRef ref) {
  return AppModal.show<void>(
    context,
    title: 'Ganti PIN Aplikasi',
    subtitle: 'Masukkan PIN saat ini sebelum menentukan PIN baru.',
    body: const _ChangePinFormBody(),
  );
}

class _ChangePinFormBody extends ConsumerStatefulWidget {
  const _ChangePinFormBody();

  @override
  ConsumerState<_ChangePinFormBody> createState() => _ChangePinFormBodyState();
}

class _ChangePinFormBodyState extends ConsumerState<_ChangePinFormBody> {
  final _formKey = GlobalKey<FormState>();
  final _oldPinController = TextEditingController();
  final _newPinController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _oldPinController.dispose();
    _newPinController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref.read(authControllerProvider.notifier).changePin(
            currentPin: _oldPinController.text,
            newPin: _newPinController.text,
          );
      if (mounted) {
        AppSnackbar.showSuccess(context, 'PIN berhasil diperbarui.');
        Navigator.of(context).pop();
      }
    } on AppException catch (e) {
      if (mounted) {
        AppSnackbar.showError(context, e.message);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppInputField(
            label: 'PIN Saat Ini',
            controller: _oldPinController,
            hintText: '6 digit PIN lama',
            isRequired: true,
            obscureText: true,
            keyboardType: TextInputType.number,
            maxLength: AppConstants.pinLength,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            validator: AppValidators.pin,
          ),
          const SizedBox(height: AppSpacing.sm),
          AppInputField(
            label: 'PIN Baru (6 digit)',
            controller: _newPinController,
            hintText: '6 digit PIN baru',
            isRequired: true,
            obscureText: true,
            keyboardType: TextInputType.number,
            maxLength: AppConstants.pinLength,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            validator: AppValidators.pin,
          ),
          const SizedBox(height: AppSpacing.sm),
          AppInputField(
            label: 'Konfirmasi PIN Baru',
            controller: _confirmController,
            hintText: 'Ulangi 6 digit PIN baru',
            isRequired: true,
            obscureText: true,
            keyboardType: TextInputType.number,
            maxLength: AppConstants.pinLength,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            validator: (v) {
              if (v != _newPinController.text) {
                return 'Konfirmasi PIN tidak cocok';
              }
              return AppValidators.pin(v);
            },
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              SecondaryButton(
                label: 'Batal',
                onPressed: () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: AppSpacing.xs),
              PrimaryButton(
                label: 'Perbarui PIN',
                isLoading: _saving,
                onPressed: _submit,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Dialog verifikasi PIN tunggal (untuk menonaktifkan PIN atau membuat Kode Pemulihan baru).
Future<String?> showVerifyCurrentPinDialog(
  BuildContext context, {
  required String title,
  required String subtitle,
  required String confirmLabel,
  bool isDestructive = false,
}) {
  return AppModal.show<String>(
    context,
    title: title,
    subtitle: subtitle,
    body: _VerifyPinFormBody(
      confirmLabel: confirmLabel,
      isDestructive: isDestructive,
    ),
  );
}

class _VerifyPinFormBody extends StatefulWidget {
  const _VerifyPinFormBody({
    required this.confirmLabel,
    required this.isDestructive,
  });

  final String confirmLabel;
  final bool isDestructive;

  @override
  State<_VerifyPinFormBody> createState() => _VerifyPinFormBodyState();
}

class _VerifyPinFormBodyState extends State<_VerifyPinFormBody> {
  final _formKey = GlobalKey<FormState>();
  final _pinController = TextEditingController();

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppInputField(
            label: 'PIN Saat Ini',
            controller: _pinController,
            hintText: 'Masukkan 6 digit PIN',
            isRequired: true,
            obscureText: true,
            keyboardType: TextInputType.number,
            maxLength: AppConstants.pinLength,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            validator: AppValidators.pin,
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              SecondaryButton(
                label: 'Batal',
                onPressed: () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: AppSpacing.xs),
              PrimaryButton(
                label: widget.confirmLabel,
                isDestructive: widget.isDestructive,
                onPressed: () {
                  if (!_formKey.currentState!.validate()) return;
                  Navigator.of(context).pop(_pinController.text);
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
