import 'package:catat_laris/app/router/app_routes.dart';
import 'package:catat_laris/app/theme/app_colors.dart';
import 'package:catat_laris/app/theme/app_spacing.dart';
import 'package:catat_laris/app/theme/app_typography.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/core/utils/currency_formatter.dart';
import 'package:catat_laris/core/widgets/design_system.dart';
import 'package:catat_laris/features/pos/domain/pos_models.dart';
import 'package:catat_laris/features/pos/presentation/cart_controller.dart';
import 'package:catat_laris/features/pos/presentation/pos_checkout_dialog.dart';
import 'package:catat_laris/features/pos/presentation/pos_variant_modifier_dialog.dart';
import 'package:catat_laris/features/products/domain/product_models.dart';
import 'package:catat_laris/features/products/presentation/product_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

final _posSearchProvider = NotifierProvider<_PosSearchNotifier, String>(
  _PosSearchNotifier.new,
);

class _PosSearchNotifier extends Notifier<String> {
  @override
  String build() => '';

  void set(String value) => state = value;
}

final _posCategoryProvider = NotifierProvider<_PosCategoryNotifier, String?>(
  _PosCategoryNotifier.new,
);

class _PosCategoryNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String? value) => state = value;
}

final _posProductsStreamProvider = StreamProvider<List<ProductRecord>>((ref) {
  final search = ref.watch(_posSearchProvider);
  final categoryId = ref.watch(_posCategoryProvider);
  return ref.watch(productRepositoryProvider).watchProducts(
        searchQuery: search,
        categoryId: categoryId,
        activeOnly: true,
      );
});

final _inventorySettingsStreamProvider =
    StreamProvider<InventorySettingRecord?>((ref) {
  return ref.watch(operationsDaoProvider).watchInventorySettings();
});

/// Menu Utama 2: Kasir (Point of Sale) — cepat, responsif desktop split-view
/// & mobile catalog + floating cart bar (PRD §4.2).
class PosPage extends ConsumerWidget {
  const PosPage({super.key});

  Future<void> _onProductTap(
    BuildContext context,
    WidgetRef ref,
    ProductRecord product,
  ) async {
    final catalogDao = ref.read(catalogDaoProvider);
    final variants = await catalogDao.getVariantsForProduct(product.id);
    final groups = await catalogDao.getModifierGroupsForProduct(product.id);

    final activeVariants = variants.where((v) => v.isActive).toList();
    final activeGroups = <ModifierGroupWithItems>[];
    for (final g in groups.where((g) => g.isActive)) {
      final items = await catalogDao.getModifierItemsForGroup(g.id);
      if (items.any((i) => i.isActive)) {
        activeGroups.add(ModifierGroupWithItems(group: g, items: items));
      }
    }

    if (activeVariants.isEmpty && activeGroups.isEmpty) {
      ref.read(cartControllerProvider.notifier).addItem(product: product);
      return;
    }

    if (!context.mounted) return;
    final config = await showPosVariantModifierDialog(
      context,
      product: product,
      variants: activeVariants,
      modifierGroups: activeGroups,
    );
    if (config == null) return;

    ref.read(cartControllerProvider.notifier).addItem(
          product: product,
          variant: config.variant,
          modifiers: config.modifiers,
          quantity: config.quantity,
          itemDiscountAmount: config.itemDiscountAmount,
          notes: config.notes,
        );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartControllerProvider);

    return ModuleScaffold(
      title: 'Kasir (POS)',
      subtitle: 'Pilih menu, atur keranjang, dan catat pembayaran',
      padding: EdgeInsets.zero,
      actions: [
        SecondaryButton(
          label: 'Riwayat',
          icon: LucideIcons.receiptText,
          onPressed: () => context.go(AppRoutes.transactions),
        ),
        const SizedBox(width: AppSpacing.xs),
      ],
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 768;

          if (isWide) {
            return Row(
              children: [
                Expanded(
                  flex: 7,
                  child: _PosCatalogPane(
                    onProductTap: (p) => _onProductTap(context, ref, p),
                  ),
                ),
                const VerticalDivider(width: 1),
                const SizedBox(
                  width: 370,
                  child: _PosCartPanel(),
                ),
              ],
            );
          }

          return Column(
            children: [
              Expanded(
                child: _PosCatalogPane(
                  onProductTap: (p) => _onProductTap(context, ref, p),
                ),
              ),
              if (!cart.isEmpty) _MobileCartBar(cart: cart),
            ],
          );
        },
      ),
    );
  }
}

class _PosCatalogPane extends ConsumerWidget {
  const _PosCatalogPane({required this.onProductTap});

  final ValueChanged<ProductRecord> onProductTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final productsAsync = ref.watch(_posProductsStreamProvider);
    final categories = (ref.watch(categoriesStreamProvider).value ?? [])
        .where((c) => c.isActive)
        .toList();
    final selectedCatId = ref.watch(_posCategoryProvider);
    final cart = ref.watch(cartControllerProvider);
    final allowNegative =
        ref.watch(_inventorySettingsStreamProvider).value?.allowNegativeStock ??
            false;
    final categoryNames = {for (final c in categories) c.id: c.name};

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSearchField(
            hintText: 'Cari menu atau SKU...',
            onChanged: (v) => ref.read(_posSearchProvider.notifier).set(v),
          ),
          if (categories.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xs),
                    child: ChoiceChip(
                      label: const Text('Semua'),
                      selected: selectedCatId == null,
                      onSelected: (_) =>
                          ref.read(_posCategoryProvider.notifier).set(null),
                    ),
                  ),
                  for (final cat in categories)
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.xs),
                      child: ChoiceChip(
                        label: Text(cat.name),
                        selected: selectedCatId == cat.id,
                        onSelected: (_) =>
                            ref.read(_posCategoryProvider.notifier).set(cat.id),
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Expanded(
            child: productsAsync.when(
              loading: () => const AppLoadingState(message: 'Memuat katalog...'),
              error: (e, _) => AppErrorState(message: e.toString()),
              data: (products) {
                if (products.isEmpty) {
                  return AppEmptyState(
                    icon: LucideIcons.utensilsCrossed,
                    title: 'Belum ada produk aktif',
                    subtitle:
                        'Tambahkan menu pada halaman Produk & Kategori untuk mulai mencatat transaksi.',
                    actionLabel: 'Kelola Produk',
                    onAction: () => context.go(AppRoutes.products),
                  );
                }

                return LayoutBuilder(
                  builder: (ctx, box) {
                    final crossAxisCount = box.maxWidth >= 900
                        ? 4
                        : box.maxWidth >= 560
                            ? 3
                            : 2;

                    return GridView.builder(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: crossAxisCount,
                        crossAxisSpacing: AppSpacing.sm,
                        mainAxisSpacing: AppSpacing.sm,
                        childAspectRatio: 0.78,
                      ),
                      itemCount: products.length,
                      itemBuilder: (_, index) {
                        final p = products[index];
                        return ProductCard(
                          name: p.name,
                          sellingPrice: p.sellingPrice,
                          categoryName:
                              p.categoryId != null ? categoryNames[p.categoryId!] : null,
                          trackStock: p.trackStock,
                          currentStock: p.currentStock,
                          minStock: p.minStock,
                          unit: p.unit,
                          hasCostPrice: p.costPrice != null,
                          cartQuantity: cart.quantityForProduct(p.id),
                          isActive: p.isActive,
                          allowNegativeStock: allowNegative,
                          onTap: () => onProductTap(p),
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PosCartPanel extends ConsumerWidget {
  const _PosCartPanel({this.inBottomSheet = false});

  final bool inBottomSheet;

  Future<void> _editCartAdjustments(BuildContext context, WidgetRef ref) async {
    final cart = ref.read(cartControllerProvider);
    await AppModal.show<void>(
      context,
      title: 'Diskon & Biaya Tambahan',
      body: _CartAdjustmentForm(
        initialDiscount: cart.transactionDiscountAmount,
        initialFee: cart.additionalFee,
        onSave: (discount, fee) {
          final notifier = ref.read(cartControllerProvider.notifier);
          notifier.setTransactionDiscount(discount);
          notifier.setAdditionalFee(fee);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;
    final cart = ref.watch(cartControllerProvider);
    final cartNotifier = ref.read(cartControllerProvider.notifier);

    return ColoredBox(
      color: theme.colorScheme.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      LucideIcons.shoppingCart,
                      size: 18,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        'Keranjang (${cart.totalQuantity})',
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    if (!cart.isEmpty)
                      TextButton(
                        onPressed: cartNotifier.clear,
                        child: Text(
                          'Kosongkan',
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                SegmentedButton<OrderType>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: OrderType.dineIn,
                      label: Text('Dine-in'),
                    ),
                    ButtonSegment(
                      value: OrderType.takeaway,
                      label: Text('Takeaway'),
                    ),
                    ButtonSegment(
                      value: OrderType.delivery,
                      label: Text('Delivery'),
                    ),
                  ],
                  selected: {cart.orderType},
                  onSelectionChanged: (sel) =>
                      cartNotifier.setOrderType(sel.first),
                ),
              ],
            ),
          ),
          const Divider(),
          Expanded(
            child: cart.isEmpty
                ? const AppEmptyState(
                    icon: LucideIcons.shoppingBag,
                    title: 'Keranjang kosong',
                    subtitle: 'Ketuk menu di katalog untuk menambahkan ke pesanan.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    itemCount: cart.items.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (_, index) {
                      final line = cart.items[index];
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.xs,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    line.variant != null
                                        ? '${line.product.name} (${line.variant!.name})'
                                        : line.product.name,
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  if (line.modifiers.isNotEmpty)
                                    Text(
                                      line.modifiers
                                          .map((m) => '+ ${m.name}')
                                          .join(', '),
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  if (line.notes != null)
                                    Text(
                                      'Catatan: ${line.notes!}',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                  const SizedBox(height: 2),
                                  Text(
                                    CurrencyFormatter.format(line.subtotal),
                                    style: AppTypography.moneyStyle(
                                      context,
                                      fontSize: 14,
                                      color: theme.colorScheme.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Kurangi',
                                  onPressed: () =>
                                      cartNotifier.decrementQuantity(line.lineId),
                                  icon: const Icon(LucideIcons.minus, size: 16),
                                ),
                                Text(
                                  '${line.quantity}',
                                  style: AppTypography.moneyStyle(
                                    context,
                                    fontSize: 15,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Tambah',
                                  onPressed: () =>
                                      cartNotifier.incrementQuantity(line.lineId),
                                  icon: const Icon(LucideIcons.plus, size: 16),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Subtotal', style: theme.textTheme.bodyMedium),
                    Text(
                      CurrencyFormatter.format(cart.subtotal),
                      style: AppTypography.moneyStyle(context, fontSize: 14),
                    ),
                  ],
                ),
                if (cart.effectiveDiscount > 0)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Diskon', style: theme.textTheme.bodySmall),
                      Text(
                        '-${CurrencyFormatter.format(cart.effectiveDiscount)}',
                        style: AppTypography.moneyStyle(
                          context,
                          fontSize: 13,
                          color: semantic.danger,
                        ),
                      ),
                    ],
                  ),
                if (cart.effectiveFee > 0)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Biaya Tambahan', style: theme.textTheme.bodySmall),
                      Text(
                        '+${CurrencyFormatter.format(cart.effectiveFee)}',
                        style: AppTypography.moneyStyle(context, fontSize: 13),
                      ),
                    ],
                  ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Total', style: theme.textTheme.titleMedium),
                    Text(
                      CurrencyFormatter.format(cart.totalAmount),
                      style: AppTypography.moneyStyle(
                        context,
                        fontSize: 20,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    SecondaryButton(
                      label: 'Diskon / Biaya',
                      icon: LucideIcons.percent,
                      onPressed: cart.isEmpty
                          ? null
                          : () => _editCartAdjustments(context, ref),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: PrimaryButton(
                        key: const Key('pos_pay_button'),
                        label: 'Bayar',
                        icon: LucideIcons.wallet,
                        onPressed: cart.isEmpty
                            ? null
                            : () async {
                                if (inBottomSheet && context.mounted) {
                                  Navigator.of(context).pop();
                                }
                                if (context.mounted) {
                                  await showPosCheckoutDialog(context, ref);
                                }
                              },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MobileCartBar extends ConsumerWidget {
  const _MobileCartBar({required this.cart});

  final CartState cart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          border: Border(
            top: BorderSide(color: context.semanticColors.border),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${cart.totalQuantity} item (${cart.orderType.label})',
                    style: theme.textTheme.labelSmall,
                  ),
                  Text(
                    CurrencyFormatter.format(cart.totalAmount),
                    style: AppTypography.moneyStyle(
                      context,
                      fontSize: 18,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ),
            PrimaryButton(
              label: 'Lihat Keranjang',
              icon: LucideIcons.shoppingCart,
              onPressed: () {
                showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  builder: (_) => const SizedBox(
                    height: 560,
                    child: _PosCartPanel(inBottomSheet: true),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _CartAdjustmentForm extends StatefulWidget {
  const _CartAdjustmentForm({
    required this.initialDiscount,
    required this.initialFee,
    required this.onSave,
  });

  final int initialDiscount;
  final int initialFee;
  final void Function(int discount, int fee) onSave;

  @override
  State<_CartAdjustmentForm> createState() => _CartAdjustmentFormState();
}

class _CartAdjustmentFormState extends State<_CartAdjustmentForm> {
  late final TextEditingController _discountCtrl;
  late final TextEditingController _feeCtrl;

  @override
  void initState() {
    super.initState();
    _discountCtrl = TextEditingController(
      text: widget.initialDiscount > 0
          ? CurrencyFormatter.formatPlain(widget.initialDiscount)
          : '',
    );
    _feeCtrl = TextEditingController(
      text: widget.initialFee > 0
          ? CurrencyFormatter.formatPlain(widget.initialFee)
          : '',
    );
  }

  @override
  void dispose() {
    _discountCtrl.dispose();
    _feeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppCurrencyInputField(
          label: 'Diskon Transaksi',
          controller: _discountCtrl,
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCurrencyInputField(
          label: 'Biaya Tambahan (Kemasan / Antar)',
          controller: _feeCtrl,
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
              label: 'Terapkan',
              onPressed: () {
                widget.onSave(
                  CurrencyFormatter.parse(_discountCtrl.text) ?? 0,
                  CurrencyFormatter.parse(_feeCtrl.text) ?? 0,
                );
                Navigator.of(context).pop();
              },
            ),
          ],
        ),
      ],
    );
  }
}
