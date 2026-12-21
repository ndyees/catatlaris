import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/tables/sales_tables.dart';
import 'package:drift/drift.dart';

part 'sales_dao.g.dart';

/// Data Access Object untuk Transaksi Penjualan, Item Snapshot, Pembayaran, dan Refund.
@DriftAccessor(
  tables: [
    PaymentMethods,
    Sales,
    SaleItems,
    SaleItemModifiers,
    Payments,
    Refunds,
    RefundItems,
  ],
)
class SalesDao extends DatabaseAccessor<AppDatabase> with _$SalesDaoMixin {
  SalesDao(super.db);

  // ---- Payment Methods ----

  Stream<List<PaymentMethodRecord>> watchPaymentMethods({
    bool activeOnly = true,
  }) {
    final query = select(paymentMethods)
      ..orderBy([
        (t) => OrderingTerm.asc(t.sortOrder),
        (t) => OrderingTerm.asc(t.name),
      ]);
    if (activeOnly) {
      query.where((t) => t.isActive.equals(true));
    }
    return query.watch();
  }

  Future<void> insertPaymentMethod(PaymentMethodsCompanion companion) {
    return into(paymentMethods).insert(companion);
  }

  Future<int> updatePaymentMethod(
    String id,
    PaymentMethodsCompanion companion,
  ) {
    return (update(paymentMethods)..where((t) => t.id.equals(id)))
        .write(companion);
  }

  // ---- Sales & Sequence Numbers ----

  Future<int> countSalesInRange(int startMs, int endMs) async {
    final countExp = sales.id.count();
    final query = selectOnly(sales)
      ..addColumns([countExp])
      ..where(sales.saleDate.isBetweenValues(startMs, endMs));
    final row = await query.getSingle();
    return row.read(countExp) ?? 0;
  }

  Future<int> countRefundsInRange(int startMs, int endMs) async {
    final countExp = refunds.id.count();
    final query = selectOnly(refunds)
      ..addColumns([countExp])
      ..where(refunds.refundDate.isBetweenValues(startMs, endMs));
    final row = await query.getSingle();
    return row.read(countExp) ?? 0;
  }

  Stream<List<SaleRecord>> watchSales({
    int? startMs,
    int? endMs,
    String? paymentStatus,
    String? searchQuery,
  }) {
    final query = select(sales)
      ..orderBy([(t) => OrderingTerm.desc(t.saleDate)]);

    query.where((t) {
      Expression<bool> predicate = const Constant(true);
      if (startMs != null && endMs != null) {
        predicate = predicate & t.saleDate.isBetweenValues(startMs, endMs);
      }
      if (paymentStatus != null && paymentStatus.isNotEmpty) {
        predicate = predicate & t.paymentStatus.equals(paymentStatus);
      }
      if (searchQuery != null && searchQuery.trim().isNotEmpty) {
        final pattern = '%${searchQuery.trim().toLowerCase()}%';
        predicate = predicate &
            (t.invoiceNumber.lower().like(pattern) |
                t.customerName.lower().like(pattern) |
                t.notes.lower().like(pattern));
      }
      return predicate;
    });

    return query.watch();
  }

  Future<SaleRecord?> getSaleById(String saleId) {
    return (select(sales)..where((t) => t.id.equals(saleId))).getSingleOrNull();
  }

  Future<List<SaleItemRecord>> getSaleItems(String saleId) {
    return (select(saleItems)
          ..where((t) => t.saleId.equals(saleId))
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();
  }

  Future<List<SaleItemModifierRecord>> getSaleItemModifiers(String saleItemId) {
    return (select(saleItemModifiers)
          ..where((t) => t.saleItemId.equals(saleItemId)))
        .get();
  }

  Future<List<PaymentRecord>> getPaymentsForSale(String saleId) {
    return (select(payments)
          ..where((t) => t.saleId.equals(saleId))
          ..orderBy([(t) => OrderingTerm.asc(t.paymentDate)]))
        .get();
  }

  Stream<List<PaymentRecord>> watchPaymentsForSale(String saleId) {
    return (select(payments)
          ..where((t) => t.saleId.equals(saleId))
          ..orderBy([(t) => OrderingTerm.asc(t.paymentDate)]))
        .watch();
  }

  Future<List<RefundRecord>> getRefundsForSale(String saleId) {
    return (select(refunds)
          ..where((t) => t.saleId.equals(saleId))
          ..orderBy([(t) => OrderingTerm.desc(t.refundDate)]))
        .get();
  }

  Future<List<RefundItemRecord>> getRefundItems(String refundId) {
    return (select(refundItems)..where((t) => t.refundId.equals(refundId)))
        .get();
  }

  /// Menyimpan header penjualan, seluruh item snapshot, modifier snapshot,
  /// dan pembayaran awal (opsional bila belum lunas) dalam satu transaksi atomik.
  Future<void> insertSaleAtomically({
    required SalesCompanion sale,
    required List<SaleItemsCompanion> items,
    required List<SaleItemModifiersCompanion> itemModifiers,
    PaymentsCompanion? initialPayment,
    Future<void> Function()? onInsideTransaction,
  }) {
    return transaction(() async {
      await into(sales).insert(sale);
      for (final item in items) {
        await into(saleItems).insert(item);
      }
      for (final mod in itemModifiers) {
        await into(saleItemModifiers).insert(mod);
      }
      if (initialPayment != null) {
        await into(payments).insert(initialPayment);
      }
      if (onInsideTransaction != null) {
        await onInsideTransaction();
      }
    });
  }

  /// Menambahkan pembayaran lanjutan tanpa membuat transaksi penjualan baru (PRD §4.2.1 & §11.1).
  Future<void> addFollowUpPaymentAtomically({
    required PaymentsCompanion payment,
    required String saleId,
    required int newPaidAmount,
    required int newRemainingBalance,
    required String newPaymentStatus,
  }) {
    return transaction(() async {
      await into(payments).insert(payment);
      await (update(sales)..where((t) => t.id.equals(saleId))).write(
        SalesCompanion(
          paidAmount: Value(newPaidAmount),
          remainingBalance: Value(newRemainingBalance),
          paymentStatus: Value(newPaymentStatus),
          updatedAt: Value(DateTime.now().millisecondsSinceEpoch),
        ),
      );
    });
  }

  /// Mencatat refund penuh/parsial, item refund, serta pembaruan saldo penjualan secara atomik.
  Future<void> insertRefundAtomically({
    required RefundsCompanion refund,
    required List<RefundItemsCompanion> items,
    required Map<String, int> updatedSaleItemRefundedQtys,
    required String saleId,
    required int newRefundedSalesAmount,
    required int newRefundedCashAmount,
    required int newRemainingBalance,
    required String newPaymentStatus,
    required String newSaleStatus,
    Future<void> Function()? onInsideTransaction,
  }) {
    return transaction(() async {
      await into(refunds).insert(refund);
      for (final item in items) {
        await into(refundItems).insert(item);
      }
      for (final entry in updatedSaleItemRefundedQtys.entries) {
        await (update(saleItems)..where((t) => t.id.equals(entry.key))).write(
          SaleItemsCompanion(refundedQuantity: Value(entry.value)),
        );
      }
      await (update(sales)..where((t) => t.id.equals(saleId))).write(
        SalesCompanion(
          refundedSalesAmount: Value(newRefundedSalesAmount),
          refundedCashAmount: Value(newRefundedCashAmount),
          remainingBalance: Value(newRemainingBalance),
          paymentStatus: Value(newPaymentStatus),
          saleStatus: Value(newSaleStatus),
          updatedAt: Value(DateTime.now().millisecondsSinceEpoch),
        ),
      );
      if (onInsideTransaction != null) {
        await onInsideTransaction();
      }
    });
  }
}
