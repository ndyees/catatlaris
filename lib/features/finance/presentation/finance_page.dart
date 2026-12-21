import 'package:catat_laris/app/router/app_routes.dart';
import 'package:catat_laris/app/theme/app_colors.dart';
import 'package:catat_laris/app/theme/app_spacing.dart';
import 'package:catat_laris/app/theme/app_typography.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/core/services/file_storage_service.dart';
import 'package:catat_laris/core/utils/currency_formatter.dart';
import 'package:catat_laris/core/utils/date_formatter.dart';
import 'package:catat_laris/core/utils/validators.dart';
import 'package:catat_laris/core/widgets/design_system.dart';
import 'package:catat_laris/features/finance/data/finance_export_service.dart';
import 'package:catat_laris/features/finance/data/finance_repository.dart';
import 'package:catat_laris/features/finance/domain/finance_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class _FinanceFilter {
  const _FinanceFilter({
    this.preset = FinancePeriodPreset.month,
    this.customStart,
    this.customEnd,
    this.ledgerFilter,
    this.refreshTick = 0,
  });

  final FinancePeriodPreset preset;
  final DateTime? customStart;
  final DateTime? customEnd;
  final FinanceLedgerType? ledgerFilter;
  final int refreshTick;

  (DateTime, DateTime) resolveRange() {
    final now = DateTime.now();
    return switch (preset) {
      FinancePeriodPreset.today => (
          DateFormatter.startOfDay(now),
          DateFormatter.endOfDay(now),
        ),
      FinancePeriodPreset.week => (
          DateFormatter.startOfWeek(now),
          DateFormatter.endOfWeek(now),
        ),
      FinancePeriodPreset.month => (
          DateFormatter.startOfMonth(now),
          DateFormatter.endOfMonth(now),
        ),
      FinancePeriodPreset.custom => (
          DateFormatter.startOfDay(
            customStart ?? DateFormatter.startOfMonth(now),
          ),
          DateFormatter.endOfDay(customEnd ?? now),
        ),
    };
  }

  _FinanceFilter copyWith({
    FinancePeriodPreset? preset,
    DateTime? customStart,
    DateTime? customEnd,
    FinanceLedgerType? ledgerFilter,
    bool clearLedgerFilter = false,
    int? refreshTick,
  }) {
    return _FinanceFilter(
      preset: preset ?? this.preset,
      customStart: customStart ?? this.customStart,
      customEnd: customEnd ?? this.customEnd,
      ledgerFilter:
          clearLedgerFilter ? null : (ledgerFilter ?? this.ledgerFilter),
      refreshTick: refreshTick ?? this.refreshTick,
    );
  }
}

final _financeFilterProvider =
    NotifierProvider<_FinanceFilterNotifier, _FinanceFilter>(
  _FinanceFilterNotifier.new,
);

class _FinanceFilterNotifier extends Notifier<_FinanceFilter> {
  @override
  _FinanceFilter build() => const _FinanceFilter();

  void setPreset(FinancePeriodPreset p) => state = state.copyWith(preset: p);
  void setCustomRange(DateTime start, DateTime end) => state = state.copyWith(
        preset: FinancePeriodPreset.custom,
        customStart: start,
        customEnd: end,
      );
  void setLedgerFilter(FinanceLedgerType? t) => state = t == null
      ? state.copyWith(clearLedgerFilter: true)
      : state.copyWith(ledgerFilter: t);
  void refresh() => state = state.copyWith(refreshTick: state.refreshTick + 1);
}

final financialSummaryFutureProvider =
    FutureProvider<FinancialSummary>((ref) async {
  final filter = ref.watch(_financeFilterProvider);
  final (start, end) = filter.resolveRange();
  return ref
      .watch(financeRepositoryProvider)
      .getFinancialSummary(start: start, end: end);
});

/// Menu Utama 3: Rekap Keuangan — Pembukuan Sederhana UMKM + Ekspor PDF & Excel (PRD §4.4).
class FinancePage extends ConsumerWidget {
  const FinancePage({super.key});

  Future<void> _addOtherIncome(BuildContext context, WidgetRef ref) async {
    final added = await AppModal.show<bool>(
      context,
      title: 'Catat Pemasukan Lain',
      subtitle: 'Pemasukan operasional di luar penjualan kasir (tidak menambah omzet POS).',
      body: const _OtherIncomeFormBody(),
    );
    if (added == true) {
      ref.read(_financeFilterProvider.notifier).refresh();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(_financeFilterProvider);
    final filterNotifier = ref.read(_financeFilterProvider.notifier);
    final summaryAsync = ref.watch(financialSummaryFutureProvider);
    final (rangeStart, rangeEnd) = filter.resolveRange();

    return ModuleScaffold(
      title: 'Rekap Keuangan',
      subtitle:
          '${DateFormatter.formatDate(rangeStart)} – ${DateFormatter.formatDate(rangeEnd)}',
      actions: [
        IconButton(
          tooltip: 'Muat ulang laporan',
          icon: const Icon(LucideIcons.refreshCw, size: 19),
          onPressed: filterNotifier.refresh,
        ),
        SecondaryButton(
          label: 'Pengeluaran',
          icon: LucideIcons.banknoteArrowDown,
          onPressed: () => context.go(AppRoutes.expenses),
        ),
        const SizedBox(width: AppSpacing.xs),
      ],
      body: summaryAsync.when(
        loading: () =>
            const AppLoadingState(message: 'Menghitung laporan keuangan...'),
        error: (e, _) => AppErrorState(
          message: e.toString(),
          onRetry: filterNotifier.refresh,
        ),
        data: (summary) {
          final visibleLedger = filter.ledgerFilter == null
              ? summary.ledgerEntries
              : summary.ledgerEntries
                  .where((e) => e.type == filter.ledgerFilter)
                  .toList();

          return SingleChildScrollView(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSpacing.maxReadableContentWidth,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Filter Periode & Tombol Ekspor PDF / Excel
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SegmentedButton<FinancePeriodPreset>(
                          segments: const [
                            ButtonSegment(
                              value: FinancePeriodPreset.today,
                              label: Text('Hari Ini'),
                            ),
                            ButtonSegment(
                              value: FinancePeriodPreset.week,
                              label: Text('Minggu Ini'),
                            ),
                            ButtonSegment(
                              value: FinancePeriodPreset.month,
                              label: Text('Bulan Ini'),
                            ),
                            ButtonSegment(
                              value: FinancePeriodPreset.custom,
                              label: Text('Khusus'),
                            ),
                          ],
                          selected: {filter.preset},
                          onSelectionChanged: (sel) async {
                            final next = sel.first;
                            if (next == FinancePeriodPreset.custom) {
                              final range = await showDateRangePicker(
                                context: context,
                                firstDate: DateTime(2020),
                                lastDate:
                                    DateTime.now().add(const Duration(days: 365)),
                              );
                              if (range != null) {
                                filterNotifier.setCustomRange(
                                  range.start,
                                  range.end,
                                );
                              }
                            } else {
                              filterNotifier.setPreset(next);
                            }
                          },
                        ),
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: [
                            SecondaryButton(
                              label: 'Pemasukan Lain',
                              icon: LucideIcons.plus,
                              onPressed: () => _addOtherIncome(context, ref),
                            ),
                            SecondaryButton(
                              label: 'Ekspor PDF',
                              icon: LucideIcons.fileText,
                              onPressed: () async {
                                final store = await ref
                                    .read(appDatabaseProvider)
                                    .getStoreProfile();
                                await FinanceExportService.printOrPreviewPdf(
                                  summary: summary,
                                  store: store,
                                );
                              },
                            ),
                            PrimaryButton(
                              label: 'Ekspor Excel',
                              icon: LucideIcons.fileSpreadsheet,
                              onPressed: () async {
                                try {
                                  final store = await ref
                                      .read(appDatabaseProvider)
                                      .getStoreProfile();
                                  final file = await FinanceExportService
                                      .saveExcelToExports(
                                    summary: summary,
                                    store: store,
                                    storage: ref.read(fileStorageServiceProvider),
                                  );
                                  if (context.mounted) {
                                    AppSnackbar.showSuccess(
                                      context,
                                      'Laporan Excel disimpan: ${file.path}',
                                    );
                                  }
                                } catch (e) {
                                  if (context.mounted) {
                                    AppSnackbar.showError(
                                      context,
                                      'Gagal mengekspor Excel: $e',
                                    );
                                  }
                                }
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Indikator Kelengkapan Data Modal (wajib PRD §4.3.1 & §11.3)
                    AppInfoBanner(
                      tone: summary.isCostDataComplete
                          ? StatusTone.success
                          : StatusTone.warning,
                      title: summary.isCostDataComplete
                          ? 'Kelengkapan Data Modal: 100% Lengkap'
                          : 'Estimasi Keuntungan (Data Modal Belum Lengkap)',
                      message: summary.isCostDataComplete
                          ? 'Seluruh produk terjual pada periode ini memiliki snapshot harga modal.'
                          : 'Harga modal tersedia untuk ${summary.costCompletenessPercent.toStringAsFixed(0)}% unit terjual '
                              '(${summary.missingCostLineCount} baris item tanpa harga modal). Nilai HPP dan Estimasi Laba bersifat estimasi.',
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Grid KPI Keuangan Utama
                    LayoutBuilder(
                      builder: (_, box) {
                        final cols = box.maxWidth >= 1000
                            ? 4
                            : box.maxWidth >= 600
                                ? 2
                                : 1;
                        final itemWidth =
                            (box.maxWidth - (cols - 1) * AppSpacing.sm) / cols;

                        final cards = <Widget>[
                          StatisticCard.currency(
                            label: 'Omzet Bersih',
                            amount: summary.netSales,
                            icon: LucideIcons.trendingUp,
                            tone: StatusTone.success,
                            subtitle:
                                'Kotor ${CurrencyFormatter.format(summary.grossSales)} • Refund -${CurrencyFormatter.format(summary.salesRefundTotal)}',
                          ),
                          StatisticCard.currency(
                            label: 'Pembayaran Diterima',
                            amount: summary.paymentsReceived,
                            icon: LucideIcons.banknote,
                            tone: StatusTone.info,
                            subtitle:
                                'Kas bersih penjualan ${CurrencyFormatter.format(summary.netSalesCashFlow)}',
                          ),
                          StatisticCard.currency(
                            label: 'Sisa Tagihan (Piutang)',
                            amount: summary.outstandingReceivables,
                            icon: LucideIcons.clock,
                            tone: summary.outstandingReceivables > 0
                                ? StatusTone.warning
                                : StatusTone.neutral,
                            subtitle: 'Total piutang aktif seluruh transaksi',
                          ),
                          StatisticCard.currency(
                            label: 'HPP (Modal Tersedia)',
                            amount: summary.knownCogs,
                            icon: LucideIcons.packageCheck,
                            subtitle: summary.isCostDataComplete
                                ? 'Berdasarkan snapshot modal lengkap'
                                : 'Estimasi (${summary.costCompletenessPercent.toStringAsFixed(0)}% bermodal)',
                          ),
                          StatisticCard.currency(
                            label: 'Laba Kotor',
                            amount: summary.grossProfit,
                            icon: LucideIcons.coins,
                            tone: summary.grossProfit >= 0
                                ? StatusTone.success
                                : StatusTone.danger,
                            subtitle: 'Omzet Bersih - HPP',
                          ),
                          StatisticCard.currency(
                            label: 'Pengeluaran Operasional',
                            amount: summary.operatingExpenses,
                            icon: LucideIcons.banknoteArrowDown,
                            tone: StatusTone.danger,
                            subtitle: '${summary.expenses.length} catatan pengeluaran',
                          ),
                          StatisticCard.currency(
                            label: 'Estimasi Laba Bersih',
                            amount: summary.estimatedNetProfit,
                            icon: LucideIcons.wallet,
                            tone: summary.estimatedNetProfit >= 0
                                ? StatusTone.success
                                : StatusTone.danger,
                            badgeLabel:
                                summary.isCostDataComplete ? null : 'Estimasi',
                            subtitle: 'Laba Kotor - Pengeluaran Operasional',
                          ),
                          StatisticCard(
                            label: 'Margin Keuntungan',
                            value: summary.netProfitMarginPercent != null
                                ? '${summary.netProfitMarginPercent!.toStringAsFixed(1)}%'
                                : 'Tidak tersedia',
                            icon: LucideIcons.percent,
                            tone: StatusTone.info,
                            subtitle: summary.otherIncomeTotal > 0
                                ? 'Pemasukan lain: ${CurrencyFormatter.format(summary.otherIncomeTotal)}'
                                : 'Estimasi Laba Bersih / Omzet Bersih',
                          ),
                        ];

                        return Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.sm,
                          children: [
                            for (final c in cards)
                              SizedBox(width: itemWidth, child: c),
                          ],
                        );
                      },
                    ),

                    // Breakdown Pengeluaran per Kategori
                    if (summary.expensesByCategory.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        'Rincian Pengeluaran per Kategori',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            children: [
                              for (final entry
                                  in summary.expensesByCategory.entries)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 4,
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(entry.key),
                                      Text(
                                        CurrencyFormatter.format(entry.value),
                                        style: AppTypography.moneyStyle(
                                          context,
                                          fontSize: 14,
                                          color: context.semanticColors.danger,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],

                    // Riwayat Keuangan Kronologis
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      'Riwayat Keuangan (${visibleLedger.length})',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(right: AppSpacing.xs),
                            child: ChoiceChip(
                              label: const Text('Semua'),
                              selected: filter.ledgerFilter == null,
                              onSelected: (_) =>
                                  filterNotifier.setLedgerFilter(null),
                            ),
                          ),
                          for (final t in FinanceLedgerType.values)
                            Padding(
                              padding:
                                  const EdgeInsets.only(right: AppSpacing.xs),
                              child: ChoiceChip(
                                label: Text(t.label),
                                selected: filter.ledgerFilter == t,
                                onSelected: (_) =>
                                    filterNotifier.setLedgerFilter(t),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    AppDataTable<FinanceLedgerEntry>(
                      items: visibleLedger,
                      emptyTitle: 'Belum ada aktivitas keuangan pada periode ini',
                      emptySubtitle:
                          'Catat transaksi di Kasir atau pengeluaran operasional untuk mulai melihat pembukuan.',
                      columns: [
                        AppTableColumn<FinanceLedgerEntry>(
                          label: 'Tanggal',
                          flex: 2,
                          cellBuilder: (_, e) => Text(
                            DateFormatter.formatDateTime(
                              DateTime.fromMillisecondsSinceEpoch(e.dateMs),
                            ),
                          ),
                        ),
                        AppTableColumn<FinanceLedgerEntry>(
                          label: 'Jenis',
                          flex: 2,
                          cellBuilder: (_, e) => StatusBadge(
                            label: e.type.label,
                            tone: e.isInflow
                                ? StatusTone.success
                                : StatusTone.danger,
                            compact: true,
                          ),
                        ),
                        AppTableColumn<FinanceLedgerEntry>(
                          label: 'Keterangan',
                          flex: 3,
                          cellBuilder: (ctx, e) => Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                e.title,
                                style: Theme.of(ctx).textTheme.titleSmall,
                              ),
                              Text(
                                e.subtitle,
                                style: Theme.of(ctx).textTheme.bodySmall,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        AppTableColumn<FinanceLedgerEntry>(
                          label: 'Nominal',
                          flex: 2,
                          numeric: true,
                          cellBuilder: (ctx, e) => Text(
                            '${e.isInflow ? '+' : '-'}${CurrencyFormatter.format(e.amount)}',
                            style: AppTypography.moneyStyle(
                              ctx,
                              fontSize: 14,
                              color: e.isInflow
                                  ? ctx.semanticColors.success
                                  : ctx.semanticColors.danger,
                            ),
                          ),
                        ),
                      ],
                      mobileCardBuilder: (ctx, e) => Card(
                        child: ListTile(
                          title: Text(e.title),
                          subtitle: Text(
                            '${e.type.label} • ${DateFormatter.formatDate(DateTime.fromMillisecondsSinceEpoch(e.dateMs))}',
                          ),
                          trailing: Text(
                            '${e.isInflow ? '+' : '-'}${CurrencyFormatter.format(e.amount)}',
                            style: AppTypography.moneyStyle(
                              ctx,
                              fontSize: 14,
                              color: e.isInflow
                                  ? ctx.semanticColors.success
                                  : ctx.semanticColors.danger,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _OtherIncomeFormBody extends ConsumerStatefulWidget {
  const _OtherIncomeFormBody();

  @override
  ConsumerState<_OtherIncomeFormBody> createState() =>
      _OtherIncomeFormBodyState();
}

class _OtherIncomeFormBodyState extends ConsumerState<_OtherIncomeFormBody> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  DateTime _date = DateTime.now();
  String _method = 'Tunai';
  bool _saving = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref.read(financeRepositoryProvider).saveOtherIncome(
            title: _titleCtrl.text.trim(),
            amount: CurrencyFormatter.parse(_amountCtrl.text) ?? 0,
            incomeDate: _date,
            paymentMethod: _method,
            notes: _notesCtrl.text.trim(),
          );
      if (mounted) {
        AppSnackbar.showSuccess(context, 'Pemasukan lain berhasil dicatat.');
        Navigator.of(context).pop(true);
      }
    } on AppException catch (e) {
      if (mounted) AppSnackbar.showError(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppInputField(
            label: 'Sumber Pemasukan Lain',
            controller: _titleCtrl,
            isRequired: true,
            hintText: 'Contoh: Penjualan minyak jelantah / komisi titipan',
            validator: (v) =>
                AppValidators.requiredText(v, fieldName: 'Sumber pemasukan'),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppCurrencyInputField(
            label: 'Nominal',
            controller: _amountCtrl,
            isRequired: true,
            validator: (v) =>
                AppValidators.requiredAmount(v, fieldName: 'Nominal'),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: SecondaryButton(
                  label: DateFormatter.formatDate(_date),
                  icon: LucideIcons.calendar,
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null) setState(() => _date = picked);
                  },
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _method,
                  items: const [
                    DropdownMenuItem(value: 'Tunai', child: Text('Tunai')),
                    DropdownMenuItem(
                      value: 'Transfer Bank',
                      child: Text('Transfer Bank'),
                    ),
                    DropdownMenuItem(value: 'QRIS', child: Text('QRIS')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _method = v);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          AppInputField(
            label: 'Catatan (Opsional)',
            controller: _notesCtrl,
            maxLines: 2,
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              SecondaryButton(
                label: 'Batal',
                onPressed: _saving ? null : () => Navigator.of(context).pop(false),
              ),
              const SizedBox(width: AppSpacing.xs),
              PrimaryButton(
                label: 'Simpan',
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
