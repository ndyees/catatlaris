import 'dart:math' as math;

import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/core/logging/app_logger.dart';
import 'package:catat_laris/core/utils/date_formatter.dart';
import 'package:catat_laris/core/utils/id_generator.dart';
import 'package:catat_laris/features/pos/domain/pos_models.dart';
import 'package:drift/drift.dart';

/// Input lengkap untuk proses checkout POS.
class CheckoutRequest {
  const CheckoutRequest({
    required this.cart,
    required this.paymentMode,
    this.paymentMethod,
    this.paidAmount = 0,
    this.tenderedAmount = 0,
    this.referenceNumber,
    this.paymentNotes,
    this.saleDate,
  });

  final CartState cart;
  final CheckoutPaymentMode paymentMode;
  final PaymentMethodRecord? paymentMethod;

  /// Nominal pembayaran yang diterapkan pada tagihan (dipakai saat mode `partial`).
  final int paidAmount;

  /// Uang yang diserahkan pelanggan (untuk menghitung kembalian).
  final int tenderedAmount;
  final String? referenceNumber;
  final String? paymentNotes;
  final DateTime? saleDate;
}

/// Repository POS & Pembayaran — menjamin seluruh operasi tersimpan secara atomik
/// dan memisahkan data penjualan dari data pembayaran (PRD §4.2, §4.2.1, §11.1).
class PosRepository {
  PosRepository(this._db);

  final AppDatabase _db;

  /// Menyimpan transaksi penjualan baru secara atomik beserta item snapshot,
  /// modifier snapshot, pembayaran awal (bila ada), dan pengurangan stok produk terlacak.
  Future<SaleDetailBundle> completeCheckout(CheckoutRequest request) async {
    final cart = request.cart;
    if (cart.isEmpty) {
      throw const ValidationException('Keranjang belanja tidak boleh kosong.');
    }
    if (cart.transactionDiscountAmount < 0 ||
        cart.transactionDiscountAmount > cart.subtotal) {
      throw const ValidationException(
        'Diskon transaksi tidak boleh negatif atau melebihi subtotal.',
      );
    }
    if (cart.additionalFee < 0) {
      throw const ValidationException('Biaya tambahan tidak boleh negatif.');
    }

    final totalAmount = cart.totalAmount;
    final saleDateTime = request.saleDate ?? DateTime.now();
    final saleEpoch = saleDateTime.millisecondsSinceEpoch;
    final now = DateTime.now().millisecondsSinceEpoch;

    // Validasi aturan pembayaran berdasarkan mode (Lunas / Sebagian / Belum Lunas)
    int appliedPayment = 0;
    int tendered = 0;
    int change = 0;
    String paymentStatus;

    switch (request.paymentMode) {
      case CheckoutPaymentMode.paid:
        if (totalAmount > 0 && request.paymentMethod == null) {
          throw const ValidationException('Pilih metode pembayaran terlebih dahulu.');
        }
        appliedPayment = totalAmount;
        tendered =
            request.tenderedAmount > 0 ? request.tenderedAmount : totalAmount;
        if (tendered < totalAmount) {
          throw const ValidationException(
            'Uang diterima kurang dari total tagihan untuk status Lunas.',
          );
        }
        change = tendered - appliedPayment;
        paymentStatus = 'paid';

      case CheckoutPaymentMode.partial:
        if (totalAmount <= 0) {
          throw const ValidationException(
            'Pembayaran sebagian hanya berlaku untuk transaksi dengan total > Rp 0.',
          );
        }
        if (request.paymentMethod == null) {
          throw const ValidationException('Pilih metode pembayaran terlebih dahulu.');
        }
        if (request.paidAmount <= 0) {
          throw const ValidationException(
            'Nominal pembayaran sebagian harus lebih besar dari Rp 0.',
          );
        }
        if (request.paidAmount >= totalAmount) {
          throw const ValidationException(
            'Nominal pembayaran sudah memenuhi total tagihan. Pilih status Lunas.',
          );
        }
        appliedPayment = request.paidAmount;
        tendered = math.max(request.tenderedAmount, appliedPayment);
        change = tendered - appliedPayment;
        paymentStatus = 'partial';

      case CheckoutPaymentMode.unpaid:
        appliedPayment = 0;
        tendered = 0;
        change = 0;
        paymentStatus = totalAmount == 0 ? 'paid' : 'unpaid';
    }

    final remainingBalance = SaleBalanceCalculator.computeRemainingBalance(
      totalAmount: totalAmount,
      paidAmount: appliedPayment,
    );

    final dayStart = DateFormatter.startOfDay(saleDateTime).millisecondsSinceEpoch;
    final dayEnd = DateFormatter.endOfDay(saleDateTime).millisecondsSinceEpoch;
    final existingCount = await _db.salesDao.countSalesInRange(dayStart, dayEnd);
    final invoiceNumber = await _resolveUniqueInvoiceNumber(
      saleDateTime,
      existingCount + 1,
    );

    final saleId = IdGenerator.newId();
    final saleCompanion = SalesCompanion.insert(
      id: saleId,
      invoiceNumber: invoiceNumber,
      saleDate: saleEpoch,
      orderType: cart.orderType.dbValue,
      customerName: Value(
        cart.customerName.trim().isEmpty ? null : cart.customerName.trim(),
      ),
      customerPhone: Value(
        cart.customerPhone.trim().isEmpty ? null : cart.customerPhone.trim(),
      ),
      notes: Value(
        cart.orderNotes.trim().isEmpty ? null : cart.orderNotes.trim(),
      ),
      subtotal: cart.subtotal,
      discountAmount: Value(cart.effectiveDiscount),
      additionalFee: Value(cart.effectiveFee),
      totalAmount: totalAmount,
      paidAmount: Value(appliedPayment),
      refundedSalesAmount: const Value(0),
      refundedCashAmount: const Value(0),
      remainingBalance: Value(remainingBalance),
      paymentStatus: paymentStatus,
      saleStatus: 'completed',
      createdAt: now,
      updatedAt: now,
    );

    final itemCompanions = <SaleItemsCompanion>[];
    final modCompanions = <SaleItemModifiersCompanion>[];

    for (final line in cart.items) {
      if (line.quantity <= 0) {
        throw const ValidationException('Kuantitas item harus lebih dari 0.');
      }
      final saleItemId = IdGenerator.newId();
      itemCompanions.add(
        SaleItemsCompanion.insert(
          id: saleItemId,
          saleId: saleId,
          productId: Value(line.product.id),
          variantId: Value(line.variant?.id),
          productNameSnapshot: line.product.name,
          variantNameSnapshot: Value(line.variant?.name),
          unitPrice: line.unitPrice,
          modifierTotalPerUnit: Value(line.modifierUnitPrice),
          // Snapshot harga modal opsional: NULL jika belum diketahui (PRD §10.4)
          unitCost: Value(line.unitCost),
          modifierCostPerUnit: Value(line.modifierUnitCost),
          quantity: line.quantity,
          refundedQuantity: const Value(0),
          discountAmount: Value(line.clampedDiscount),
          subtotal: line.subtotal,
          notes: Value(
            line.notes == null || line.notes!.trim().isEmpty
                ? null
                : line.notes!.trim(),
          ),
          createdAt: now,
        ),
      );

      for (final mod in line.modifiers) {
        modCompanions.add(
          SaleItemModifiersCompanion.insert(
            id: IdGenerator.newId(),
            saleItemId: saleItemId,
            modifierItemId: Value(mod.modifierItemId),
            modifierNameSnapshot: mod.name,
            priceDelta: Value(mod.priceDelta),
            costDelta: Value(mod.costDelta),
            quantity: Value(mod.quantity),
          ),
        );
      }
    }

    PaymentsCompanion? initialPayment;
    if (appliedPayment > 0 && request.paymentMethod != null) {
      initialPayment = PaymentsCompanion.insert(
        id: IdGenerator.newId(),
        saleId: saleId,
        paymentMethodId: Value(request.paymentMethod!.id),
        paymentMethodName: request.paymentMethod!.name,
        amount: appliedPayment,
        tenderedAmount: tendered,
        changeAmount: Value(change),
        paymentDate: saleEpoch,
        referenceNumber: Value(
          request.referenceNumber == null ||
                  request.referenceNumber!.trim().isEmpty
              ? null
              : request.referenceNumber!.trim(),
        ),
        notes: Value(
          request.paymentNotes == null || request.paymentNotes!.trim().isEmpty
              ? null
              : request.paymentNotes!.trim(),
        ),
        isInitialPayment: const Value(true),
        createdAt: now,
      );
    }

    final invSettings = await _db.operationsDao.getInventorySettings();
    final allowNegative = invSettings?.allowNegativeStock ?? false;

    // Agregasi pengurangan stok per produk hanya untuk produk dengan trackStock == true (PRD §7)
    final trackedDeductions = <String, int>{};
    for (final line in cart.items) {
      if (line.product.trackStock) {
        trackedDeductions.update(
          line.product.id,
          (v) => v + line.quantity,
          ifAbsent: () => line.quantity,
        );
      }
    }

    await _db.salesDao.insertSaleAtomically(
      sale: saleCompanion,
      items: itemCompanions,
      itemModifiers: modCompanions,
      initialPayment: initialPayment,
      onInsideTransaction: trackedDeductions.isEmpty
          ? null
          : () async {
              for (final entry in trackedDeductions.entries) {
                await _db.operationsDao.adjustProductStockAtomically(
                  productId: entry.key,
                  quantityChange: -entry.value,
                  movementType: 'sale_out',
                  referenceType: 'sale',
                  referenceId: saleId,
                  notes: 'Penjualan $invoiceNumber',
                  allowNegativeStock: allowNegative,
                );
              }
            },
    );

    AppLogger.info(
      'Transaksi POS berhasil disimpan',
      tag: 'POS',
      data: {
        'invoice': invoiceNumber,
        'total': totalAmount,
        'paid': appliedPayment,
        'status': paymentStatus,
      },
    );

    final bundle = await getSaleDetailBundle(saleId);
    if (bundle == null) {
      throw const DatabaseAppException('Gagal memuat transaksi yang baru disimpan.');
    }
    return bundle;
  }

  /// Mencatat pembayaran lanjutan pada transaksi Belum Lunas / Sebagian.
  /// TIDAK membuat transaksi penjualan baru dan TIDAK mengubah pembayaran lama (PRD §4.2.1 & §11.1).
  Future<SaleDetailBundle> recordFollowUpPayment({
    required String saleId,
    required PaymentMethodRecord paymentMethod,
    required int amount,
    int? tenderedAmount,
    String? referenceNumber,
    String? notes,
    DateTime? paymentDate,
  }) async {
    final sale = await _db.salesDao.getSaleById(saleId);
    if (sale == null) {
      throw const NotFoundException('Transaksi tidak ditemukan.');
    }
    if (sale.saleStatus == 'refunded' || sale.saleStatus == 'cancelled') {
      throw const ValidationException(
        'Transaksi yang sudah dibatalkan/refund penuh tidak dapat menerima pembayaran.',
      );
    }
    if (sale.remainingBalance <= 0) {
      throw const ValidationException('Transaksi ini sudah lunas.');
    }
    if (amount <= 0) {
      throw const ValidationException(
        'Nominal pembayaran lanjutan harus lebih dari Rp 0.',
      );
    }
    if (amount > sale.remainingBalance) {
      throw ValidationException(
        'Nominal pembayaran melebihi sisa tagihan (${sale.remainingBalance}).',
      );
    }

    final effectiveTendered = math.max(tenderedAmount ?? amount, amount);
    final change = effectiveTendered - amount;
    final newPaidAmount = sale.paidAmount + amount;
    final newRemaining = SaleBalanceCalculator.computeRemainingBalance(
      totalAmount: sale.totalAmount,
      paidAmount: newPaidAmount,
      refundedSalesAmount: sale.refundedSalesAmount,
      refundedCashAmount: sale.refundedCashAmount,
    );
    final newPaymentStatus = SaleBalanceCalculator.derivePaymentStatus(
      totalAmount: sale.totalAmount,
      paidAmount: newPaidAmount,
      refundedSalesAmount: sale.refundedSalesAmount,
      refundedCashAmount: sale.refundedCashAmount,
    );

    final payTime = (paymentDate ?? DateTime.now()).millisecondsSinceEpoch;
    final now = DateTime.now().millisecondsSinceEpoch;

    await _db.salesDao.addFollowUpPaymentAtomically(
      saleId: saleId,
      payment: PaymentsCompanion.insert(
        id: IdGenerator.newId(),
        saleId: saleId,
        paymentMethodId: Value(paymentMethod.id),
        paymentMethodName: paymentMethod.name,
        amount: amount,
        tenderedAmount: effectiveTendered,
        changeAmount: Value(change),
        paymentDate: payTime,
        referenceNumber: Value(
          referenceNumber == null || referenceNumber.trim().isEmpty
              ? null
              : referenceNumber.trim(),
        ),
        notes: Value(
          notes == null || notes.trim().isEmpty ? null : notes.trim(),
        ),
        isInitialPayment: const Value(false),
        createdAt: now,
      ),
      newPaidAmount: newPaidAmount,
      newRemainingBalance: newRemaining,
      newPaymentStatus: newPaymentStatus,
    );

    AppLogger.info(
      'Pembayaran lanjutan dicatat',
      tag: 'Payments',
      data: {
        'invoice': sale.invoiceNumber,
        'amount': amount,
        'remaining': newRemaining,
      },
    );

    return (await getSaleDetailBundle(saleId))!;
  }

  /// Mengambil bundel detail lengkap satu transaksi (items, modifiers, payments, refunds).
  Future<SaleDetailBundle?> getSaleDetailBundle(String saleId) async {
    final sale = await _db.salesDao.getSaleById(saleId);
    if (sale == null) return null;

    final rawItems = await _db.salesDao.getSaleItems(saleId);
    final itemsWithMods = <SaleItemWithModifiers>[];
    for (final item in rawItems) {
      final mods = await _db.salesDao.getSaleItemModifiers(item.id);
      itemsWithMods.add(SaleItemWithModifiers(item: item, modifiers: mods));
    }

    final payments = await _db.salesDao.getPaymentsForSale(saleId);
    final rawRefunds = await _db.salesDao.getRefundsForSale(saleId);
    final refundsWithItems = <RefundWithItems>[];
    for (final r in rawRefunds) {
      final rItems = await _db.salesDao.getRefundItems(r.id);
      refundsWithItems.add(RefundWithItems(refund: r, items: rItems));
    }

    return SaleDetailBundle(
      sale: sale,
      items: itemsWithMods,
      payments: payments,
      refunds: refundsWithItems,
    );
  }

  Future<String> _resolveUniqueInvoiceNumber(DateTime date, int startSeq) async {
    var seq = startSeq;
    while (true) {
      final candidate = IdGenerator.buildInvoiceNumber(date, seq);
      final existing = await (_db.select(_db.sales)
            ..where((t) => t.invoiceNumber.equals(candidate)))
          .getSingleOrNull();
      if (existing == null) return candidate;
      seq++;
    }
  }
}
