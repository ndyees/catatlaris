import 'package:catat_laris/app/theme/app_colors.dart';
import 'package:catat_laris/app/theme/app_spacing.dart';
import 'package:catat_laris/app/theme/app_typography.dart';
import 'package:catat_laris/core/utils/currency_formatter.dart';
import 'package:catat_laris/core/widgets/status_badge.dart';
import 'package:material_ui/material_ui.dart';

/// Kartu metrik KPI untuk Dashboard dan Rekap Keuangan.
/// Mendukung mode sembunyikan nominal keuangan (PRD §4.1) & angka tabular.
class StatisticCard extends StatelessWidget {
  const StatisticCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.subtitle,
    this.tone = StatusTone.neutral,
    this.badgeLabel,
    this.isMoney = false,
    this.hideAmount = false,
    this.onTap,
  });

  factory StatisticCard.currency({
    Key? key,
    required String label,
    required int amount,
    required IconData icon,
    String? subtitle,
    StatusTone tone = StatusTone.neutral,
    String? badgeLabel,
    bool hideAmount = false,
    VoidCallback? onTap,
  }) {
    return StatisticCard(
      key: key,
      label: label,
      value: CurrencyFormatter.format(amount, hidden: hideAmount),
      icon: icon,
      subtitle: subtitle,
      tone: tone,
      badgeLabel: badgeLabel,
      isMoney: true,
      hideAmount: hideAmount,
      onTap: onTap,
    );
  }

  final String label;
  final String value;
  final IconData icon;
  final String? subtitle;
  final StatusTone tone;
  final String? badgeLabel;
  final bool isMoney;
  final bool hideAmount;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;

    final (Color accent, Color accentBg) = switch (tone) {
      StatusTone.success => (semantic.success, semantic.successContainer),
      StatusTone.warning => (semantic.warning, semantic.warningContainer),
      StatusTone.danger => (semantic.danger, semantic.dangerContainer),
      StatusTone.info => (semantic.info, semantic.infoContainer),
      StatusTone.neutral => (
          theme.colorScheme.primary,
          theme.colorScheme.primaryContainer,
        ),
    };

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: accentBg,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                    child: Icon(icon, size: 19, color: accent),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      label,
                      style: theme.textTheme.labelMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (badgeLabel != null)
                    StatusBadge(
                      label: badgeLabel!,
                      tone: tone,
                      compact: true,
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                value,
                style: isMoney
                    ? AppTypography.moneyStyle(
                        context,
                        fontSize: 20,
                        color: theme.colorScheme.onSurface,
                      )
                    : theme.textTheme.headlineMedium?.copyWith(
                        fontFeatures: AppTypography.tabularNumbers,
                      ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  subtitle!,
                  style: theme.textTheme.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
