import 'dart:io';

import 'package:catat_laris/app/theme/app_colors.dart';
import 'package:catat_laris/app/theme/app_spacing.dart';
import 'package:catat_laris/app/theme/app_typography.dart';
import 'package:catat_laris/core/utils/currency_formatter.dart';
import 'package:catat_laris/core/widgets/status_badge.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Kartu produk cepat untuk modul Kasir (POS) dan Katalog Produk.
///
/// Produk dengan `trackStock == false` tidak pernah dibatasi penjualannya (PRD §7).
class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.name,
    required this.sellingPrice,
    required this.onTap,
    this.categoryName,
    this.imageFilePath,
    this.trackStock = false,
    this.currentStock = 0,
    this.minStock = 0,
    this.unit = 'pcs',
    this.hasCostPrice = true,
    this.hasVariantsOrModifiers = false,
    this.cartQuantity = 0,
    this.isActive = true,
    this.allowNegativeStock = false,
    this.onLongPress,
  });

  final String name;
  final int sellingPrice;
  final VoidCallback? onTap;
  final String? categoryName;
  final String? imageFilePath;
  final bool trackStock;
  final int currentStock;
  final int minStock;
  final String unit;
  final bool hasCostPrice;
  final bool hasVariantsOrModifiers;
  final int cartQuantity;
  final bool isActive;
  final bool allowNegativeStock;
  final VoidCallback? onLongPress;

  bool get _isOutOfStock =>
      trackStock && currentStock <= 0 && !allowNegativeStock;

  bool get _isLowStock =>
      trackStock && currentStock > 0 && currentStock <= minStock;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;
    final canTap = isActive && !_isOutOfStock && onTap != null;

    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        side: BorderSide(
          color: cartQuantity > 0 ? theme.colorScheme.primary : semantic.border,
          width: cartQuantity > 0 ? 1.8 : 1,
        ),
      ),
      child: InkWell(
        onTap: canTap ? onTap : null,
        onLongPress: onLongPress,
        child: Opacity(
          opacity: isActive && !_isOutOfStock ? 1 : 0.6,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _ProductImage(
                      imageFilePath: imageFilePath,
                      warmSurface: semantic.brandWarmSurface,
                      iconColor: theme.colorScheme.primary,
                    ),
                    if (cartQuantity > 0)
                      Positioned(
                        top: AppSpacing.xs,
                        right: AppSpacing.xs,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xs,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary,
                            borderRadius: BorderRadius.circular(
                              AppSpacing.radiusSm,
                            ),
                          ),
                          child: Text(
                            '$cartQuantity',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: theme.colorScheme.onPrimary,
                              fontWeight: FontWeight.w700,
                              fontFeatures: AppTypography.tabularNumbers,
                            ),
                          ),
                        ),
                      ),
                    if (hasVariantsOrModifiers)
                      Positioned(
                        bottom: AppSpacing.xs,
                        left: AppSpacing.xs,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surface.withValues(
                              alpha: 0.92,
                            ),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Opsi tersedia',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (categoryName != null && categoryName!.isNotEmpty) ...[
                      Text(
                        categoryName!,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: semantic.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                    ],
                    Text(
                      name,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        CurrencyFormatter.format(sellingPrice),
                        style: AppTypography.moneyStyle(
                          context,
                          fontSize: 15,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                    if (!isActive ||
                        _isOutOfStock ||
                        _isLowStock ||
                        trackStock ||
                        !hasCostPrice) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (!isActive)
                            const StatusBadge(
                              label: 'Nonaktif',
                              tone: StatusTone.neutral,
                              compact: true,
                            ),
                          if (_isOutOfStock)
                            const StatusBadge(
                              label: 'Habis',
                              tone: StatusTone.danger,
                              icon: LucideIcons.packageX,
                              compact: true,
                            )
                          else if (_isLowStock)
                            StatusBadge(
                              label: 'Sisa $currentStock',
                              tone: StatusTone.warning,
                              icon: LucideIcons.triangleAlert,
                              compact: true,
                            )
                          else if (trackStock)
                            StatusBadge(
                              label: 'Stok $currentStock',
                              tone: StatusTone.neutral,
                              compact: true,
                            ),
                          if (!hasCostPrice)
                            const StatusBadge(
                              label: 'Modal kosong',
                              tone: StatusTone.info,
                              compact: true,
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductImage extends StatelessWidget {
  const _ProductImage({
    required this.imageFilePath,
    required this.warmSurface,
    required this.iconColor,
  });

  final String? imageFilePath;
  final Color warmSurface;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    if (imageFilePath != null && imageFilePath!.isNotEmpty) {
      final file = File(imageFilePath!);
      if (file.existsSync()) {
        return Image.file(
          file,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _placeholder(),
        );
      }
    }
    return _placeholder();
  }

  Widget _placeholder() {
    return ColoredBox(
      color: warmSurface,
      child: Center(
        child: Icon(
          LucideIcons.utensilsCrossed,
          size: 30,
          color: iconColor.withValues(alpha: 0.65),
        ),
      ),
    );
  }
}
