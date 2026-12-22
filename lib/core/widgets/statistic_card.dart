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

    final accent = theme.colorScheme.primary;
    final accentBg = semantic.brandWarmSurface;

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
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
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
                ),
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

/// Grid kartu responsif dan seimbang:
/// - Mobile (`< 600px`): 2 kotak sejajar per baris (jika jumlah ganjil, kartu terakhir melebar penuh agar simetris).
/// - Tablet/Desktop: membagi ruang merata hingga [desktopColumns] per baris tanpa sisa kosong di kanan.
class ResponsiveCardGrid extends StatelessWidget {
  const ResponsiveCardGrid({
    super.key,
    required this.children,
    this.mobileColumns = 2,
    this.desktopColumns = 4,
    this.spacing = AppSpacing.sm,
  });

  final List<Widget> children;
  final int mobileColumns;
  final int desktopColumns;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final cols = width < 600
            ? mobileColumns
            : width < 960
                ? (desktopColumns > 3 ? 3 : desktopColumns)
                : desktopColumns;
        final effectiveCols = cols.clamp(1, children.length);

        final rows = <List<Widget>>[];
        for (var i = 0; i < children.length; i += effectiveCols) {
          final end = (i + effectiveCols > children.length)
              ? children.length
              : i + effectiveCols;
          rows.add(children.sublist(i, end));
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var r = 0; r < rows.length; r++) ...[
              if (r > 0) SizedBox(height: spacing),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var c = 0; c < rows[r].length; c++) ...[
                      if (c > 0) SizedBox(width: spacing),
                      Expanded(child: rows[r][c]),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
