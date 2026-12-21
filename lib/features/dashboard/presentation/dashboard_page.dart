import 'dart:math' as math;

import 'package:catat_laris/app/router/app_routes.dart';
import 'package:catat_laris/app/theme/app_colors.dart';
import 'package:catat_laris/app/theme/app_spacing.dart';
import 'package:catat_laris/app/theme/app_typography.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/core/utils/currency_formatter.dart';
import 'package:catat_laris/core/utils/date_formatter.dart';
import 'package:catat_laris/core/widgets/design_system.dart';
import 'package:catat_laris/features/dashboard/data/dashboard_repository.dart';
import 'package:catat_laris/features/dashboard/domain/dashboard_models.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Menu Utama 1: Dashboard Operasional & Ringkasan Bisnis Riil (PRD v1.1 §4.1).
///
/// Seluruh angka berasal langsung dari SQLite & business logic aktual:
/// - Omzet bersih hari ini, jumlah transaksi, pembayaran diterima, sisa tagihan
/// - Pengeluaran, estimasi laba bersih + indikator kelengkapan data modal
/// - Grafik tren 7 hari terakhir (`fl_chart`)
/// - Produk terlaris (30 hari terakhir) & peringatan stok menipis
/// - Toggle privasi sembunyikan/tampilkan nominal Rupiah
class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storeAsync = ref.watch(storeProfileProvider);
    final snapshotAsync = ref.watch(dashboardSnapshotProvider);
    final hideAmounts = ref.watch(hideFinancialAmountsProvider);
    final todayLabel = DateFormatter.formatDateFull(DateTime.now());

    return ModuleScaffold(
      title: 'Dashboard',
      subtitle: todayLabel,
      actions: [
        AppIconActionButton(
          icon: hideAmounts ? LucideIcons.eyeOff : LucideIcons.eye,
          tooltip: hideAmounts
              ? 'Tampilkan nominal keuangan'
              : 'Sembunyikan nominal keuangan',
          onPressed: () =>
              ref.read(hideFinancialAmountsProvider.notifier).toggle(),
        ),
        AppIconActionButton(
          icon: LucideIcons.refreshCw,
          tooltip: 'Muat ulang ringkasan Dashboard',
          onPressed: () => ref.invalidate(dashboardSnapshotProvider),
        ),
      ],
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(dashboardSnapshotProvider);
          await ref.read(dashboardSnapshotProvider.future);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSpacing.maxReadableContentWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _StoreHeaderCard(storeAsync: storeAsync),
                  const SizedBox(height: AppSpacing.md),
                  snapshotAsync.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
                      child: AppLoadingState(
                        message: 'Menghitung ringkasan usaha dari database...',
                      ),
                    ),
                    error: (err, _) => AppErrorState(
                      message: 'Gagal memuat ringkasan Dashboard: $err',
                      onRetry: () => ref.invalidate(dashboardSnapshotProvider),
                    ),
                    data: (snapshot) => _DashboardContent(
                      snapshot: snapshot,
                      hideAmounts: hideAmounts,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StoreHeaderCard extends StatelessWidget {
  const _StoreHeaderCard({required this.storeAsync});

  final AsyncValue<StoreProfileRecord?> storeAsync;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;

    return Card(
      color: semantic.brandWarmSurface,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: storeAsync.when(
          data: (store) => LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 520;
              final storeIdentity = Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    child: Image.asset(
                      'assets/images/logo.png',
                      width: 52,
                      height: 52,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        width: 52,
                        height: 52,
                        color: theme.colorScheme.primaryContainer,
                        child: const Icon(LucideIcons.store),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          store?.name ?? 'Usaha Kuliner Saya',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${store?.businessType ?? 'UMKM Kuliner'} • Mode Offline-First Aktif',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: semantic.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              );

              final kasirButton = PrimaryButton(
                label: 'Buka Kasir',
                icon: LucideIcons.shoppingBag,
                onPressed: () => context.go(AppRoutes.pos),
              );

              if (compact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    storeIdentity,
                    const SizedBox(height: AppSpacing.sm),
                    kasirButton,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: storeIdentity),
                  const SizedBox(width: AppSpacing.md),
                  kasirButton,
                ],
              );
            },
          ),
          loading: () => const SizedBox(
            height: 56,
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (err, _) => Text(
            'Gagal memuat profil toko: $err',
            style: TextStyle(color: theme.colorScheme.error),
          ),
        ),
      ),
    );
  }
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({
    required this.snapshot,
    required this.hideAmounts,
  });

  final DashboardSnapshot snapshot;
  final bool hideAmounts;

  String _rp(int amount) => CurrencyFormatter.format(amount, hidden: hideAmounts);

  @override
  Widget build(BuildContext context) {
    final summary = snapshot.todaySummary;
    final theme = Theme.of(context);

    final marginText = summary.netProfitMarginPercent == null
        ? 'Margin: Tidak tersedia'
        : 'Margin: ${summary.netProfitMarginPercent!.toStringAsFixed(1)}%';

    final omzetSubtitle = summary.salesRefundTotal > 0
        ? '${summary.transactionCount} transaksi • Refund ${_rp(summary.salesRefundTotal)}'
        : '${summary.transactionCount} transaksi hari ini';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!summary.isCostDataComplete) ...[
          AppInfoBanner(
            tone: StatusTone.warning,
            title:
                'Estimasi Laba Parsial (${summary.costCompletenessPercent.toStringAsFixed(0)}% Modal Terisi)',
            message:
                '${summary.missingCostLineCount} baris item terjual hari ini tidak memiliki harga modal. '
                'Harga modal kosong tidak dianggap Rp 0; lengkapi harga modal di Manajemen Produk agar estimasi laba makin akurat.',
            action: TextButton(
              onPressed: () => context.go(AppRoutes.products),
              child: const Text('Kelola Produk'),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],

        // Grid KPI Hari Ini (6 metrik utama PRD §4.1)
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final columns = width >= 960
                ? 3
                : width >= 580
                    ? 2
                    : 1;
            const gap = AppSpacing.sm;
            final cardWidth = (width - (gap * (columns - 1))) / columns;

            final cards = [
              StatisticCard(
                label: 'Omzet Bersih Hari Ini',
                value: _rp(summary.netSales),
                subtitle: omzetSubtitle,
                icon: LucideIcons.trendingUp,
                tone: StatusTone.success,
                onTap: () => context.go(AppRoutes.finance),
              ),
              StatisticCard(
                label: 'Pembayaran Diterima',
                value: _rp(summary.paymentsReceived),
                subtitle: 'Arus kas masuk hari ini (terpisah dari omzet)',
                icon: LucideIcons.banknote,
                tone: StatusTone.info,
                onTap: () => context.go(AppRoutes.transactions),
              ),
              StatisticCard(
                label: 'Total Sisa Tagihan',
                value: _rp(summary.outstandingReceivables),
                subtitle: snapshot.unpaidOrPartialSaleCount > 0
                    ? '${snapshot.unpaidOrPartialSaleCount} transaksi belum lunas / sebagian'
                    : 'Semua transaksi lunas',
                icon: LucideIcons.clock,
                tone: summary.outstandingReceivables > 0
                    ? StatusTone.warning
                    : StatusTone.neutral,
                onTap: () => context.go(AppRoutes.transactions),
              ),
              StatisticCard(
                label: 'Pengeluaran Hari Ini',
                value: _rp(summary.operatingExpenses),
                subtitle: '${summary.expenses.length} catatan pengeluaran',
                icon: LucideIcons.receiptText,
                tone: summary.operatingExpenses > 0
                    ? StatusTone.danger
                    : StatusTone.neutral,
                onTap: () => context.go(AppRoutes.expenses),
              ),
              StatisticCard(
                label: 'Estimasi Laba Bersih',
                value: _rp(summary.estimatedNetProfit),
                subtitle: summary.isCostDataComplete
                    ? marginText
                    : '$marginText • Modal parsial',
                icon: LucideIcons.wallet,
                tone: summary.estimatedNetProfit >= 0
                    ? StatusTone.success
                    : StatusTone.danger,
                onTap: () => context.go(AppRoutes.finance),
              ),
              StatisticCard(
                label: 'Peringatan Stok',
                value: '${snapshot.lowStockProducts.length} Produk',
                subtitle: snapshot.lowStockProducts.isEmpty
                    ? '${snapshot.activeProductCount} produk aktif • Stok aman'
                    : 'Perlu penambahan stok segera',
                icon: LucideIcons.boxes,
                tone: snapshot.lowStockProducts.isNotEmpty
                    ? StatusTone.warning
                    : StatusTone.success,
                onTap: () => context.go(AppRoutes.inventory),
              ),
            ];

            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final card in cards)
                  SizedBox(width: cardWidth, child: card),
              ],
            );
          },
        ),
        const SizedBox(height: AppSpacing.lg),

        // Grafik Tren 7 Hari Terakhir (fl_chart)
        _SevenDayTrendChartCard(
          points: snapshot.trend7Days,
          hideAmounts: hideAmounts,
        ),
        const SizedBox(height: AppSpacing.lg),

        // Produk Terlaris & Peringatan Stok Menipis
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 820;
            final topProductsCard = _TopProductsCard(
              products: snapshot.topProducts,
              hideAmounts: hideAmounts,
            );
            final lowStockCard = _LowStockCard(
              products: snapshot.lowStockProducts,
            );

            if (isWide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: topProductsCard),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: lowStockCard),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                topProductsCard,
                const SizedBox(height: AppSpacing.md),
                lowStockCard,
              ],
            );
          },
        ),
        const SizedBox(height: AppSpacing.lg),

        // Aksi Cepat Modul
        Text('Akses Cepat Operasional', style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            _QuickActionChipCard(
              icon: LucideIcons.shoppingBag,
              title: 'Kasir (POS)',
              subtitle: 'Catat transaksi baru',
              onTap: () => context.go(AppRoutes.pos),
            ),
            _QuickActionChipCard(
              icon: LucideIcons.receiptText,
              title: 'Catat Pengeluaran',
              subtitle: 'Bahan baku & operasional',
              onTap: () => context.go(AppRoutes.expenses),
            ),
            _QuickActionChipCard(
              icon: LucideIcons.calculator,
              title: 'Kalkulator Laba',
              subtitle: 'Simulasi margin & BEP',
              onTap: () => context.go(AppRoutes.profitCalculator),
            ),
            _QuickActionChipCard(
              icon: LucideIcons.databaseBackup,
              title: 'Backup & Restore',
              subtitle: 'Cadangkan data lokal',
              onTap: () => context.go(AppRoutes.backup),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
      ],
    );
  }
}

class _SevenDayTrendChartCard extends StatelessWidget {
  const _SevenDayTrendChartCard({
    required this.points,
    required this.hideAmounts,
  });

  final List<DailyTrendPoint> points;
  final bool hideAmounts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;
    final hasData = points.any((p) => p.netSales > 0 || p.expenses > 0);

    var maxValue = 0;
    for (final pt in points) {
      maxValue = math.max(maxValue, math.max(pt.netSales, pt.expenses));
    }
    final chartMaxY = maxValue <= 0 ? 100000.0 : (maxValue * 1.2).ceilToDouble();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tren Omzet & Pengeluaran (7 Hari Terakhir)',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Perbandingan omzet bersih harian dengan pengeluaran operasional',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: semantic.textSecondary,
                      ),
                    ),
                  ],
                ),
                const Wrap(
                  spacing: 12,
                  children: [
                    _LegendDot(
                      color: AppBrandColors.coffeeBrown,
                      label: 'Omzet Bersih',
                    ),
                    _LegendDot(
                      color: AppBrandColors.caramel,
                      label: 'Pengeluaran',
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            if (!hasData)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                child: AppEmptyState(
                  icon: LucideIcons.chartColumn,
                  title: 'Belum Ada Transaksi 7 Hari Terakhir',
                  subtitle:
                      'Grafik tren omzet dan pengeluaran akan muncul otomatis setelah Anda mencatat transaksi di Kasir atau Pengeluaran.',
                ),
              )
            else
              SizedBox(
                height: 220,
                child: BarChart(
                  duration: Duration.zero,
                  BarChartData(
                    maxY: chartMaxY,
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      getDrawingHorizontalLine: (_) => FlLine(
                        color: semantic.border,
                        strokeWidth: 1,
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    barTouchData: BarTouchData(
                      touchTooltipData: BarTouchTooltipData(
                        getTooltipItem: (group, groupIndex, rod, rodIndex) {
                          final pt = points[group.x];
                          final label =
                              rodIndex == 0 ? 'Omzet Bersih' : 'Pengeluaran';
                          final amount =
                              rodIndex == 0 ? pt.netSales : pt.expenses;
                          return BarTooltipItem(
                            '${DateFormatter.formatShortDate(pt.date)}\n$label: '
                            '${CurrencyFormatter.format(amount, hidden: hideAmounts)}',
                            theme.textTheme.bodySmall!.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          );
                        },
                      ),
                    ),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 56,
                          getTitlesWidget: (value, meta) {
                            if (hideAmounts) {
                              return const SizedBox.shrink();
                            }
                            return Text(
                              CurrencyFormatter.formatCompact(value.round()),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: semantic.textSecondary,
                                fontFeatures: AppTypography.tabularNumbers,
                              ),
                            );
                          },
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 28,
                          getTitlesWidget: (value, meta) {
                            final idx = value.toInt();
                            if (idx < 0 || idx >= points.length) {
                              return const SizedBox.shrink();
                            }
                            final dayName = DateFormat('E', 'id_ID')
                                .format(points[idx].date);
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                dayName,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: semantic.textSecondary,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    barGroups: [
                      for (var i = 0; i < points.length; i++)
                        BarChartGroupData(
                          x: i,
                          barsSpace: 4,
                          barRods: [
                            BarChartRodData(
                              toY: points[i].netSales.toDouble(),
                              color: AppBrandColors.coffeeBrown,
                              width: 12,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4),
                              ),
                            ),
                            BarChartRodData(
                              toY: points[i].expenses.toDouble(),
                              color: AppBrandColors.caramel,
                              width: 12,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TopProductsCard extends StatelessWidget {
  const _TopProductsCard({
    required this.products,
    required this.hideAmounts,
  });

  final List<TopSellingProduct> products;
  final bool hideAmounts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(LucideIcons.award, color: AppBrandColors.coffeeBrown),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    'Produk Terlaris (30 Hari)',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => context.go(AppRoutes.products),
                  child: const Text('Lihat Produk'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            if (products.isEmpty)
              const AppEmptyState(
                icon: LucideIcons.utensils,
                title: 'Belum Ada Penjualan Produk',
                subtitle:
                    'Daftar menu terlaris akan otomatis terisi berdasarkan transaksi penjualan bersih.',
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: products.length,
                separatorBuilder: (_, _) => const Divider(height: 14),
                itemBuilder: (context, index) {
                  final item = products[index];
                  return Row(
                    children: [
                      CircleAvatar(
                        radius: 15,
                        backgroundColor: index == 0
                            ? AppBrandColors.warmCream
                            : semantic.surfaceSubtle,
                        child: Text(
                          '#${index + 1}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppBrandColors.darkBrown,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.productName,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${item.netUnitsSold} terjual bersih',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: semantic.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        CurrencyFormatter.format(
                          item.netRevenue,
                          hidden: hideAmounts,
                        ),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontFeatures: AppTypography.tabularNumbers,
                        ),
                      ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _LowStockCard extends StatelessWidget {
  const _LowStockCard({required this.products});

  final List<ProductRecord> products;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  LucideIcons.triangleAlert,
                  color: products.isEmpty ? semantic.success : semantic.warning,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    'Peringatan Stok Menipis',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => context.go(AppRoutes.inventory),
                  child: const Text('Kelola Stok'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            if (products.isEmpty)
              const AppEmptyState(
                icon: LucideIcons.packageCheck,
                title: 'Semua Stok Terpantau Aman',
                subtitle:
                    'Tidak ada produk terlacak yang berada di bawah batas stok minimum saat ini.',
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: math.min(products.length, 6),
                separatorBuilder: (_, _) => const Divider(height: 14),
                itemBuilder: (context, index) {
                  final item = products[index];
                  final isOut = item.currentStock <= 0;
                  return Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.name,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              'Stok: ${item.currentStock} ${item.unit} • Minimum: ${item.minStock} ${item.unit}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: semantic.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      StatusBadge(
                        label: isOut ? 'Habis' : 'Menipis',
                        tone: isOut ? StatusTone.danger : StatusTone.warning,
                        compact: true,
                      ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}

class _QuickActionChipCard extends StatelessWidget {
  const _QuickActionChipCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 235,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  ),
                  child: Icon(
                    icon,
                    size: 19,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.textTheme.titleSmall),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
