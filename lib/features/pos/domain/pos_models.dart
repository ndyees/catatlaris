import 'dart:math' as math;

import 'package:catat_laris/core/database/app_database.dart';

/// Jenis pesanan POS (PRD §4.2).
enum OrderType {
  dineIn('dine_in', 'Dine-in'),
  takeaway('takeaway', 'Takeaway'),
  delivery('delivery', 'Delivery');

  const OrderType(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static OrderType fromDb(String value) {
    return OrderType.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => OrderType.dineIn,
    );
  }
}

/// Mode pembayaran saat checkout POS (PRD §4.2.1).
enum CheckoutPaymentMode {
  paid('paid', 'Lunas'),
  partial('partial', 'Sebagian'),
  unpaid('unpaid', 'Belum Lunas');

  const CheckoutPaymentMode(this.dbValue, this.label);

  final String dbValue;
  final String label;
}

/// Modifier terpilih pada satu item keranjang.
class SelectedModifier {
  const SelectedModifier({
    required this.modifierItemId,
    required this.name,
    required this.priceDelta,
    this.costDelta,
    this.quantity = 1,
  });

  final String modifierItemId;
  final String name;
  final int priceDelta;
  final int? costDelta;
  final int quantity;
}

/// Item baris di dalam keranjang POS.
class CartItem {
  const CartItem({
    required this.lineId,
    required this.product,
    this.variant,
    this.modifiers = const [],
    this.quantity = 1,
    this.itemDiscountAmount = 0,
    this.notes,
  });

  final String lineId;
  final ProductRecord product;
  final ProductVariantRecord? variant;
  final List<SelectedModifier> modifiers;
  final int quantity;
  final int itemDiscountAmount;
  final String? notes;

  int get unitPrice => variant?.sellingPrice ?? product.sellingPrice;

  /// Harga modal snapshot opsional: `null` jika tidak diketahui (PRD §4.3.1).
  int? get unitCost => variant != null ? variant!.costPrice : product.costPrice;

  int get modifierUnitPrice =>
      modifiers.fold(0, (sum, m) => sum + (m.priceDelta * m.quantity));

  int? get modifierUnitCost {
    final known = modifiers.where((m) => m.costDelta != null).toList();
    if (known.isEmpty) return null;
    return known.fold<int>(0, (sum, m) => sum + (m.costDelta! * m.quantity));
  }

  int get grossSubtotal => (unitPrice + modifierUnitPrice) * quantity;

  int get clampedDiscount =>
      math.min(math.max(0, itemDiscountAmount), grossSubtotal);

  int get subtotal => grossSubtotal - clampedDiscount;

  /// Kunci penggabungan item identik (produk + varian + modifier + catatan sama).
  String get mergeSignature {
    final modSig = modifiers
        .map((m) => '${m.modifierItemId}:${m.quantity}')
        .toList()
      ..sort();
    return '${product.id}|${variant?.id ?? ''}|${modSig.join(',')}|${notes ?? ''}';
  }

  CartItem copyWith({
    int? quantity,
    int? itemDiscountAmount,
    String? notes,
    bool clearNotes = false,
  }) {
    return CartItem(
      lineId: lineId,
      product: product,
      variant: variant,
      modifiers: modifiers,
      quantity: quantity ?? this.quantity,
      itemDiscountAmount: itemDiscountAmount ?? this.itemDiscountAmount,
      notes: clearNotes ? null : (notes ?? this.notes),
    );
  }
}

/// State keranjang belanja POS.
class CartState {
  const CartState({
    this.items = const [],
    this.orderType = OrderType.dineIn,
    this.customerName = '',
    this.customerPhone = '',
    this.orderNotes = '',
    this.transactionDiscountAmount = 0,
    this.additionalFee = 0,
  });

  final List<CartItem> items;
  final OrderType orderType;
  final String customerName;
  final String customerPhone;
  final String orderNotes;
  final int transactionDiscountAmount;
  final int additionalFee;

  bool get isEmpty => items.isEmpty;

  int get totalQuantity => items.fold(0, (sum, i) => sum + i.quantity);

  int get subtotal => items.fold(0, (sum, i) => sum + i.subtotal);

  int get effectiveDiscount =>
      math.min(math.max(0, transactionDiscountAmount), subtotal);

  int get effectiveFee => math.max(0, additionalFee);

  int get totalAmount =>
      math.max(0, subtotal - effectiveDiscount + effectiveFee);

  int quantityForProduct(String productId) {
    return items
        .where((i) => i.product.id == productId)
        .fold(0, (sum, i) => sum + i.quantity);
  }

  CartState copyWith({
    List<CartItem>? items,
    OrderType? orderType,
    String? customerName,
    String? customerPhone,
    String? orderNotes,
    int? transactionDiscountAmount,
    int? additionalFee,
  }) {
    return CartState(
      items: items ?? this.items,
      orderType: orderType ?? this.orderType,
      customerName: customerName ?? this.customerName,
      customerPhone: customerPhone ?? this.customerPhone,
      orderNotes: orderNotes ?? this.orderNotes,
      transactionDiscountAmount:
          transactionDiscountAmount ?? this.transactionDiscountAmount,
      additionalFee: additionalFee ?? this.additionalFee,
    );
  }
}

/// Kalkulator deterministik saldo pembayaran & status transaksi (docs/BUSINESS_RULES.md §2).
abstract final class SaleBalanceCalculator {
  /// Menghitung sisa tagihan konsisten setelah memperhitungkan refund penjualan & kas.
  static int computeRemainingBalance({
    required int totalAmount,
    required int paidAmount,
    int refundedSalesAmount = 0,
    int refundedCashAmount = 0,
  }) {
    final effectiveTotal = math.max(0, totalAmount - refundedSalesAmount);
    final netPaid = math.max(0, paidAmount - refundedCashAmount);
    return math.max(0, effectiveTotal - netPaid);
  }

  /// Menentukan `payment_status` berdasarkan nilai bersih transaksi dan pembayaran.
  static String derivePaymentStatus({
    required int totalAmount,
    required int paidAmount,
    int refundedSalesAmount = 0,
    int refundedCashAmount = 0,
  }) {
    final effectiveTotal = math.max(0, totalAmount - refundedSalesAmount);
    if (effectiveTotal == 0) {
      return refundedSalesAmount > 0 ? 'refunded' : 'paid';
    }
    final netPaid = math.max(0, paidAmount - refundedCashAmount);
    if (netPaid >= effectiveTotal) return 'paid';
    if (netPaid <= 0) return 'unpaid';
    return 'partial';
  }
}

/// Detail satu baris transaksi beserta snapshot modifiernya.
class SaleItemWithModifiers {
  const SaleItemWithModifiers({
    required this.item,
    required this.modifiers,
  });

  final SaleItemRecord item;
  final List<SaleItemModifierRecord> modifiers;

  int get remainingRefundableQuantity =>
      math.max(0, item.quantity - item.refundedQuantity);
}

/// Detail satu refund beserta item yang direfund.
class RefundWithItems {
  const RefundWithItems({
    required this.refund,
    required this.items,
  });

  final RefundRecord refund;
  final List<RefundItemRecord> items;
}

/// Bundel lengkap satu transaksi untuk tampilan detail, struk, pembayaran lanjutan, dan refund.
class SaleDetailBundle {
  const SaleDetailBundle({
    required this.sale,
    required this.items,
    required this.payments,
    required this.refunds,
  });

  final SaleRecord sale;
  final List<SaleItemWithModifiers> items;
  final List<PaymentRecord> payments;
  final List<RefundWithItems> refunds;

  int get maxRefundableSalesAmount =>
      math.max(0, sale.totalAmount - sale.refundedSalesAmount);

  int get maxRefundableCashAmount =>
      math.max(0, sale.paidAmount - sale.refundedCashAmount);

  bool get canReceiveFollowUpPayment =>
      sale.remainingBalance > 0 &&
      sale.saleStatus != 'refunded' &&
      sale.saleStatus != 'cancelled';

  bool get canProcessRefund =>
      maxRefundableSalesAmount > 0 &&
      sale.saleStatus != 'refunded' &&
      sale.saleStatus != 'cancelled';
}
