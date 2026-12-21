import 'package:catat_laris/app/router/app_routes.dart';
import 'package:catat_laris/app/theme/app_colors.dart';
import 'package:catat_laris/app/theme/app_spacing.dart';
import 'package:catat_laris/app/theme/app_typography.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/core/utils/currency_formatter.dart';
import 'package:catat_laris/core/utils/date_formatter.dart';
import 'package:catat_laris/core/widgets/design_system.dart';
import 'package:catat_laris/features/pos/domain/pos_models.dart';
import 'package:catat_laris/features/transactions/presentation/transaction_detail_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

enum _TxDatePreset { today, week, month, all }

class _TransactionsFilter {
  const _TransactionsFilter({
    this.searchQuery = '',
    this.paymentStatus,
    this.datePreset = _TxDatePreset.all,
  });

  final String searchQuery;
  final String? paymentStatus;
  final _TxDatePreset datePreset;

  _TransactionsFilter copyWith({
    String? searchQuery,
    String? paymentStatus,
    bool clearStatus = false,
    _TxDatePreset? datePreset,
  }) {
    return _TransactionsFilter(
      searchQuery: searchQuery ?? this.searchQuery,
      paymentStatus: clearStatus ? null : (paymentStatus ?? this.paymentStatus),
      datePreset: datePreset ?? this.datePreset,
    );
  }
}

final _txFilterProvider =
    NotifierProvider<_TxFilterNotifier, _TransactionsFilter>(
  _TxFilterNotifier.new,
);

class _TxFilterNotifier extends Notifier<_TransactionsFilter> {
  @override
  _TransactionsFilter build() => const _TransactionsFilter();

  void setSearch(String q) => state = state.copyWith(searchQuery: q);
  void setStatus(String? s) => state = s == null
      ? state.copyWith(clearStatus: true)
      : state.copyWith(paymentStatus: s);
  void setDatePreset(_TxDatePreset p) => state = state.copyWith(datePreset: p);
}

final _transactionsStreamProvider = StreamProvider<List<SaleRecord>>((ref) {
  final filter = ref.watch(_txFilterProvider);
  final now = DateTime.now();

  int? startMs;
  int? endMs;
  switch (filter.datePreset) {
    case _TxDatePreset.today:
      startMs = DateFormatter.startOfDay(now).millisecondsSinceEpoch;
      endMs = DateFormatter.endOfDay(now).millisecondsSinceEpoch;
    case _TxDatePreset.week:
      startMs = DateFormatter.startOfDay(
        now.subtract(const Duration(days: 6)),
      ).millisecondsSinceEpoch;
      endMs = DateFormatter.endOfDay(now).millisecondsSinceEpoch;
    case _TxDatePreset.month:
      startMs = DateFormatter.startOfMonth(now).millisecondsSinceEpoch;
      endMs = DateFormatter.endOfMonth(now).millisecondsSinceEpoch;
    case _TxDatePreset.all:
      break;
  }

  return ref.watch(salesDaoProvider).watchSales(
        startMs: startMs,
        endMs: endMs,
        paymentStatus: filter.paymentStatus,
        searchQuery: filter.searchQuery,
      );
});

/// Halaman Riwayat Transaksi, Pembayaran Lanjutan, dan Manajemen Refund (Phase 6 & 7).
class TransactionsPage extends ConsumerWidget {
  const TransactionsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(_txFilterProvider);
    final filterNotifier = ref.read(_txFilterProvider.notifier);
    final salesAsync = ref.watch(_transactionsStreamProvider);
    final semantic = context.semanticColors;

    return ModuleScaffold(
      title: 'Riwayat Transaksi',
      subtitle: 'Detail penjualan, pelunasan piutang, struk PDF, dan refund',
      actions: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: PrimaryButton(
            label: 'Transaksi Baru',
            icon: LucideIcons.plus,
            onPressed: () => context.go(AppRoutes.pos),
          ),
        ),
      ],
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 300,
                child: AppSearchField(
                  hintText: 'Cari no. struk atau nama pelanggan...',
                  onChanged: filterNotifier.setSearch,
                ),
              ),
              SegmentedButton<_TxDatePreset>(
                segments: const [
                  ButtonSegment(
                    value: _TxDatePreset.today,
                    label: Text('Hari Ini'),
                  ),
                  ButtonSegment(
                    value: _TxDatePreset.week,
                    label: Text('7 Hari'),
                  ),
                  ButtonSegment(
                    value: _TxDatePreset.month,
                    label: Text('Bulan Ini'),
                  ),
                  ButtonSegment(
                    value: _TxDatePreset.all,
                    label: Text('Semua'),
                  ),
                ],
                selected: {filter.datePreset},
                onSelectionChanged: (sel) =>
                    filterNotifier.setDatePreset(sel.first),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final entry in const <(String?, String)>[
                  (null, 'Semua Status'),
                  ('paid', 'Lunas'),
                  ('partial', 'Sebagian'),
                  ('unpaid', 'Belum Lunas'),
                  ('refunded', 'Refund'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xs),
                    child: ChoiceChip(
                      label: Text(entry.$2),
                      selected: filter.paymentStatus == entry.$1,
                      onSelected: (_) => filterNotifier.setStatus(entry.$1),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: salesAsync.when(
              loading: () =>
                  const AppLoadingState(message: 'Memuat riwayat transaksi...'),
              error: (e, _) => AppErrorState(message: e.toString()),
              data: (sales) => SingleChildScrollView(
                child: AppDataTable<SaleRecord>(
                  items: sales,
                  emptyTitle: 'Belum ada transaksi',
                  emptySubtitle:
                      'Transaksi yang dicatat dari modul Kasir akan tampil di sini.',
                  emptyActionLabel: 'Buka Kasir',
                  onEmptyAction: () => context.go(AppRoutes.pos),
                  onRowTap: (sale) =>
                      showTransactionDetailDialog(context, saleId: sale.id),
                  columns: [
                    AppTableColumn<SaleRecord>(
                      label: 'No. Struk & Waktu',
                      flex: 3,
                      cellBuilder: (ctx, s) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.invoiceNumber,
                            style: Theme.of(ctx).textTheme.titleSmall,
                          ),
                          Text(
                            '${DateFormatter.formatDateTime(DateTime.fromMillisecondsSinceEpoch(s.saleDate))} • ${OrderType.fromDb(s.orderType).label}',
                            style: Theme.of(ctx).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    AppTableColumn<SaleRecord>(
                      label: 'Pelanggan',
                      flex: 2,
                      cellBuilder: (_, s) => Text(
                        s.customerName ?? 'Umum',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    AppTableColumn<SaleRecord>(
                      label: 'Total',
                      flex: 2,
                      numeric: true,
                      cellBuilder: (ctx, s) => Text(
                        CurrencyFormatter.format(s.totalAmount),
                        style: AppTypography.moneyStyle(ctx, fontSize: 14),
                      ),
                    ),
                    AppTableColumn<SaleRecord>(
                      label: 'Dibayar / Sisa',
                      flex: 2,
                      numeric: true,
                      cellBuilder: (ctx, s) => Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            CurrencyFormatter.format(s.paidAmount),
                            style: AppTypography.moneyStyle(
                              ctx,
                              fontSize: 13,
                              color: semantic.success,
                            ),
                          ),
                          if (s.remainingBalance > 0)
                            Text(
                              'Sisa ${CurrencyFormatter.format(s.remainingBalance)}',
                              style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                                    color: semantic.warning,
                                  ),
                            ),
                        ],
                      ),
                    ),
                    AppTableColumn<SaleRecord>(
                      label: 'Status',
                      flex: 2,
                      alignment: Alignment.centerRight,
                      cellBuilder: (_, s) =>
                          StatusBadge.paymentStatus(s.paymentStatus),
                    ),
                  ],
                  mobileCardBuilder: (ctx, s) => Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  s.invoiceNumber,
                                  style: Theme.of(ctx).textTheme.titleSmall,
                                ),
                              ),
                              StatusBadge.paymentStatus(s.paymentStatus),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${DateFormatter.formatDateTime(DateTime.fromMillisecondsSinceEpoch(s.saleDate))} • ${s.customerName ?? 'Umum'}',
                            style: Theme.of(ctx).textTheme.bodySmall,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                CurrencyFormatter.format(s.totalAmount),
                                style: AppTypography.moneyStyle(
                                  ctx,
                                  fontSize: 16,
                                  color: Theme.of(ctx).colorScheme.primary,
                                ),
                              ),
                              if (s.remainingBalance > 0)
                                Text(
                                  'Sisa: ${CurrencyFormatter.format(s.remainingBalance)}',
                                  style: Theme.of(ctx).textTheme.labelMedium?.copyWith(
                                        color: semantic.warning,
                                      ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
