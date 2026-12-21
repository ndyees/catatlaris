import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/core/logging/app_logger.dart';
import 'package:catat_laris/core/utils/date_formatter.dart';
import 'package:catat_laris/core/utils/id_generator.dart';
import 'package:catat_laris/features/pos/data/pos_repository.dart';
import 'package:catat_laris/features/pos/domain/pos_models.dart';
import 'package:catat_laris/features/refunds/domain/refund_models.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final refundRepositoryProvider = Provider<RefundRepository>((ref) {
  return RefundRepository(ref.watch(appDatabaseProvider));
});

/// Repository pemrosesan Refund Penuh & Parsial secara atomik (PRD §6).
class RefundRepository {
  RefundRepository(this._db);

  final AppDatabase _db;

  Future<SaleDetailBundle> processRefund(ProcessRefundRequest request) async {
    final sale = await _db.salesDao.getSaleById(request.saleId);
    if (sale == null) {
      throw const NotFoundException('Transaksi asal tidak ditemukan.');
    }

    final saleItems = await _db.salesDao.getSaleItems(sale.id);
    final plan = RefundCalculator.computeAndValidate(
      sale: sale,
      saleItems: saleItems,
      request: request,
    );

    final refundDateTime = request.refundDate ?? DateTime.now();
    final refundEpoch = refundDateTime.millisecondsSinceEpoch;
    final now = DateTime.now().millisecondsSinceEpoch;

    final dayStart =
        DateFormatter.startOfDay(refundDateTime).millisecondsSinceEpoch;
    final dayEnd =
        DateFormatter.endOfDay(refundDateTime).millisecondsSinceEpoch;
    final existingRefunds =
        await _db.salesDao.countRefundsInRange(dayStart, dayEnd);
    final refundNumber = await _resolveUniqueRefundNumber(
      refundDateTime,
      existingRefunds + 1,
    );

    final refundId = IdGenerator.newId();
    final itemById = {for (final i in saleItems) i.id: i};

    final refundItemCompanions = <RefundItemsCompanion>[];
    final restockMap = <String, int>{};

    for (final reqItem in request.items) {
      final original = itemById[reqItem.saleItemId]!;
      refundItemCompanions.add(
        RefundItemsCompanion.insert(
          id: IdGenerator.newId(),
          refundId: refundId,
          saleItemId: original.id,
          quantity: reqItem.quantity,
          amount: plan.itemAmounts[original.id] ?? 0,
          unitCostSnapshot: Value(original.unitCost),
          restockItem: Value(reqItem.restockItem),
          itemCondition: Value(reqItem.itemCondition),
          createdAt: now,
        ),
      );

      // Kembalikan stok hanya jika pengguna menandai barang layak jual kembali
      // DAN produk mengaktifkan pelacakan stok (PRD §6.2 Aturan 7 & §7 Aturan 3).
      if (reqItem.restockItem && original.productId != null) {
        final product =
            await _db.catalogDao.getProductById(original.productId!);
        if (product != null && product.trackStock) {
          restockMap.update(
            product.id,
            (v) => v + reqItem.quantity,
            ifAbsent: () => reqItem.quantity,
          );
        }
      }
    }

    await _db.salesDao.insertRefundAtomically(
      refund: RefundsCompanion.insert(
        id: refundId,
        saleId: sale.id,
        refundNumber: refundNumber,
        refundType: plan.refundType,
        salesAdjustmentAmount: plan.salesAdjustmentAmount,
        cashRefundAmount: plan.cashRefundAmount,
        refundMethod: request.refundMethod.trim(),
        reason: request.reason.trim(),
        status: const Value('completed'),
        refundDate: refundEpoch,
        notes: Value(
          request.notes == null || request.notes!.trim().isEmpty
              ? null
              : request.notes!.trim(),
        ),
        createdAt: now,
      ),
      items: refundItemCompanions,
      updatedSaleItemRefundedQtys: plan.updatedItemRefundedQtys,
      saleId: sale.id,
      newRefundedSalesAmount: plan.newRefundedSalesAmount,
      newRefundedCashAmount: plan.newRefundedCashAmount,
      newRemainingBalance: plan.newRemainingBalance,
      newPaymentStatus: plan.newPaymentStatus,
      newSaleStatus: plan.newSaleStatus,
      onInsideTransaction: restockMap.isEmpty
          ? null
          : () async {
              for (final entry in restockMap.entries) {
                await _db.operationsDao.adjustProductStockAtomically(
                  productId: entry.key,
                  quantityChange: entry.value,
                  movementType: 'refund_restock',
                  referenceType: 'refund',
                  referenceId: refundId,
                  notes: 'Pengembalian stok refund $refundNumber',
                );
              }
            },
    );

    AppLogger.info(
      'Refund berhasil diproses',
      tag: 'Refund',
      data: {
        'refundNumber': refundNumber,
        'saleInvoice': sale.invoiceNumber,
        'type': plan.refundType,
        'salesAdj': plan.salesAdjustmentAmount,
        'cashRefund': plan.cashRefundAmount,
      },
    );

    return (await PosRepository(_db).getSaleDetailBundle(sale.id))!;
  }

  Future<String> _resolveUniqueRefundNumber(DateTime date, int startSeq) async {
    var seq = startSeq;
    while (true) {
      final candidate = IdGenerator.buildRefundNumber(date, seq);
      final existing = await (_db.select(_db.refunds)
            ..where((t) => t.refundNumber.equals(candidate)))
          .getSingleOrNull();
      if (existing == null) return candidate;
      seq++;
    }
  }
}
