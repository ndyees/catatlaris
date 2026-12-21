import 'dart:async';

import 'package:catat_laris/app/theme/app_colors.dart';
import 'package:catat_laris/app/theme/app_spacing.dart';
import 'package:catat_laris/core/constants/app_constants.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/core/utils/validators.dart';
import 'package:catat_laris/core/widgets/design_system.dart';
import 'package:catat_laris/features/authentication/presentation/auth_controller.dart';
import 'package:catat_laris/features/authentication/presentation/pin_dialogs.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Halaman verifikasi PIN 6-digit dengan keypad sentuh + dukungan keyboard fisik,
/// countdown lockout otomatis, dan pemulihan offline via Kode Pemulihan (PRD §5.1).
class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  final FocusNode _keyboardFocusNode = FocusNode();
  String _pin = '';
  String? _errorMessage;
  bool _verifying = false;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _keyboardFocusNode.requestFocus();
        _startCountdownIfNeeded();
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _keyboardFocusNode.dispose();
    super.dispose();
  }

  void _startCountdownIfNeeded() {
    _countdownTimer?.cancel();
    final auth = ref.read(authControllerProvider);
    if (!auth.isLockedOut) return;

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final current = ref.read(authControllerProvider);
      if (!current.isLockedOut) {
        timer.cancel();
        setState(() => _errorMessage = null);
      } else {
        setState(() {});
      }
    });
  }

  Future<void> _appendDigit(String digit) async {
    final auth = ref.read(authControllerProvider);
    if (_verifying || auth.isLockedOut) return;
    if (_pin.length >= AppConstants.pinLength) return;

    setState(() {
      _pin += digit;
      _errorMessage = null;
    });

    if (_pin.length == AppConstants.pinLength) {
      await _submitPin();
    }
  }

  void _backspace() {
    if (_verifying || _pin.isEmpty) return;
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _errorMessage = null;
    });
  }

  void _clear() {
    if (_verifying || _pin.isEmpty) return;
    setState(() {
      _pin = '';
      _errorMessage = null;
    });
  }

  Future<void> _submitPin() async {
    setState(() => _verifying = true);
    try {
      final result =
          await ref.read(authControllerProvider.notifier).verifyAndUnlock(_pin);
      if (!mounted) return;
      if (!result.isValid) {
        setState(() {
          _pin = '';
          _errorMessage = 'PIN salah';
        });
        _startCountdownIfNeeded();
      }
    } on AppException {
      if (!mounted) return;
      setState(() {
        _pin = '';
        _errorMessage = 'PIN salah';
      });
    } finally {
      if (mounted) {
        setState(() => _verifying = false);
      }
    }
  }

  Future<void> _openRecoveryFlow() async {
    final recoveryController = TextEditingController();
    final newPinController = TextEditingController();
    final confirmPinController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    String? newRecoveryKey;

    await AppModal.show<void>(
      context,
      title: 'Pemulihan Lupa PIN',
      subtitle:
          'Masukkan Kode Pemulihan 16 karakter yang Anda catat saat aktivasi PIN.',
      body: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppInputField(
              label: 'Kode Pemulihan',
              controller: recoveryController,
              hintText: 'XXXX-XXXX-XXXX-XXXX',
              isRequired: true,
              prefixIcon: LucideIcons.keyRound,
              validator: (v) {
                final cleaned =
                    (v ?? '').replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
                if (cleaned.length != 16) {
                  return 'Masukkan 16 karakter Kode Pemulihan';
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.md),
            AppInputField(
              label: 'PIN Baru (6 digit)',
              controller: newPinController,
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
              label: 'Konfirmasi PIN Baru',
              controller: confirmPinController,
              hintText: 'Ulangi 6 digit PIN baru',
              isRequired: true,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: AppConstants.pinLength,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: (v) {
                if (v != newPinController.text) {
                  return 'Konfirmasi PIN tidak sama';
                }
                return AppValidators.pin(v);
              },
            ),
          ],
        ),
      ),
      actions: [
        SecondaryButton(
          label: 'Batal',
          onPressed: () => Navigator.of(context).pop(),
        ),
        PrimaryButton(
          label: 'Pulihkan & Atur PIN Baru',
          onPressed: () async {
            if (!formKey.currentState!.validate()) return;
            try {
              final nextKey = await ref
                  .read(authControllerProvider.notifier)
                  .recoverAndResetPin(
                    recoveryKey: recoveryController.text,
                    newPin: newPinController.text,
                  );
              newRecoveryKey = nextKey;
              if (mounted) {
                Navigator.of(context).pop();
              }
            } on AppException catch (e) {
              if (mounted) {
                AppSnackbar.showError(context, e.message);
              }
            }
          },
        ),
      ],
    );

    recoveryController.dispose();
    newPinController.dispose();
    confirmPinController.dispose();

    if (newRecoveryKey != null && mounted) {
      await showRecoveryKeyNoticeDialog(context, recoveryKey: newRecoveryKey!);
    }
  }

  void _handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) return;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.backspace) {
      _backspace();
      return;
    }
    final char = event.character;
    if (char != null && RegExp(r'^[0-9]$').hasMatch(char)) {
      unawaited(_appendDigit(char));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;
    final auth = ref.watch(authControllerProvider);
    final store = ref.watch(storeProfileProvider).value;
    final isLockedOut = auth.isLockedOut;
    final remainingSeconds = auth.remainingLockout.inSeconds;

    return KeyboardListener(
      focusNode: _keyboardFocusNode,
      onKeyEvent: _handleKeyEvent,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                      child: Image.asset(
                        'assets/images/logo.png',
                        width: 64,
                        height: 64,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          width: 64,
                          height: 64,
                          color: semantic.brandWarmSurface,
                          child: Icon(
                            LucideIcons.lock,
                            size: 32,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      store?.name ?? AppConstants.appName,
                      style: theme.textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    if (isLockedOut) ...[
                      const SizedBox(height: AppSpacing.lg),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.lg,
                          vertical: AppSpacing.lg,
                        ),
                        decoration: BoxDecoration(
                          color: semantic.brandWarmSurface,
                          borderRadius: BorderRadius.circular(
                            AppSpacing.radiusMd,
                          ),
                          border: Border.all(color: semantic.border),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${remainingSeconds + 1} detik',
                              style: theme.textTheme.displaySmall?.copyWith(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.w700,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            TextButton.icon(
                              onPressed: _openRecoveryFlow,
                              style: TextButton.styleFrom(
                                foregroundColor: theme.colorScheme.primary,
                              ),
                              icon: const Icon(LucideIcons.keyRound, size: 16),
                              label: const Text('Atau gunakan kode pemulihan'),
                            ),
                          ],
                        ),
                      ),
                    ] else ...[
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        'Masukkan PIN 6 digit untuk membuka aplikasi',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: semantic.textSecondary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(AppConstants.pinLength, (index) {
                          final filled = index < _pin.length;
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 120),
                            margin: const EdgeInsets.symmetric(horizontal: 8),
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: filled
                                  ? theme.colorScheme.primary
                                  : Colors.transparent,
                              border: Border.all(
                                color: theme.colorScheme.primary,
                                width: 2,
                              ),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (_verifying)
                        const Padding(
                          padding: EdgeInsets.symmetric(
                            vertical: AppSpacing.xs,
                          ),
                          child: SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.4),
                          ),
                        )
                      else if (_errorMessage != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.xs,
                          ),
                          decoration: BoxDecoration(
                            color: semantic.brandWarmSurface,
                            borderRadius: BorderRadius.circular(
                              AppSpacing.radiusSm,
                            ),
                            border: Border.all(color: semantic.border),
                          ),
                          child: Text(
                            _errorMessage!,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        )
                      else
                        const SizedBox(height: AppSpacing.md),
                      const SizedBox(height: AppSpacing.md),
                      _PinKeypad(
                        disabled: _verifying,
                        onDigit: _appendDigit,
                        onClear: _clear,
                        onBackspace: _backspace,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextButton.icon(
                        onPressed: _openRecoveryFlow,
                        icon: const Icon(LucideIcons.keyRound, size: 16),
                        label: const Text('Lupa PIN? Gunakan Kode Pemulihan'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PinKeypad extends StatelessWidget {
  const _PinKeypad({
    required this.disabled,
    required this.onDigit,
    required this.onClear,
    required this.onBackspace,
  });

  final bool disabled;
  final ValueChanged<String> onDigit;
  final VoidCallback onClear;
  final VoidCallback onBackspace;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final digit in row)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                    ),
                    child: _KeypadButton(
                      label: digit,
                      disabled: disabled,
                      onTap: () => onDigit(digit),
                    ),
                  ),
              ],
            ),
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
              child: _KeypadButton(
                label: 'C',
                disabled: disabled,
                onTap: onClear,
                subtle: true,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
              child: _KeypadButton(
                label: '0',
                disabled: disabled,
                onTap: () => onDigit('0'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
              child: _KeypadButton(
                icon: LucideIcons.delete,
                tooltip: 'Hapus satu digit',
                disabled: disabled,
                onTap: onBackspace,
                subtle: true,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _KeypadButton extends StatelessWidget {
  const _KeypadButton({
    this.label,
    this.icon,
    this.tooltip,
    required this.disabled,
    required this.onTap,
    this.subtle = false,
  });

  final String? label;
  final IconData? icon;
  final String? tooltip;
  final bool disabled;
  final VoidCallback onTap;
  final bool subtle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;

    final button = Material(
      color: subtle ? semantic.surfaceSubtle : theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        side: BorderSide(color: semantic.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        onTap: disabled ? null : onTap,
        child: SizedBox(
          width: 78,
          height: 58,
          child: Center(
            child: icon != null
                ? Icon(
                    icon,
                    size: 22,
                    color: disabled
                        ? semantic.textSecondary.withValues(alpha: 0.4)
                        : theme.colorScheme.onSurface,
                  )
                : Text(
                    label!,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: disabled
                          ? semantic.textSecondary.withValues(alpha: 0.4)
                          : theme.colorScheme.onSurface,
                    ),
                  ),
          ),
        ),
      ),
    );

    if (tooltip != null) {
      return Tooltip(message: tooltip!, child: button);
    }
    return button;
  }
}
