import 'package:catat_laris/core/database/tables/catalog_tables.dart';
import 'package:drift/drift.dart';

/// Tabel `payment_methods` — metode pembayaran yang dapat dikonfigurasi (PRD §4.2).
@DataClassName('PaymentMethodRecord')
class PaymentMethods extends Table {
  @override
  String get tableName => 'payment_methods';

  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get type => text()(); // cash, bank_transfer, qris, other
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Tabel `sales` — header transaksi penjualan POS (terpisah dari riwayat pembayaran).
@DataClassName('SaleRecord')
@TableIndex(name: 'idx_sales_sale_date', columns: {#saleDate})
@TableIndex(name: 'idx_sales_payment_status', columns: {#paymentStatus})
class Sales extends Table {
  @override
  String get tableName => 'sales';

  TextColumn get id => text()();
  TextColumn get invoiceNumber => text().unique()();
  IntColumn get saleDate => integer()();
  TextColumn get orderType => text()(); // dine_in, takeaway, delivery
  TextColumn get customerName => text().nullable()();
  TextColumn get customerPhone => text().nullable()();
  TextColumn get notes => text().nullable()();
  IntColumn get subtotal => integer()();
  IntColumn get discountAmount => integer().withDefault(const Constant(0))();
  IntColumn get additionalFee => integer().withDefault(const Constant(0))();
  IntColumn get totalAmount => integer()();
  IntColumn get paidAmount => integer().withDefault(const Constant(0))();
  IntColumn get refundedSalesAmount =>
      integer().withDefault(const Constant(0))();
  IntColumn get refundedCashAmount =>
      integer().withDefault(const Constant(0))();
  IntColumn get remainingBalance => integer().withDefault(const Constant(0))();
  TextColumn get paymentStatus => text()(); // paid, partial, unpaid, refunded
  TextColumn get saleStatus =>
      text()(); // completed, partially_refunded, refunded, cancelled
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => const [
        'CHECK (subtotal >= 0)',
        'CHECK (discount_amount >= 0)',
        'CHECK (additional_fee >= 0)',
        'CHECK (total_amount >= 0)',
        'CHECK (paid_amount >= 0)',
        'CHECK (refunded_sales_amount >= 0)',
        'CHECK (refunded_cash_amount >= 0)',
        'CHECK (remaining_balance >= 0)',
      ];
}

/// Tabel `sale_items` — snapshot detail item penjualan (PRD §10.4).
/// `unitCost` bernilai `NULL` jika harga modal produk belum tersedia saat transaksi.
@DataClassName('SaleItemRecord')
@TableIndex(name: 'idx_sale_items_sale_id', columns: {#saleId})
class SaleItems extends Table {
  @override
  String get tableName => 'sale_items';

  TextColumn get id => text()();
  TextColumn get saleId =>
      text().references(Sales, #id, onDelete: KeyAction.restrict)();
  TextColumn get productId => text()
      .nullable()
      .references(Products, #id, onDelete: KeyAction.setNull)();
  TextColumn get variantId => text()
      .nullable()
      .references(ProductVariants, #id, onDelete: KeyAction.setNull)();
  TextColumn get productNameSnapshot => text()();
  TextColumn get variantNameSnapshot => text().nullable()();
  IntColumn get unitPrice => integer()();
  IntColumn get modifierTotalPerUnit =>
      integer().withDefault(const Constant(0))();
  IntColumn get unitCost => integer().nullable()();
  IntColumn get modifierCostPerUnit => integer().nullable()();
  IntColumn get quantity => integer()();
  IntColumn get refundedQuantity => integer().withDefault(const Constant(0))();
  IntColumn get discountAmount => integer().withDefault(const Constant(0))();
  IntColumn get subtotal => integer()();
  TextColumn get notes => text().nullable()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => const [
        'CHECK (unit_price >= 0)',
        'CHECK (modifier_total_per_unit >= 0)',
        'CHECK (unit_cost IS NULL OR unit_cost >= 0)',
        'CHECK (modifier_cost_per_unit IS NULL OR modifier_cost_per_unit >= 0)',
        'CHECK (quantity > 0)',
        'CHECK (refunded_quantity >= 0)',
        'CHECK (discount_amount >= 0)',
        'CHECK (subtotal >= 0)',
      ];
}

/// Tabel `sale_item_modifiers` — snapshot modifier per item transaksi.
@DataClassName('SaleItemModifierRecord')
@TableIndex(name: 'idx_sale_item_modifiers_item', columns: {#saleItemId})
class SaleItemModifiers extends Table {
  @override
  String get tableName => 'sale_item_modifiers';

  TextColumn get id => text()();
  TextColumn get saleItemId =>
      text().references(SaleItems, #id, onDelete: KeyAction.restrict)();
  TextColumn get modifierItemId => text()
      .nullable()
      .references(ModifierGroupItems, #id, onDelete: KeyAction.setNull)();
  TextColumn get modifierNameSnapshot => text()();
  IntColumn get priceDelta => integer().withDefault(const Constant(0))();
  IntColumn get costDelta => integer().nullable()();
  IntColumn get quantity => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => const [
        'CHECK (quantity > 0)',
      ];
}

/// Tabel `payments` — riwayat pembayaran append-only (termasuk pembayaran lanjutan).
@DataClassName('PaymentRecord')
@TableIndex(name: 'idx_payments_sale_id', columns: {#saleId})
@TableIndex(name: 'idx_payments_payment_date', columns: {#paymentDate})
class Payments extends Table {
  @override
  String get tableName => 'payments';

  TextColumn get id => text()();
  TextColumn get saleId =>
      text().references(Sales, #id, onDelete: KeyAction.restrict)();
  TextColumn get paymentMethodId => text()
      .nullable()
      .references(PaymentMethods, #id, onDelete: KeyAction.setNull)();
  TextColumn get paymentMethodName => text()();
  IntColumn get amount => integer()();
  IntColumn get tenderedAmount => integer()();
  IntColumn get changeAmount => integer().withDefault(const Constant(0))();
  IntColumn get paymentDate => integer()();
  TextColumn get referenceNumber => text().nullable()();
  TextColumn get notes => text().nullable()();
  BoolColumn get isInitialPayment =>
      boolean().withDefault(const Constant(true))();
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => const [
        'CHECK (amount > 0)',
        'CHECK (tendered_amount >= 0)',
        'CHECK (change_amount >= 0)',
      ];
}

/// Tabel `refunds` — header refund penuh dan parsial (PRD §6).
@DataClassName('RefundRecord')
@TableIndex(name: 'idx_refunds_sale_id', columns: {#saleId})
@TableIndex(name: 'idx_refunds_refund_date', columns: {#refundDate})
class Refunds extends Table {
  @override
  String get tableName => 'refunds';

  TextColumn get id => text()();
  TextColumn get saleId =>
      text().references(Sales, #id, onDelete: KeyAction.restrict)();
  TextColumn get refundNumber => text().unique()();
  TextColumn get refundType => text()(); // full, partial
  IntColumn get salesAdjustmentAmount => integer()();
  IntColumn get cashRefundAmount => integer()();
  TextColumn get refundMethod => text()();
  TextColumn get reason => text()();
  TextColumn get status => text().withDefault(const Constant('completed'))();
  IntColumn get refundDate => integer()();
  TextColumn get notes => text().nullable()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => const [
        'CHECK (sales_adjustment_amount >= 0)',
        'CHECK (cash_refund_amount >= 0)',
      ];
}

/// Tabel `refund_items` — detail item yang dikembalikan dalam sebuah refund.
@DataClassName('RefundItemRecord')
@TableIndex(name: 'idx_refund_items_refund_id', columns: {#refundId})
@TableIndex(name: 'idx_refund_items_sale_item_id', columns: {#saleItemId})
class RefundItems extends Table {
  @override
  String get tableName => 'refund_items';

  TextColumn get id => text()();
  TextColumn get refundId =>
      text().references(Refunds, #id, onDelete: KeyAction.restrict)();
  TextColumn get saleItemId =>
      text().references(SaleItems, #id, onDelete: KeyAction.restrict)();
  IntColumn get quantity => integer()();
  IntColumn get amount => integer()();
  IntColumn get unitCostSnapshot => integer().nullable()();
  BoolColumn get restockItem => boolean().withDefault(const Constant(false))();
  TextColumn get itemCondition =>
      text().withDefault(const Constant('damaged'))(); // good, damaged
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => const [
        'CHECK (quantity > 0)',
        'CHECK (amount >= 0)',
      ];
}
