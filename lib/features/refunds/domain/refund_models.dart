import 'dart:math' as math;

import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/features/pos/domain/pos_models.dart';

/// Input per baris item yang dikembalikan saat proses refund.
class RefundItemRequest {
  const RefundItemRequest({
    required this.saleItemId,
    required this.quantity,
    this.restockItem = false,
    this.itemCondition = 'damaged',
  });

  final String saleItemId;
  final int quantity;
  final bool restockItem;
  final String itemCondition; // 'good' | 'damaged'
}

/// Request pemrosesan refund penuh maupun parsial (PRD §6).
class ProcessRefundRequest {
  const ProcessRefundRequest({
    required this.saleId,
    required this.isFullRefund,
    required this.items,
    required this.cashRefundAmount,
    required this.refundMethod,
    required this.reason,
    this.customSalesAdjustmentAmount,
    this.notes,
    this.refundDate,
  });

  final String saleId;
  final bool isFullRefund;
  final List<RefundItemRequest> items;

  /// Nilai penyesuaian omzet opsional (jika null, dihitung otomatis dari item yang direfund).
  final int? customSalesAdjustmentAmount;

  /// Uang nyata yang dikembalikan ke pelanggan (wajib <= pembayaran diterima bersih).
  final int cashRefundAmount;
  final String refundMethod;
  final String reason;
  final String? notes;
  final DateTime? refundDate;
}

/// Hasil kalkulasi validasi refund sebelum disimpan ke SQLite.
class ComputedRefundPlan {
  const ComputedRefundPlan({
    required this.refundType,
    required this.salesAdjustmentAmount,
    required this.cashRefundAmount,
    required this.itemAmounts,
    required this.updatedItemRefundedQtys,
    required this.newRefundedSalesAmount,
    required this.newRefundedCashAmount,
    required this.newRemainingBalance,
    required this.newPaymentStatus,
    required this.newSaleStatus,
  });

  final String refundType; // 'full' | 'partial'
  final int salesAdjustmentAmount;
  final int cashRefundAmount;
  final Map<String, int> itemAmounts;
  final Map<String, int> updatedItemRefundedQtys;
  final int newRefundedSalesAmount;
  final int newRefundedCashAmount;
  final int newRemainingBalance;
  final String newPaymentStatus;
  final String newSaleStatus;
}

/// Kalkulator & validator aturan bisnis Refund (docs/BUSINESS_RULES.md §4 & PRD §6.2).
abstract final class RefundCalculator {
  /// Menghitung nilai proporsional per item saat direfund.
  static int computeLineRefundValue(SaleItemRecord item, int requestQty) {
    if (requestQty <= 0 || item.quantity <= 0) return 0;
    if (requestQty >= item.quantity) return item.subtotal;
    return (item.subtotal * requestQty) ~/ item.quantity;
  }

  /// Memvalidasi seluruh batas refund dan menghitung saldo transaksi sesudah refund.
  static ComputedRefundPlan computeAndValidate({
    required SaleRecord sale,
    required List<SaleItemRecord> saleItems,
    required ProcessRefundRequest request,
  }) {
    if (sale.saleStatus == 'refunded' || sale.saleStatus == 'cancelled') {
      throw const ValidationException(
        'Transaksi ini sudah direfund penuh atau dibatalkan.',
      );
    }
    if (request.reason.trim().isEmpty) {
      throw const ValidationException('Alasan refund wajib diisi.');
    }
    if (request.refundMethod.trim().isEmpty) {
      throw const ValidationException('Metode pengembalian dana wajib dipilih.');
    }

    final maxRefundableSales =
        math.max(0, sale.totalAmount - sale.refundedSalesAmount);
    final maxRefundableCash =
        math.max(0, sale.paidAmount - sale.refundedCashAmount);

    if (maxRefundableSales <= 0) {
      throw const ValidationException(
        'Seluruh nilai transaksi ini telah direfund sebelumnya.',
      );
    }

    final itemById = {for (final i in saleItems) i.id: i};
    final itemAmounts = <String, int>{};
    final updatedItemQtys = <String, int>{};

    var computedItemsTotal = 0;

    if (request.items.isEmpty) {
      throw const ValidationException(
        'Pilih minimal satu item yang akan direfund.',
      );
    }

    for (final reqItem in request.items) {
      final original = itemById[reqItem.saleItemId];
      if (original == null) {
        throw const ValidationException('Item transaksi tidak ditemukan.');
      }
      if (reqItem.quantity <= 0) {
        throw const ValidationException('Kuantitas refund harus lebih dari 0.');
      }
      final remainingQty = original.quantity - original.refundedQuantity;
      if (reqItem.quantity > remainingQty) {
        throw ValidationException(
          'Kuantitas refund "${original.productNameSnapshot}" melebihi sisa yang dapat direfund ($remainingQty).',
        );
      }

      final lineVal = computeLineRefundValue(original, reqItem.quantity);
      itemAmounts[original.id] = lineVal;
      updatedItemQtys[original.id] = original.refundedQuantity + reqItem.quantity;
      computedItemsTotal += lineVal;
    }

    final allItemsFullyRefunded = saleItems.every((item) {
      final nextRefunded = updatedItemQtys[item.id] ?? item.refundedQuantity;
      return nextRefunded >= item.quantity;
    });

    final int salesAdjustment;
    if (request.isFullRefund || allItemsFullyRefunded) {
      salesAdjustment = maxRefundableSales;
    } else if (request.customSalesAdjustmentAmount != null) {
      salesAdjustment = request.customSalesAdjustmentAmount!;
    } else {
      salesAdjustment = math.min(computedItemsTotal, maxRefundableSales);
    }

    if (salesAdjustment <= 0) {
      throw const ValidationException('Nominal penyesuaian refund harus > Rp 0.');
    }
    if (salesAdjustment > maxRefundableSales) {
      throw ValidationException(
        'Nominal refund melebihi sisa nilai transaksi yang dapat direfund ($maxRefundableSales).',
      );
    }

    // PRD §6.2 Aturan 8: Refund dana tidak boleh melebihi pembayaran yang benar-benar diterima!
    if (request.cashRefundAmount < 0) {
      throw const ValidationException(
        'Nominal pengembalian dana tidak boleh negatif.',
      );
    }
    if (request.cashRefundAmount > maxRefundableCash) {
      throw ValidationException(
        'Pengembalian dana (${request.cashRefundAmount}) tidak boleh melebihi pembayaran diterima bersih ($maxRefundableCash).',
      );
    }
    if (request.cashRefundAmount > salesAdjustment) {
      throw ValidationException(
        'Pengembalian dana (${request.cashRefundAmount}) tidak boleh melebihi nilai item/transaksi yang direfund ($salesAdjustment).',
      );
    }

    final newRefundedSales = sale.refundedSalesAmount + salesAdjustment;
    final newRefundedCash = sale.refundedCashAmount + request.cashRefundAmount;
    final newRemaining = SaleBalanceCalculator.computeRemainingBalance(
      totalAmount: sale.totalAmount,
      paidAmount: sale.paidAmount,
      refundedSalesAmount: newRefundedSales,
      refundedCashAmount: newRefundedCash,
    );
    final newPaymentStatus = SaleBalanceCalculator.derivePaymentStatus(
      totalAmount: sale.totalAmount,
      paidAmount: sale.paidAmount,
      refundedSalesAmount: newRefundedSales,
      refundedCashAmount: newRefundedCash,
    );
    final isNowFull = newRefundedSales >= sale.totalAmount;
    final newSaleStatus = isNowFull ? 'refunded' : 'partially_refunded';

    return ComputedRefundPlan(
      refundType: (request.isFullRefund || isNowFull) ? 'full' : 'partial',
      salesAdjustmentAmount: salesAdjustment,
      cashRefundAmount: request.cashRefundAmount,
      itemAmounts: itemAmounts,
      updatedItemRefundedQtys: updatedItemQtys,
      newRefundedSalesAmount: newRefundedSales,
      newRefundedCashAmount: newRefundedCash,
      newRemainingBalance: newRemaining,
      newPaymentStatus: newPaymentStatus,
      newSaleStatus: newSaleStatus,
    );
  }
}
