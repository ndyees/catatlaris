import 'package:catat_laris/app/theme/app_colors.dart';
import 'package:catat_laris/app/theme/app_spacing.dart';
import 'package:catat_laris/core/widgets/status_badge.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Utilitas notifikasi Snackbar semantik yang konsisten di seluruh aplikasi.
abstract final class AppSnackbar {
  static void showSuccess(BuildContext context, String message) {
    _show(context, message: message, tone: StatusTone.success);
  }

  static void showError(BuildContext context, String message) {
    _show(context, message: message, tone: StatusTone.danger);
  }

  static void showWarning(BuildContext context, String message) {
    _show(context, message: message, tone: StatusTone.warning);
  }

  static void showInfo(BuildContext context, String message) {
    _show(context, message: message, tone: StatusTone.info);
  }

  static void _show(
    BuildContext context, {
    required String message,
    required StatusTone tone,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    final semantic = context.semanticColors;
    final theme = Theme.of(context);
    final (Color bg, Color fg, IconData icon) = switch (tone) {
      StatusTone.success => (
          semantic.success,
          Colors.white,
          LucideIcons.circleCheck,
        ),
      StatusTone.warning => (
          semantic.warning,
          Colors.white,
          LucideIcons.triangleAlert,
        ),
      StatusTone.danger => (
          semantic.danger,
          Colors.white,
          LucideIcons.circleAlert,
        ),
      StatusTone.info => (
          semantic.info,
          Colors.white,
          LucideIcons.info,
        ),
      StatusTone.neutral => (
          theme.colorScheme.inverseSurface,
          theme.colorScheme.onInverseSurface,
          LucideIcons.info,
        ),
    };

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: bg,
          content: Row(
            children: [
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  message,
                  style: theme.textTheme.bodyMedium?.copyWith(color: fg),
                ),
              ),
            ],
          ),
        ),
      );
  }
}
