import 'package:catat_laris/app/theme/app_colors.dart';
import 'package:catat_laris/app/theme/app_spacing.dart';
import 'package:catat_laris/app/theme/app_typography.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/utils/currency_formatter.dart';
import 'package:catat_laris/core/widgets/design_system.dart';
import 'package:catat_laris/features/products/presentation/category_and_modifier_dialogs.dart';
import 'package:catat_laris/features/products/presentation/product_form_dialog.dart';
import 'package:catat_laris/features/products/presentation/product_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Halaman Manajemen Produk, Kategori, Varian, dan Modifier (Phase 5).
class ProductsPage extends ConsumerStatefulWidget {
  const ProductsPage({super.key});

  @override
  ConsumerState<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends ConsumerState<ProductsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _handleAddAction() async {
    final categories = ref.read(categoriesStreamProvider).value ?? [];
    final modifierGroups = ref.read(modifierGroupsStreamProvider).value ?? [];

    switch (_tabController.index) {
      case 0:
        await showProductFormDialog(
          context,
          ref,
          categories: categories,
          modifierGroups: modifierGroups,
        );
      case 1:
        await showCategoryFormDialog(context, ref);
      case 2:
        await showModifierGroupFormDialog(context, ref);
    }
  }

  @override
  Widget build(BuildContext context) {
    final addLabel = switch (_tabController.index) {
      0 => 'Tambah Produk',
      1 => 'Tambah Kategori',
      _ => 'Tambah Modifier',
    };

    return ModuleScaffold(
      title: 'Produk & Kategori',
      subtitle: 'Kelola menu kuliner, harga modal opsional, varian, dan modifier',
      actions: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: PrimaryButton(
            label: addLabel,
            icon: LucideIcons.plus,
            onPressed: _handleAddAction,
          ),
        ),
      ],
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: const [
              Tab(text: 'Produk', icon: Icon(LucideIcons.package, size: 18)),
              Tab(text: 'Kategori', icon: Icon(LucideIcons.tags, size: 18)),
              Tab(
                text: 'Modifier & Tambahan',
                icon: Icon(LucideIcons.slidersHorizontal, size: 18),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: const [
                _ProductsTab(),
                _CategoriesTab(),
                _ModifiersTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductsTab extends ConsumerWidget {
  const _ProductsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(productFilterProvider);
    final filterNotifier = ref.read(productFilterProvider.notifier);
    final productsAsync = ref.watch(filteredProductsStreamProvider);
    final categories = ref.watch(categoriesStreamProvider).value ?? [];
    final modifierGroups = ref.watch(modifierGroupsStreamProvider).value ?? [];

    final categoryMap = {for (final c in categories) c.id: c.name};

    Future<void> openCreate() => showProductFormDialog(
          context,
          ref,
          categories: categories,
          modifierGroups: modifierGroups,
        );

    Future<void> openEdit(ProductRecord product) async {
      final details =
          await ref.read(productRepositoryProvider).getProductDetails(product.id);
      if (!context.mounted || details == null) return;
      await showProductFormDialog(
        context,
        ref,
        existing: details,
        categories: categories,
        modifierGroups: modifierGroups,
      );
    }

    Future<void> confirmDelete(ProductRecord product) async {
      final ok = await AppConfirmationDialog.show(
        context,
        title: 'Hapus Produk',
        message:
            'Hapus "${product.name}" dari daftar produk? Transaksi lama yang memuat produk ini tetap aman dan tidak akan berubah.',
        confirmLabel: 'Hapus Produk',
        isDestructive: true,
      );
      if (!ok || !context.mounted) return;
      await ref.read(productRepositoryProvider).deleteProduct(product.id);
      if (context.mounted) {
        AppSnackbar.showSuccess(context, 'Produk "${product.name}" dihapus.');
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Bar Pencarian & Filter
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 320,
              child: AppSearchField(
                hintText: 'Cari nama produk atau SKU...',
                onChanged: filterNotifier.setSearch,
              ),
            ),
            SegmentedButton<ProductActiveFilter>(
              segments: const [
                ButtonSegment(
                  value: ProductActiveFilter.all,
                  label: Text('Semua'),
                ),
                ButtonSegment(
                  value: ProductActiveFilter.active,
                  label: Text('Aktif'),
                ),
                ButtonSegment(
                  value: ProductActiveFilter.inactive,
                  label: Text('Nonaktif'),
                ),
              ],
              selected: {filter.activeFilter},
              onSelectionChanged: (sel) =>
                  filterNotifier.setActiveFilter(sel.first),
            ),
            FilterChip(
              label: const Text('Modal belum diisi'),
              selected: filter.missingCostOnly,
              onSelected: filterNotifier.setMissingCostOnly,
            ),
          ],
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
                    label: const Text('Semua Kategori'),
                    selected: filter.categoryId == null,
                    onSelected: (_) => filterNotifier.setCategory(null),
                  ),
                ),
                for (final cat in categories)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xs),
                    child: ChoiceChip(
                      label: Text(cat.name),
                      selected: filter.categoryId == cat.id,
                      onSelected: (_) => filterNotifier.setCategory(cat.id),
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),

        // Daftar Produk Adaptif (Tabel Desktop / Kartu Mobile)
        Expanded(
          child: productsAsync.when(
            loading: () => const AppLoadingState(message: 'Memuat daftar produk...'),
            error: (err, _) => AppErrorState(message: err.toString()),
            data: (products) => SingleChildScrollView(
              child: AppDataTable<ProductRecord>(
                items: products,
                emptyTitle: filter.searchQuery.isNotEmpty ||
                        filter.categoryId != null ||
                        filter.missingCostOnly
                    ? 'Tidak ada produk yang cocok'
                    : 'Belum ada produk',
                emptySubtitle: filter.searchQuery.isNotEmpty ||
                        filter.categoryId != null ||
                        filter.missingCostOnly
                    ? 'Coba ubah kata kunci pencarian atau reset filter.'
                    : 'Tambahkan menu kuliner pertama Anda. Harga modal boleh dikosongkan dan diisi nanti.',
                emptyActionLabel: 'Tambah Produk',
                onEmptyAction: openCreate,
                onRowTap: openEdit,
                columns: [
                  AppTableColumn<ProductRecord>(
                    label: 'Produk',
                    flex: 3,
                    cellBuilder: (ctx, p) {
                      final catName = p.categoryId != null
                          ? categoryMap[p.categoryId!]
                          : null;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.name,
                            style: Theme.of(ctx).textTheme.titleSmall,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (catName != null || p.sku != null)
                            Text(
                              [
                                ?catName,
                                if (p.sku != null) 'SKU: ${p.sku}',
                              ].join(' • '),
                              style: Theme.of(ctx).textTheme.bodySmall,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      );
                    },
                  ),
                  AppTableColumn<ProductRecord>(
                    label: 'Harga Jual',
                    flex: 2,
                    numeric: true,
                    cellBuilder: (ctx, p) => Text(
                      CurrencyFormatter.format(p.sellingPrice),
                      style: AppTypography.moneyStyle(ctx, fontSize: 14),
                    ),
                  ),
                  AppTableColumn<ProductRecord>(
                    label: 'Harga Modal',
                    flex: 2,
                    numeric: true,
                    cellBuilder: (ctx, p) => p.costPrice != null
                        ? Text(
                            CurrencyFormatter.format(p.costPrice!),
                            style: AppTypography.moneyStyle(
                              ctx,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: ctx.semanticColors.textSecondary,
                            ),
                          )
                        : const StatusBadge(
                            label: 'Belum diisi',
                            tone: StatusTone.info,
                            compact: true,
                          ),
                  ),
                  AppTableColumn<ProductRecord>(
                    label: 'Stok',
                    flex: 2,
                    cellBuilder: (_, p) {
                      if (!p.trackStock) {
                        return const StatusBadge(
                          label: 'Tidak dilacak',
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
                        label: '${p.currentStock} ${p.unit}',
                        tone: tone,
                        compact: true,
                      );
                    },
                  ),
                  AppTableColumn<ProductRecord>(
                    label: 'Status & Aksi',
                    flex: 2,
                    alignment: Alignment.centerRight,
                    cellBuilder: (ctx, p) => Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Switch(
                          value: p.isActive,
                          onChanged: (active) => ref
                              .read(productRepositoryProvider)
                              .toggleProductActive(p.id, active),
                        ),
                        AppIconActionButton(
                          icon: LucideIcons.pencil,
                          tooltip: 'Edit produk',
                          onPressed: () => openEdit(p),
                        ),
                        AppIconActionButton(
                          icon: LucideIcons.trash2,
                          tooltip: 'Hapus produk',
                          color: Theme.of(ctx).colorScheme.error,
                          onPressed: () => confirmDelete(p),
                        ),
                      ],
                    ),
                  ),
                ],
                mobileCardBuilder: (ctx, p) {
                  final catName =
                      p.categoryId != null ? categoryMap[p.categoryId!] : null;
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      p.name,
                                      style: Theme.of(ctx).textTheme.titleMedium,
                                    ),
                                    if (catName != null)
                                      Text(
                                        catName,
                                        style: Theme.of(ctx).textTheme.bodySmall,
                                      ),
                                  ],
                                ),
                              ),
                              StatusBadge(
                                label: p.isActive ? 'Aktif' : 'Nonaktif',
                                tone: p.isActive
                                    ? StatusTone.success
                                    : StatusTone.neutral,
                                compact: true,
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Row(
                            children: [
                              Text(
                                CurrencyFormatter.format(p.sellingPrice),
                                style: AppTypography.moneyStyle(
                                  ctx,
                                  fontSize: 16,
                                  color: Theme.of(ctx).colorScheme.primary,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              if (p.costPrice != null)
                                Text(
                                  'Modal ${CurrencyFormatter.format(p.costPrice!)}',
                                  style: Theme.of(ctx).textTheme.bodySmall,
                                )
                              else
                                const StatusBadge(
                                  label: 'Modal belum diisi',
                                  tone: StatusTone.info,
                                  compact: true,
                                ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Row(
                            children: [
                              if (p.trackStock)
                                StatusBadge(
                                  label: 'Stok ${p.currentStock} ${p.unit}',
                                  tone: p.currentStock <= p.minStock
                                      ? StatusTone.warning
                                      : StatusTone.neutral,
                                  compact: true,
                                )
                              else
                                const StatusBadge(
                                  label: 'Stok tidak dilacak',
                                  tone: StatusTone.neutral,
                                  compact: true,
                                ),
                              const Spacer(),
                              AppIconActionButton(
                                icon: LucideIcons.pencil,
                                tooltip: 'Edit',
                                onPressed: () => openEdit(p),
                              ),
                              AppIconActionButton(
                                icon: LucideIcons.trash2,
                                tooltip: 'Hapus',
                                color: Theme.of(ctx).colorScheme.error,
                                onPressed: () => confirmDelete(p),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CategoriesTab extends ConsumerWidget {
  const _CategoriesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(categoriesStreamProvider);

    return categoriesAsync.when(
      loading: () => const AppLoadingState(message: 'Memuat kategori...'),
      error: (e, _) => AppErrorState(message: e.toString()),
      data: (categories) {
        if (categories.isEmpty) {
          return AppEmptyState(
            icon: LucideIcons.tags,
            title: 'Belum ada kategori',
            subtitle:
                'Kelompokkan menu seperti Makanan, Minuman, dan Camilan agar transaksi kasir lebih cepat.',
            actionLabel: 'Tambah Kategori',
            onAction: () => showCategoryFormDialog(context, ref),
          );
        }

        return ListView.separated(
          itemCount: categories.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
          itemBuilder: (ctx, index) {
            final cat = categories[index];
            return Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: Theme.of(ctx).colorScheme.primaryContainer,
                  child: Icon(
                    LucideIcons.tag,
                    size: 18,
                    color: Theme.of(ctx).colorScheme.onPrimaryContainer,
                  ),
                ),
                title: Text(cat.name),
                subtitle: Text(
                  cat.description ?? 'Urutan ${cat.sortOrder}',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Switch(
                      value: cat.isActive,
                      onChanged: (v) => ref
                          .read(productRepositoryProvider)
                          .toggleCategoryActive(cat.id, v),
                    ),
                    AppIconActionButton(
                      icon: LucideIcons.pencil,
                      tooltip: 'Edit kategori',
                      onPressed: () =>
                          showCategoryFormDialog(ctx, ref, existing: cat),
                    ),
                    AppIconActionButton(
                      icon: LucideIcons.trash2,
                      tooltip: 'Hapus kategori',
                      color: Theme.of(ctx).colorScheme.error,
                      onPressed: () async {
                        final ok = await AppConfirmationDialog.show(
                          ctx,
                          title: 'Hapus Kategori',
                          message:
                              'Hapus kategori "${cat.name}"? Produk dalam kategori ini tetap aman dan menjadi tanpa kategori.',
                          confirmLabel: 'Hapus',
                          isDestructive: true,
                        );
                        if (!ok || !ctx.mounted) return;
                        await ref
                            .read(productRepositoryProvider)
                            .deleteCategory(cat.id);
                        if (ctx.mounted) {
                          AppSnackbar.showSuccess(
                            ctx,
                            'Kategori "${cat.name}" dihapus.',
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _ModifiersTab extends ConsumerWidget {
  const _ModifiersTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groupsAsync = ref.watch(modifierGroupsStreamProvider);

    return groupsAsync.when(
      loading: () => const AppLoadingState(message: 'Memuat grup modifier...'),
      error: (e, _) => AppErrorState(message: e.toString()),
      data: (groups) {
        if (groups.isEmpty) {
          return AppEmptyState(
            icon: LucideIcons.slidersHorizontal,
            title: 'Belum ada grup modifier',
            subtitle:
                'Buat tambahan produk seperti Topping, Level Pedas, atau Pilihan Susu yang bisa dipakai ulang di berbagai menu.',
            actionLabel: 'Tambah Grup Modifier',
            onAction: () => showModifierGroupFormDialog(context, ref),
          );
        }

        return ListView.separated(
          itemCount: groups.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
          itemBuilder: (ctx, index) {
            final entry = groups[index];
            final g = entry.group;
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                g.name,
                                style: Theme.of(ctx).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${g.isRequired ? 'Wajib' : 'Opsional'} • Maks. ${g.maxSelection} pilihan',
                                style: Theme.of(ctx).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        AppIconActionButton(
                          icon: LucideIcons.pencil,
                          tooltip: 'Edit modifier',
                          onPressed: () => showModifierGroupFormDialog(
                            ctx,
                            ref,
                            existing: entry,
                          ),
                        ),
                        AppIconActionButton(
                          icon: LucideIcons.trash2,
                          tooltip: 'Hapus modifier',
                          color: Theme.of(ctx).colorScheme.error,
                          onPressed: () async {
                            final ok = await AppConfirmationDialog.show(
                              ctx,
                              title: 'Hapus Grup Modifier',
                              message: 'Hapus grup modifier "${g.name}"?',
                              confirmLabel: 'Hapus',
                              isDestructive: true,
                            );
                            if (!ok || !ctx.mounted) return;
                            await ref
                                .read(productRepositoryProvider)
                                .deleteModifierGroup(g.id);
                            if (ctx.mounted) {
                              AppSnackbar.showSuccess(
                                ctx,
                                'Grup modifier "${g.name}" dihapus.',
                              );
                            }
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        for (final item in entry.items)
                          Chip(
                            label: Text(
                              item.priceDelta > 0
                                  ? '${item.name} (+${CurrencyFormatter.format(item.priceDelta)})'
                                  : item.name,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
