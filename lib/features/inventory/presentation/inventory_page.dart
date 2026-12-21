import 'package:catat_laris/app/theme/app_colors.dart';
import 'package:catat_laris/app/theme/app_spacing.dart';
import 'package:catat_laris/app/theme/app_typography.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/core/utils/date_formatter.dart';
import 'package:catat_laris/core/utils/validators.dart';
import 'package:catat_laris/core/widgets/design_system.dart';
import 'package:catat_laris/features/inventory/data/inventory_repository.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

enum _InventoryFilter { all, tracked, lowStock, untracked }

final _invFilterProvider =
    NotifierProvider<_InvFilterNotifier, _InventoryFilter>(
  _InvFilterNotifier.new,
);

class _InvFilterNotifier extends Notifier<_InventoryFilter> {
  @override
  _InventoryFilter build() => _InventoryFilter.all;

  void set(_InventoryFilter value) => state = value;
}

final _allActiveProductsProvider = StreamProvider<List<ProductRecord>>((ref) {
  return ref.watch(catalogDaoProvider).watchProducts();
});

final _stockMovementsProvider =
    StreamProvider<List<StockMovementRecord>>((ref) {
  return ref.watch(operationsDaoProvider).watchStockMovements();
});

final _invSettingsProvider = StreamProvider<InventorySettingRecord?>((ref) {
  return ref.watch(operationsDaoProvider).watchInventorySettings();
});

/// Halaman Manajemen Inventori Opsional & Audit Trail Pergerakan Stok (PRD §7).
class InventoryPage extends ConsumerStatefulWidget {
  const InventoryPage({super.key});

  @override
  ConsumerState<InventoryPage> createState() => _InventoryPageState();
}

class _InventoryPageState extends ConsumerState<InventoryPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ModuleScaffold(
      title: 'Inventori & Stok',
      subtitle: 'Pelacakan stok opsional, peringatan stok menipis, dan audit pergerakan',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: const [
              Tab(text: 'Stok Produk', icon: Icon(LucideIcons.boxes, size: 18)),
              Tab(
                text: 'Riwayat Pergerakan',
                icon: Icon(LucideIcons.history, size: 18),
              ),
              Tab(
                text: 'Pengaturan Stok',
                icon: Icon(LucideIcons.slidersHorizontal, size: 18),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: const [
                _StockProductsTab(),
                _StockMovementsTab(),
                _InventorySettingsTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StockProductsTab extends ConsumerWidget {
  const _StockProductsTab();

  Future<void> _openStockActionModal(
    BuildContext context, {
    required ProductRecord product,
  }) {
    return AppModal.show<void>(
      context,
      title: 'Kelola Stok — ${product.name}',
      subtitle:
          'Stok saat ini: ${product.currentStock} ${product.unit} (Min: ${product.minStock})',
      body: _StockAdjustFormBody(product: product),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final productsAsync = ref.watch(_allActiveProductsProvider);
    final filter = ref.watch(_invFilterProvider);
    final filterNotifier = ref.read(_invFilterProvider.notifier);

    return productsAsync.when(
      loading: () => const AppLoadingState(message: 'Memuat data inventori...'),
      error: (e, _) => AppErrorState(message: e.toString()),
      data: (products) {
        final tracked = products.where((p) => p.trackStock).toList();
        final lowStock = tracked
            .where((p) => p.currentStock > 0 && p.currentStock <= p.minStock)
            .toList();
        final outOfStock = tracked.where((p) => p.currentStock <= 0).toList();

        final filtered = switch (filter) {
          _InventoryFilter.all => products,
          _InventoryFilter.tracked => tracked,
          _InventoryFilter.lowStock =>
            tracked.where((p) => p.currentStock <= p.minStock).toList(),
          _InventoryFilter.untracked =>
            products.where((p) => !p.trackStock).toList(),
        };

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                SizedBox(
                  width: 210,
                  child: StatisticCard(
                    label: 'Produk Dilacak',
                    value: '${tracked.length}',
                    icon: LucideIcons.packageCheck,
                    tone: StatusTone.info,
                  ),
                ),
                SizedBox(
                  width: 210,
                  child: StatisticCard(
                    label: 'Stok Menipis',
                    value: '${lowStock.length}',
                    icon: LucideIcons.triangleAlert,
                    tone: lowStock.isEmpty
                        ? StatusTone.neutral
                        : StatusTone.warning,
                  ),
                ),
                SizedBox(
                  width: 210,
                  child: StatisticCard(
                    label: 'Stok Habis',
                    value: '${outOfStock.length}',
                    icon: LucideIcons.packageX,
                    tone: outOfStock.isEmpty
                        ? StatusTone.neutral
                        : StatusTone.danger,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final entry in const <(_InventoryFilter, String)>[
                    (_InventoryFilter.all, 'Semua'),
                    (_InventoryFilter.tracked, 'Dilacak'),
                    (_InventoryFilter.lowStock, 'Menipis / Habis'),
                    (_InventoryFilter.untracked, 'Tidak Dilacak'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.xs),
                      child: ChoiceChip(
                        label: Text(entry.$2),
                        selected: filter == entry.$1,
                        onSelected: (_) => filterNotifier.set(entry.$1),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: SingleChildScrollView(
                child: AppDataTable<ProductRecord>(
                  items: filtered,
                  emptyTitle: 'Belum ada produk',
                  emptySubtitle:
                      'Produk yang ditambahkan di menu Produk & Kategori dapat diatur pelacakan stoknya di sini.',
                  columns: [
                    AppTableColumn<ProductRecord>(
                      label: 'Produk',
                      flex: 3,
                      cellBuilder: (ctx, p) => Text(
                        p.name,
                        style: Theme.of(ctx).textTheme.titleSmall,
                      ),
                    ),
                    AppTableColumn<ProductRecord>(
                      label: 'Lacak Stok',
                      flex: 2,
                      cellBuilder: (_, p) => Switch(
                        value: p.trackStock,
                        onChanged: (enabled) async {
                          await ref
                              .read(inventoryRepositoryProvider)
                              .setTrackStock(
                                productId: p.id,
                                trackStock: enabled,
                              );
                        },
                      ),
                    ),
                    AppTableColumn<ProductRecord>(
                      label: 'Stok Saat Ini',
                      flex: 2,
                      cellBuilder: (_, p) {
                        if (!p.trackStock) {
                          return const StatusBadge(
                            label: 'Tidak dibatasi',
                            tone: StatusTone.neutral,
                            compact: true,
                          );
                        }
                        final tone = p.currentStock <= 0
                            ? StatusTone.danger
                            : p.currentStock <= p.minStock
                                ? StatusTone.warning
                                : StatusTone.success;
                        return StatusBadge(
                          label: '${p.currentStock} ${p.unit} (Min ${p.minStock})',
                          tone: tone,
                          compact: true,
                        );
                      },
                    ),
                    AppTableColumn<ProductRecord>(
                      label: 'Aksi',
                      flex: 2,
                      alignment: Alignment.centerRight,
                      cellBuilder: (ctx, p) => SecondaryButton(
                        label: 'Atur Stok',
                        icon: LucideIcons.arrowUpDown,
                        onPressed: p.trackStock
                            ? () => _openStockActionModal(ctx, product: p)
                            : null,
                      ),
                    ),
                  ],
                  mobileCardBuilder: (ctx, p) => Card(
                    child: ListTile(
                      title: Text(p.name),
                      subtitle: Text(
                        p.trackStock
                            ? 'Stok: ${p.currentStock} ${p.unit} (Min ${p.minStock})'
                            : 'Pelacakan stok nonaktif (tidak dibatasi)',
                      ),
                      trailing: p.trackStock
                          ? SecondaryButton(
                              label: 'Atur',
                              onPressed: () =>
                                  _openStockActionModal(ctx, product: p),
                            )
                          : Switch(
                              value: p.trackStock,
                              onChanged: (v) => ref
                                  .read(inventoryRepositoryProvider)
                                  .setTrackStock(
                                    productId: p.id,
                                    trackStock: v,
                                  ),
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

enum _StockActionType { stockIn, stockOut, adjustment }

class _StockAdjustFormBody extends ConsumerStatefulWidget {
  const _StockAdjustFormBody({required this.product});

  final ProductRecord product;

  @override
  ConsumerState<_StockAdjustFormBody> createState() =>
      _StockAdjustFormBodyState();
}

class _StockAdjustFormBodyState extends ConsumerState<_StockAdjustFormBody> {
  final _formKey = GlobalKey<FormState>();
  _StockActionType _action = _StockActionType.stockIn;
  final _qtyCtrl = TextEditingController();
  late final TextEditingController _minStockCtrl;
  final _notesCtrl = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _minStockCtrl =
        TextEditingController(text: widget.product.minStock.toString());
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _minStockCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final repo = ref.read(inventoryRepositoryProvider);
      final qty = int.tryParse(_qtyCtrl.text.trim());
      final minStock = int.tryParse(_minStockCtrl.text.trim());

      if (minStock != null && minStock != widget.product.minStock) {
        await repo.updateMinStock(
          productId: widget.product.id,
          minStock: minStock,
        );
      }

      if (qty != null) {
        switch (_action) {
          case _StockActionType.stockIn:
            await repo.stockIn(
              productId: widget.product.id,
              quantity: qty,
              notes: _notesCtrl.text.trim(),
            );
          case _StockActionType.stockOut:
            await repo.stockOut(
              productId: widget.product.id,
              quantity: qty,
              notes: _notesCtrl.text.trim(),
            );
          case _StockActionType.adjustment:
            await repo.adjustStockToExact(
              productId: widget.product.id,
              targetStock: qty,
              notes: _notesCtrl.text.trim(),
            );
        }
      }

      if (mounted) {
        AppSnackbar.showSuccess(context, 'Perubahan stok berhasil dicatat.');
        Navigator.of(context).pop();
      }
    } on AppException catch (e) {
      if (mounted) AppSnackbar.showError(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final qtyLabel = switch (_action) {
      _StockActionType.stockIn => 'Jumlah Penambahan (+)',
      _StockActionType.stockOut => 'Jumlah Pengurangan (-)',
      _StockActionType.adjustment => 'Stok Akhir Hasil Opname',
    };

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          SegmentedButton<_StockActionType>(
            segments: const [
              ButtonSegment(
                value: _StockActionType.stockIn,
                label: Text('Tambah'),
                icon: Icon(LucideIcons.plus, size: 15),
              ),
              ButtonSegment(
                value: _StockActionType.stockOut,
                label: Text('Kurangi'),
                icon: Icon(LucideIcons.minus, size: 15),
              ),
              ButtonSegment(
                value: _StockActionType.adjustment,
                label: Text('Opname'),
                icon: Icon(LucideIcons.clipboardCheck, size: 15),
              ),
            ],
            selected: {_action},
            onSelectionChanged: (sel) => setState(() => _action = sel.first),
          ),
          const SizedBox(height: AppSpacing.md),
          AppInputField(
            label: qtyLabel,
            controller: _qtyCtrl,
            isRequired: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            validator: (v) => _action == _StockActionType.adjustment
                ? AppValidators.nonNegativeInteger(v, fieldName: qtyLabel)
                : AppValidators.positiveInteger(v, fieldName: qtyLabel),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppInputField(
            label: 'Stok Minimum Peringatan',
            controller: _minStockCtrl,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            validator: (v) =>
                AppValidators.nonNegativeInteger(v, fieldName: 'Stok minimum'),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppInputField(
            label: 'Catatan / Alasan',
            controller: _notesCtrl,
            hintText: 'Contoh: Restock supplier pagi, barang rusak',
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              SecondaryButton(
                label: 'Batal',
                onPressed: _saving ? null : () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: AppSpacing.xs),
              PrimaryButton(
                label: 'Simpan Perubahan',
                icon: LucideIcons.check,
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

class _StockMovementsTab extends ConsumerWidget {
  const _StockMovementsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final movementsAsync = ref.watch(_stockMovementsProvider);
    final products = ref.watch(_allActiveProductsProvider).value ?? [];
    final productNames = {for (final p in products) p.id: p.name};

    return movementsAsync.when(
      loading: () => const AppLoadingState(message: 'Memuat riwayat stok...'),
      error: (e, _) => AppErrorState(message: e.toString()),
      data: (movements) => SingleChildScrollView(
        child: AppDataTable<StockMovementRecord>(
          items: movements,
          emptyTitle: 'Belum ada pergerakan stok',
          emptySubtitle:
              'Setiap stok awal, penjualan, refund restock, dan penyesuaian stok akan tercatat otomatis di sini.',
          columns: [
            AppTableColumn<StockMovementRecord>(
              label: 'Waktu',
              flex: 2,
              cellBuilder: (_, m) => Text(
                DateFormatter.formatDateTime(
                  DateTime.fromMillisecondsSinceEpoch(m.createdAt),
                ),
              ),
            ),
            AppTableColumn<StockMovementRecord>(
              label: 'Produk',
              flex: 2,
              cellBuilder: (ctx, m) => Text(
                productNames[m.productId] ?? m.productId,
                style: Theme.of(ctx).textTheme.titleSmall,
              ),
            ),
            AppTableColumn<StockMovementRecord>(
              label: 'Tipe',
              flex: 2,
              cellBuilder: (_, m) => StatusBadge(
                label: _movementLabel(m.movementType),
                tone: m.quantityChange >= 0
                    ? StatusTone.success
                    : StatusTone.warning,
                compact: true,
              ),
            ),
            AppTableColumn<StockMovementRecord>(
              label: 'Perubahan',
              flex: 2,
              numeric: true,
              cellBuilder: (ctx, m) => Text(
                '${m.quantityChange >= 0 ? '+' : ''}${m.quantityChange} (${m.previousStock} → ${m.newStock})',
                style: AppTypography.moneyStyle(
                  ctx,
                  fontSize: 13,
                  color: m.quantityChange >= 0
                      ? ctx.semanticColors.success
                      : ctx.semanticColors.danger,
                ),
              ),
            ),
            AppTableColumn<StockMovementRecord>(
              label: 'Catatan',
              flex: 2,
              cellBuilder: (_, m) => Text(
                m.notes ?? '-',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
          mobileCardBuilder: (ctx, m) => Card(
            child: ListTile(
              title: Text(productNames[m.productId] ?? m.productId),
              subtitle: Text(
                '${_movementLabel(m.movementType)} • ${m.previousStock} → ${m.newStock}\n${m.notes ?? ''}',
              ),
              trailing: Text(
                '${m.quantityChange >= 0 ? '+' : ''}${m.quantityChange}',
                style: AppTypography.moneyStyle(
                  ctx,
                  fontSize: 15,
                  color: m.quantityChange >= 0
                      ? ctx.semanticColors.success
                      : ctx.semanticColors.danger,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String _movementLabel(String type) {
    return switch (type) {
      'initial' => 'Stok Awal',
      'stock_in' => 'Stok Masuk',
      'stock_out' => 'Stok Keluar',
      'adjustment' => 'Opname',
      'sale_out' => 'Penjualan',
      'refund_restock' => 'Restock Refund',
      _ => type,
    };
  }
}

class _InventorySettingsTab extends ConsumerWidget {
  const _InventorySettingsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsAsync = ref.watch(_invSettingsProvider);

    return settingsAsync.when(
      loading: () => const AppLoadingState(),
      error: (e, _) => AppErrorState(message: e.toString()),
      data: (settings) {
        if (settings == null) {
          return const AppEmptyState(
            title: 'Pengaturan belum tersedia',
            subtitle: 'Buka ulang aplikasi untuk menginisialisasi pengaturan.',
          );
        }
        final repo = ref.read(inventoryRepositoryProvider);
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              children: [
                Card(
                  child: Column(
                    children: [
                      SwitchListTile(
                        title: const Text('Aktifkan Peringatan Stok Menipis'),
                        subtitle: const Text(
                          'Tampilkan produk dengan stok <= stok minimum pada Dashboard dan Inventori.',
                        ),
                        value: settings.enableLowStockAlerts,
                        onChanged: (v) =>
                            repo.updateSettings(enableLowStockAlerts: v),
                      ),
                      const Divider(),
                      SwitchListTile(
                        title: const Text('Izinkan Penjualan Saat Stok Kurang'),
                        subtitle: const Text(
                          'Jika nonaktif, transaksi kasir akan menolak penjualan produk terlacak saat stok tidak mencukupi.',
                        ),
                        value: settings.allowNegativeStock,
                        onChanged: (v) =>
                            repo.updateSettings(allowNegativeStock: v),
                      ),
                      const Divider(),
                      SwitchListTile(
                        title: const Text('Default Restock Saat Refund'),
                        subtitle: const Text(
                          'Opsi bawaan pengembalian stok untuk barang yang direfund.',
                        ),
                        value: settings.defaultRestockOnRefund,
                        onChanged: (v) =>
                            repo.updateSettings(defaultRestockOnRefund: v),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
