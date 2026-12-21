import 'package:catat_laris/app/theme/app_colors.dart';
import 'package:catat_laris/app/theme/app_spacing.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

enum StatusTone {
  success,
  warning,
  danger,
  info,
  neutral,
}

/// Badge status semantik yang selalu memadukan warna, ikon opsional, dan label
/// agar informasi tidak bergantung pada warna saja (WCAG aksesibilitas).
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    required this.tone,
    this.icon,
    this.compact = false,
  });

  factory StatusBadge.paymentStatus(String status) {
    return switch (status) {
      'paid' => const StatusBadge(
          label: 'Lunas',
          tone: StatusTone.success,
          icon: LucideIcons.circleCheck,
        ),
      'partial' => const StatusBadge(
          label: 'Sebagian',
          tone: StatusTone.warning,
          icon: LucideIcons.clock,
        ),
      'unpaid' => const StatusBadge(
          label: 'Belum Lunas',
          tone: StatusTone.danger,
          icon: LucideIcons.circleAlert,
        ),
      'refunded' => const StatusBadge(
          label: 'Refund',
          tone: StatusTone.info,
          icon: LucideIcons.rotateCcw,
        ),
      _ => StatusBadge(
          label: status,
          tone: StatusTone.neutral,
        ),
    };
  }

  final String label;
  final StatusTone tone;
  final IconData? icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;

    final (Color fg, Color bg) = switch (tone) {
      StatusTone.success => (
          theme.colorScheme.primary,
          semantic.brandWarmSurface,
        ),
      StatusTone.warning => (
          theme.colorScheme.secondary,
          semantic.brandWarmSurface,
        ),
      StatusTone.danger => (
          theme.colorScheme.primary,
          semantic.surfaceSubtle,
        ),
      StatusTone.info => (
          theme.colorScheme.primary,
          semantic.brandWarmSurface,
        ),
      StatusTone.neutral => (
          semantic.textSecondary,
          semantic.surfaceSubtle,
        ),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? AppSpacing.xs : AppSpacing.sm - 2,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: compact ? 12 : 14, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: (compact
                      ? theme.textTheme.labelSmall
                      : theme.textTheme.labelMedium)
                  ?.copyWith(
                color: fg,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
