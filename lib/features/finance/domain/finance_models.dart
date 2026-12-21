import 'dart:math' as math;

import 'package:catat_laris/core/database/app_database.dart';

/// Preset periode filter laporan keuangan (PRD §4.4).
enum FinancePeriodPreset {
  today('Hari Ini'),
  week('Minggu Ini'),
  month('Bulan Ini'),
  custom('Periode Khusus');

  const FinancePeriodPreset(this.label);
  final String label;
}

/// Jenis entri pada buku riwayat keuangan sederhana.
enum FinanceLedgerType {
  sale('Penjualan'),
  payment('Pembayaran Diterima'),
  refund('Refund'),
  expense('Pengeluaran'),
  otherIncome('Pemasukan Lain');

  const FinanceLedgerType(this.label);
  final String label;
}

/// Satu baris kronologis riwayat keuangan untuk tampilan UI dan ekspor.
class FinanceLedgerEntry {
  const FinanceLedgerEntry({
    required this.id,
    required this.type,
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.dateMs,
    required this.isInflow,
    this.referenceId,
  });

  final String id;
  final FinanceLedgerType type;
  final String title;
  final String subtitle;
  final int amount;
  final int dateMs;
  final bool isInflow;
  final String? referenceId;
}

/// Ringkasan pembukuan sederhana UMKM kuliner sesuai rumus PRD §4.4.2 & §11.
class FinancialSummary {
  const FinancialSummary({
    required this.startDate,
    required this.endDate,
    required this.grossSales,
    required this.salesRefundTotal,
    required this.netSales,
    required this.transactionCount,
    required this.refundCount,
    required this.paymentsReceived,
    required this.cashRefunded,
    required this.netSalesCashFlow,
    required this.otherIncomeTotal,
    required this.outstandingReceivables,
    required this.knownCogs,
    required this.grossProfit,
    required this.operatingExpenses,
    required this.estimatedNetProfit,
    required this.netProfitMarginPercent,
    required this.totalSoldUnits,
    required this.knownCostUnits,
    required this.missingCostLineCount,
    required this.expensesByCategory,
    required this.expenses,
    required this.otherIncomes,
    required this.ledgerEntries,
  });

  final DateTime startDate;
  final DateTime endDate;

  // Penjualan & Refund (berbasis tanggal penjualan & tanggal refund)
  final int grossSales;
  final int salesRefundTotal;
  final int netSales;
  final int transactionCount;
  final int refundCount;

  // Arus Kas & Piutang (terpisah dari Omzet penjualan per PRD §11.1)
  final int paymentsReceived;
  final int cashRefunded;
  final int netSalesCashFlow;
  final int otherIncomeTotal;
  final int outstandingReceivables;

  // HPP, Laba & Margin (PRD §4.4.2)
  final int knownCogs;
  final int grossProfit;
  final int operatingExpenses;
  final int estimatedNetProfit;

  /// Bernilai `null` jika `netSales <= 0` (ditampilkan "Tidak tersedia").
  final double? netProfitMarginPercent;

  // Indikator Kelengkapan Data Modal (PRD §4.3.1 & §11.3)
  final int totalSoldUnits;
  final int knownCostUnits;
  final int missingCostLineCount;

  double get costCompletenessPercent {
    if (totalSoldUnits <= 0) return 100.0;
    return (knownCostUnits / totalSoldUnits) * 100.0;
  }

  bool get isCostDataComplete => missingCostLineCount == 0;

  final Map<String, int> expensesByCategory;
  final List<ExpenseRecord> expenses;
  final List<OtherIncomeRecord> otherIncomes;
  final List<FinanceLedgerEntry> ledgerEntries;
}

/// Kalkulator murni pembukuan sederhana Catat Laris (docs/BUSINESS_RULES.md §5).
abstract final class FinanceCalculator {
  static FinancialSummary calculate({
    required DateTime startDate,
    required DateTime endDate,
    required List<SaleRecord> sales,
    required List<SaleItemRecord> saleItems,
    required List<PaymentRecord> payments,
    required List<RefundRecord> refunds,
    required List<RefundItemRecord> refundItems,
    required List<ExpenseRecord> expenses,
    required List<OtherIncomeRecord> otherIncomes,
    required Map<String, String> expenseCategoryNames,
    required int outstandingReceivables,
  }) {
    // 1. Omzet Penjualan (berbasis sale_date & refund_date per PRD §11.2)
    final grossSales = sales.fold<int>(0, (sum, s) => sum + s.totalAmount);
    final salesRefundTotal =
        refunds.fold<int>(0, (sum, r) => sum + r.salesAdjustmentAmount);
    final netSales = grossSales - salesRefundTotal;

    // 2. Arus Kas (terpisah dari omzet; pembayaran susulan BUKAN penjualan baru)
    final paymentsReceived =
        payments.fold<int>(0, (sum, p) => sum + p.amount);
    final cashRefunded =
        refunds.fold<int>(0, (sum, r) => sum + r.cashRefundAmount);
    final netSalesCashFlow = paymentsReceived - cashRefunded;
    final otherIncomeTotal =
        otherIncomes.fold<int>(0, (sum, i) => sum + i.amount);

    // 3. HPP Snapshot & Kelengkapan Data Modal (harga modal NULL TIDAK dianggap 0!)
    var grossKnownCogs = 0;
    var totalSoldUnits = 0;
    var knownCostUnits = 0;
    var missingCostLineCount = 0;

    for (final item in saleItems) {
      totalSoldUnits += item.quantity;
      if (item.unitCost != null) {
        knownCostUnits += item.quantity;
        final unitTotalCost =
            item.unitCost! + (item.modifierCostPerUnit ?? 0);
        grossKnownCogs += unitTotalCost * item.quantity;
      } else {
        missingCostLineCount++;
      }
    }

    // Kurangi HPP untuk item yang direfund (jika snapshot modal tersedia)
    var refundedKnownCogs = 0;
    for (final rItem in refundItems) {
      if (rItem.unitCostSnapshot != null) {
        refundedKnownCogs += rItem.unitCostSnapshot! * rItem.quantity;
      }
    }
    final knownCogs = math.max(0, grossKnownCogs - refundedKnownCogs);

    // 4. Laba Kotor, Pengeluaran, Estimasi Laba Bersih & Margin (PRD §4.4.2)
    final grossProfit = netSales - knownCogs;
    final operatingExpenses =
        expenses.fold<int>(0, (sum, e) => sum + e.amount);
    final estimatedNetProfit = grossProfit - operatingExpenses;
    final double? marginPercent =
        netSales > 0 ? (estimatedNetProfit / netSales) * 100.0 : null;

    // 5. Breakdown Pengeluaran per Kategori
    final expensesByCategory = <String, int>{};
    for (final e in expenses) {
      final catName = expenseCategoryNames[e.expenseCategoryId] ?? 'Lainnya';
      expensesByCategory.update(
        catName,
        (v) => v + e.amount,
        ifAbsent: () => e.amount,
      );
    }

    // 6. Buku Riwayat Keuangan Kronologis
    final ledger = <FinanceLedgerEntry>[
      for (final s in sales)
        FinanceLedgerEntry(
          id: 'sale_${s.id}',
          type: FinanceLedgerType.sale,
          title: 'Penjualan ${s.invoiceNumber}',
          subtitle: s.customerName != null
              ? 'Pelanggan: ${s.customerName!}'
              : 'Transaksi POS',
          amount: s.totalAmount,
          dateMs: s.saleDate,
          isInflow: true,
          referenceId: s.id,
        ),
      for (final p in payments)
        FinanceLedgerEntry(
          id: 'pay_${p.id}',
          type: FinanceLedgerType.payment,
          title: p.isInitialPayment
              ? 'Pembayaran (${p.paymentMethodName})'
              : 'Pelunasan Piutang (${p.paymentMethodName})',
          subtitle: p.notes ?? 'Kas masuk penjualan',
          amount: p.amount,
          dateMs: p.paymentDate,
          isInflow: true,
          referenceId: p.saleId,
        ),
      for (final r in refunds)
        FinanceLedgerEntry(
          id: 'ref_${r.id}',
          type: FinanceLedgerType.refund,
          title: 'Refund ${r.refundNumber}',
          subtitle: '${r.reason} (${r.refundMethod})',
          amount: r.salesAdjustmentAmount,
          dateMs: r.refundDate,
          isInflow: false,
          referenceId: r.saleId,
        ),
      for (final e in expenses)
        FinanceLedgerEntry(
          id: 'exp_${e.id}',
          type: FinanceLedgerType.expense,
          title: e.title,
          subtitle:
              '${expenseCategoryNames[e.expenseCategoryId] ?? 'Pengeluaran'} • ${e.paymentMethod}',
          amount: e.amount,
          dateMs: e.expenseDate,
          isInflow: false,
          referenceId: e.id,
        ),
      for (final inc in otherIncomes)
        FinanceLedgerEntry(
          id: 'inc_${inc.id}',
          type: FinanceLedgerType.otherIncome,
          title: inc.title,
          subtitle: 'Pemasukan lain • ${inc.paymentMethod}',
          amount: inc.amount,
          dateMs: inc.incomeDate,
          isInflow: true,
          referenceId: inc.id,
        ),
    ]..sort((a, b) => b.dateMs.compareTo(a.dateMs));

    return FinancialSummary(
      startDate: startDate,
      endDate: endDate,
      grossSales: grossSales,
      salesRefundTotal: salesRefundTotal,
      netSales: netSales,
      transactionCount: sales.length,
      refundCount: refunds.length,
      paymentsReceived: paymentsReceived,
      cashRefunded: cashRefunded,
      netSalesCashFlow: netSalesCashFlow,
      otherIncomeTotal: otherIncomeTotal,
      outstandingReceivables: outstandingReceivables,
      knownCogs: knownCogs,
      grossProfit: grossProfit,
      operatingExpenses: operatingExpenses,
      estimatedNetProfit: estimatedNetProfit,
      netProfitMarginPercent: marginPercent,
      totalSoldUnits: totalSoldUnits,
      knownCostUnits: knownCostUnits,
      missingCostLineCount: missingCostLineCount,
      expensesByCategory: expensesByCategory,
      expenses: expenses,
      otherIncomes: otherIncomes,
      ledgerEntries: ledger,
    );
  }
}
