import 'package:catat_laris/app/theme/app_spacing.dart';
import 'package:catat_laris/app/theme/app_typography.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/utils/currency_formatter.dart';
import 'package:catat_laris/core/widgets/design_system.dart';
import 'package:catat_laris/features/pos/domain/pos_models.dart';
import 'package:catat_laris/features/products/domain/product_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class PosItemConfigurationResult {
  const PosItemConfigurationResult({
    this.variant,
    required this.modifiers,
    required this.quantity,
    required this.itemDiscountAmount,
    this.notes,
  });

  final ProductVariantRecord? variant;
  final List<SelectedModifier> modifiers;
  final int quantity;
  final int itemDiscountAmount;
  final String? notes;
}

/// Modal pemilihan varian, modifier, kuantitas, diskon item, dan catatan pesanan pada POS.
Future<PosItemConfigurationResult?> showPosVariantModifierDialog(
  BuildContext context, {
  required ProductRecord product,
  required List<ProductVariantRecord> variants,
  required List<ModifierGroupWithItems> modifierGroups,
}) {
  return AppModal.show<PosItemConfigurationResult>(
    context,
    title: product.name,
    subtitle: 'Pilih varian, tambahan (modifier), atau catatan item.',
    maxWidth: 560,
    body: _PosItemConfigBody(
      product: product,
      variants: variants,
      modifierGroups: modifierGroups,
    ),
  );
}

class _PosItemConfigBody extends StatefulWidget {
  const _PosItemConfigBody({
    required this.product,
    required this.variants,
    required this.modifierGroups,
  });

  final ProductRecord product;
  final List<ProductVariantRecord> variants;
  final List<ModifierGroupWithItems> modifierGroups;

  @override
  State<_PosItemConfigBody> createState() => _PosItemConfigBodyState();
}

class _PosItemConfigBodyState extends State<_PosItemConfigBody> {
  ProductVariantRecord? _selectedVariant;
  final Map<String, Set<String>> _selectedModifiersByGroup = {};
  int _quantity = 1;
  final _discountCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  String? _validationError;

  @override
  void initState() {
    super.initState();
    final activeVariants = widget.variants.where((v) => v.isActive).toList();
    if (activeVariants.isNotEmpty) {
      _selectedVariant = activeVariants.first;
    }
    for (final mg in widget.modifierGroups) {
      _selectedModifiersByGroup[mg.group.id] = {};
    }
  }

  @override
  void dispose() {
    _discountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  List<SelectedModifier> get _selectedModifiers {
    final list = <SelectedModifier>[];
    for (final mg in widget.modifierGroups) {
      final selectedIds = _selectedModifiersByGroup[mg.group.id] ?? {};
      for (final item in mg.items) {
        if (selectedIds.contains(item.id)) {
          list.add(
            SelectedModifier(
              modifierItemId: item.id,
              name: item.name,
              priceDelta: item.priceDelta,
              costDelta: item.costDelta,
            ),
          );
        }
      }
    }
    return list;
  }

  int get _unitPrice =>
      _selectedVariant?.sellingPrice ?? widget.product.sellingPrice;

  int get _modifierPrice =>
      _selectedModifiers.fold(0, (sum, m) => sum + m.priceDelta);

  int get _discountAmount => CurrencyFormatter.parse(_discountCtrl.text) ?? 0;

  int get _estimatedSubtotal {
    final gross = (_unitPrice + _modifierPrice) * _quantity;
    return (gross - _discountAmount).clamp(0, gross);
  }

  void _toggleModifier(ModifierGroupWithItems mg, ModifierGroupItemRecord item) {
    setState(() {
      _validationError = null;
      final selected = _selectedModifiersByGroup.putIfAbsent(
        mg.group.id,
        () => {},
      );
      if (selected.contains(item.id)) {
        selected.remove(item.id);
      } else {
        if (mg.group.maxSelection == 1) {
          selected
            ..clear()
            ..add(item.id);
        } else if (selected.length < mg.group.maxSelection) {
          selected.add(item.id);
        } else {
          _validationError =
              'Maksimal ${mg.group.maxSelection} pilihan untuk "${mg.group.name}".';
        }
      }
    });
  }

  void _confirm() {
    for (final mg in widget.modifierGroups) {
      final count = (_selectedModifiersByGroup[mg.group.id] ?? {}).length;
      if (mg.group.isRequired && count < (mg.group.minSelection > 0 ? mg.group.minSelection : 1)) {
        setState(() {
          _validationError = 'Pilihan "${mg.group.name}" wajib dipilih.';
        });
        return;
      }
    }

    Navigator.of(context).pop(
      PosItemConfigurationResult(
        variant: _selectedVariant,
        modifiers: _selectedModifiers,
        quantity: _quantity,
        itemDiscountAmount: _discountAmount,
        notes: _notesCtrl.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final activeVariants = widget.variants.where((v) => v.isActive).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_validationError != null) ...[
          AppInfoBanner(
            tone: StatusTone.danger,
            message: _validationError!,
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (activeVariants.isNotEmpty) ...[
          Text('Pilih Varian', style: theme.textTheme.titleSmall),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final v in activeVariants)
                ChoiceChip(
                  label: Text(
                    '${v.name} • ${CurrencyFormatter.format(v.sellingPrice)}',
                  ),
                  selected: _selectedVariant?.id == v.id,
                  onSelected: (_) => setState(() => _selectedVariant = v),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        for (final mg in widget.modifierGroups) ...[
          Row(
            children: [
              Expanded(
                child: Text(mg.group.name, style: theme.textTheme.titleSmall),
              ),
              StatusBadge(
                label: mg.group.isRequired
                    ? 'Wajib • Maks ${mg.group.maxSelection}'
                    : 'Opsional • Maks ${mg.group.maxSelection}',
                tone: mg.group.isRequired ? StatusTone.warning : StatusTone.neutral,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final item in mg.items.where((i) => i.isActive))
                FilterChip(
                  label: Text(
                    item.priceDelta > 0
                        ? '${item.name} (+${CurrencyFormatter.format(item.priceDelta)})'
                        : item.name,
                  ),
                  selected: (_selectedModifiersByGroup[mg.group.id] ?? {})
                      .contains(item.id),
                  onSelected: (_) => _toggleModifier(mg, item),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        Row(
          children: [
            Expanded(
              child: Text('Kuantitas', style: theme.textTheme.titleSmall),
            ),
            AppIconActionButton(
              icon: LucideIcons.minus,
              tooltip: 'Kurangi',
              onPressed:
                  _quantity > 1 ? () => setState(() => _quantity--) : null,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Text(
                '$_quantity',
                style: AppTypography.moneyStyle(context, fontSize: 18),
              ),
            ),
            AppIconActionButton(
              icon: LucideIcons.plus,
              tooltip: 'Tambah',
              onPressed: () => setState(() => _quantity++),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCurrencyInputField(
          label: 'Diskon Item (Opsional)',
          controller: _discountCtrl,
          onAmountChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppInputField(
          label: 'Catatan Item (Opsional)',
          controller: _notesCtrl,
          hintText: 'Contoh: Less sugar, tanpa sambal',
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Subtotal Item', style: theme.textTheme.labelSmall),
                  Text(
                    CurrencyFormatter.format(_estimatedSubtotal),
                    style: AppTypography.moneyStyle(
                      context,
                      fontSize: 18,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ),
            SecondaryButton(
              label: 'Batal',
              onPressed: () => Navigator.of(context).pop(),
            ),
            const SizedBox(width: AppSpacing.xs),
            PrimaryButton(
              label: 'Tambahkan',
              icon: LucideIcons.shoppingCart,
              onPressed: _confirm,
            ),
          ],
        ),
      ],
    );
  }
}
