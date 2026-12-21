import 'dart:convert';

import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/core/utils/id_generator.dart';
import 'package:catat_laris/features/pos/data/pos_repository.dart';
import 'package:catat_laris/features/pos/data/receipt_pdf_service.dart';
import 'package:catat_laris/features/pos/domain/pos_models.dart';
import 'package:catat_laris/features/products/data/product_repository.dart';
import 'package:catat_laris/features/products/domain/product_models.dart';
import 'package:catat_laris/features/refunds/data/refund_repository.dart';
import 'package:catat_laris/features/refunds/domain/refund_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  late AppDatabase db;
  late ProductRepository productRepo;
  late PosRepository posRepo;
  late RefundRepository refundRepo;
  late PaymentMethodRecord cashMethod;
  late PaymentMethodRecord qrisMethod;

  setUp(() async {
    db = AppDatabase.forTesting();
    productRepo = ProductRepository(db);
    posRepo = PosRepository(db);
    refundRepo = RefundRepository(db);

    final methods = await db.salesDao.watchPaymentMethods().first;
    cashMethod = methods.firstWhere((m) => m.type == 'cash');
    qrisMethod = methods.firstWhere((m) => m.type == 'qris');
  });

  tearDown(() async {
    await db.close();
  });

  group('Phase 6 POS Checkout, Payments & Receipt PDF (PRD §4.2 & §15.3)', () {
    test('processes Lunas checkout with modifiers, discounts, change, stock deduction & PDF receipt', () async {
      final trackedId = await productRepo.saveProduct(
        const ProductDraft(
          name: 'Kopi Susu',
          sellingPrice: 20000,
          costPrice: 9000,
          trackStock: true,
          initialStock: 10,
          unit: 'cup',
        ),
      );
      final untrackedId = await productRepo.saveProduct(
        const ProductDraft(
          name: 'Air Mineral',
          sellingPrice: 5000,
          // costPrice = NULL, trackStock = false
        ),
      );

      final modGroupId = await productRepo.saveModifierGroup(
        const ModifierGroupDraft(
          name: 'Tambahan Kopi',
          items: [
            ModifierItemDraft(
              name: 'Extra Shot',
              priceDelta: 5000,
              costDelta: 2000,
            ),
          ],
        ),
      );
      final modItem =
          (await db.catalogDao.getModifierItemsForGroup(modGroupId)).single;

      final tracked = (await db.catalogDao.getProductById(trackedId))!;
      final untracked = (await db.catalogDao.getProductById(untrackedId))!;

      final cart = CartState(
        orderType: OrderType.takeaway,
        transactionDiscountAmount: 5000,
        additionalFee: 2000,
        items: [
          CartItem(
            lineId: IdGenerator.newId(),
            product: tracked,
            modifiers: [
              SelectedModifier(
                modifierItemId: modItem.id,
                name: modItem.name,
                priceDelta: modItem.priceDelta,
                costDelta: modItem.costDelta,
              ),
            ],
            quantity: 2, // (20k + 5k) * 2 = 50k
          ),
          CartItem(
            lineId: IdGenerator.newId(),
            product: untracked,
            quantity: 3, // 5k * 3 = 15k (not limited by stock)
          ),
        ],
      );

      // subtotal = 65k, discount = 5k, fee = 2k -> total = 62k
      expect(cart.subtotal, 65000);
      expect(cart.totalAmount, 62000);

      final bundle = await posRepo.completeCheckout(
        CheckoutRequest(
          cart: cart,
          paymentMode: CheckoutPaymentMode.paid,
          paymentMethod: cashMethod,
          tenderedAmount: 100000,
        ),
      );

      expect(bundle.sale.totalAmount, 62000);
      expect(bundle.sale.paidAmount, 62000);
      expect(bundle.sale.remainingBalance, 0);
      expect(bundle.sale.paymentStatus, 'paid');
      expect(bundle.payments, hasLength(1));
      expect(bundle.payments.single.tenderedAmount, 100000);
      expect(bundle.payments.single.changeAmount, 38000);

      // Snapshot modal: Kopi Susu = 9000, Air Mineral = NULL (bukan 0!)
      final kopiLine = bundle.items.firstWhere((l) => l.item.productId == trackedId);
      final airLine = bundle.items.firstWhere((l) => l.item.productId == untrackedId);
      expect(kopiLine.item.unitCost, 9000);
      expect(airLine.item.unitCost, isNull);

      // Stok Kopi Susu berkurang dari 10 -> 8 dan tercatat pada stock_movements
      final updatedKopi = (await db.catalogDao.getProductById(trackedId))!;
      expect(updatedKopi.currentStock, 8);
      final movements =
          await db.operationsDao.watchStockMovements(productId: trackedId).first;
      expect(movements.any((m) => m.movementType == 'sale_out' && m.quantityChange == -2), isTrue);

      // Struk PDF valid ter-generate offline
      final store = await db.getStoreProfile();
      final pdfBytes = await ReceiptPdfService.generateReceiptPdfBytes(
        bundle: bundle,
        store: store,
      );
      expect(pdfBytes.length, greaterThan(500));
      expect(utf8.decode(pdfBytes.sublist(0, 5)), '%PDF-');
    });

    test('supports Belum Lunas and Sebagian payments + follow-up payments without creating new sales', () async {
      final prodId = await productRepo.saveProduct(
        const ProductDraft(name: 'Paket Catering', sellingPrice: 50000),
      );
      final prod = (await db.catalogDao.getProductById(prodId))!;

      // 1. Belum Lunas (Total 100k, Paid 0)
      final unpaidBundle = await posRepo.completeCheckout(
        CheckoutRequest(
          cart: CartState(
            customerName: 'Pak Budi',
            items: [
              CartItem(lineId: IdGenerator.newId(), product: prod, quantity: 2),
            ],
          ),
          paymentMode: CheckoutPaymentMode.unpaid,
        ),
      );
      expect(unpaidBundle.sale.paymentStatus, 'unpaid');
      expect(unpaidBundle.sale.paidAmount, 0);
      expect(unpaidBundle.sale.remainingBalance, 100000);
      expect(unpaidBundle.payments, isEmpty);

      // 2. Pembayaran Lanjutan ke-1 (40k -> Sebagian, sisa 60k)
      final afterFirst = await posRepo.recordFollowUpPayment(
        saleId: unpaidBundle.sale.id,
        paymentMethod: cashMethod,
        amount: 40000,
        notes: 'DP pertama',
      );
      expect(afterFirst.sale.paymentStatus, 'partial');
      expect(afterFirst.sale.paidAmount, 40000);
      expect(afterFirst.sale.remainingBalance, 60000);
      expect(afterFirst.payments, hasLength(1));
      expect(afterFirst.payments.first.isInitialPayment, isFalse);

      // Tolak pembayaran melebihi sisa tagihan
      await expectLater(
        () => posRepo.recordFollowUpPayment(
          saleId: unpaidBundle.sale.id,
          paymentMethod: qrisMethod,
          amount: 70000,
        ),
        throwsA(isA<ValidationException>()),
      );

      // 3. Pembayaran Lanjutan ke-2 (60k -> Lunas, sisa 0, riwayat tetap 2 pembayaran)
      final afterFinal = await posRepo.recordFollowUpPayment(
        saleId: unpaidBundle.sale.id,
        paymentMethod: qrisMethod,
        amount: 60000,
      );
      expect(afterFinal.sale.paymentStatus, 'paid');
      expect(afterFinal.sale.paidAmount, 100000);
      expect(afterFinal.sale.remainingBalance, 0);
      expect(afterFinal.payments, hasLength(2));
      expect(afterFinal.payments[0].amount, 40000);
      expect(afterFinal.payments[1].amount, 60000);

      // Jumlah record di tabel sales tetap 1 (pembayaran lanjutan BUKAN penjualan baru!)
      final allSales = await db.select(db.sales).get();
      expect(allSales, hasLength(1));
    });
  });

  group('Phase 7 Refund Penuh & Parsial (PRD §6.2 & §15.4)', () {
    test('processes multiple partial refunds, blocks exceeding limits, and enforces restock policy', () async {
      final prodId = await productRepo.saveProduct(
        const ProductDraft(
          name: 'Donat Coklat',
          sellingPrice: 10000,
          costPrice: 4000,
          trackStock: true,
          initialStock: 20,
        ),
      );
      final prod = (await db.catalogDao.getProductById(prodId))!;

      // Beli 3 unit = 30k (Lunas), stok 20 -> 17
      final saleBundle = await posRepo.completeCheckout(
        CheckoutRequest(
          cart: CartState(
            items: [
              CartItem(lineId: IdGenerator.newId(), product: prod, quantity: 3),
            ],
          ),
          paymentMode: CheckoutPaymentMode.paid,
          paymentMethod: cashMethod,
          tenderedAmount: 30000,
        ),
      );
      final saleItemId = saleBundle.items.single.item.id;
      expect((await db.catalogDao.getProductById(prodId))!.currentStock, 17);

      // Refund parsial #1: 1 unit RUSAK (restockItem = false -> stok tetap 17)
      final afterRef1 = await refundRepo.processRefund(
        ProcessRefundRequest(
          saleId: saleBundle.sale.id,
          isFullRefund: false,
          items: [
            RefundItemRequest(
              saleItemId: saleItemId,
              quantity: 1,
              restockItem: false,
              itemCondition: 'damaged',
            ),
          ],
          cashRefundAmount: 10000,
          refundMethod: 'Tunai',
          reason: 'Kemasan rusak',
        ),
      );
      expect(afterRef1.sale.saleStatus, 'partially_refunded');
      expect(afterRef1.sale.refundedSalesAmount, 10000);
      expect(afterRef1.sale.refundedCashAmount, 10000);
      expect(afterRef1.items.single.item.refundedQuantity, 1);
      expect((await db.catalogDao.getProductById(prodId))!.currentStock, 17);

      // Refund parsial #2: 1 unit LAYAK JUAL (restockItem = true -> stok 17 -> 18)
      final afterRef2 = await refundRepo.processRefund(
        ProcessRefundRequest(
          saleId: saleBundle.sale.id,
          isFullRefund: false,
          items: [
            RefundItemRequest(
              saleItemId: saleItemId,
              quantity: 1,
              restockItem: true,
              itemCondition: 'good',
            ),
          ],
          cashRefundAmount: 10000,
          refundMethod: 'Tunai',
          reason: 'Pelanggan ganti menu',
        ),
      );
      expect(afterRef2.refunds, hasLength(2));
      expect(afterRef2.sale.refundedSalesAmount, 20000);
      expect((await db.catalogDao.getProductById(prodId))!.currentStock, 18);

      // Refund #3 melebihi sisa qty (minta 2 padahal sisa 1) -> DITOLAK!
      await expectLater(
        () => refundRepo.processRefund(
          ProcessRefundRequest(
            saleId: saleBundle.sale.id,
            isFullRefund: false,
            items: [
              RefundItemRequest(saleItemId: saleItemId, quantity: 2),
            ],
            cashRefundAmount: 20000,
            refundMethod: 'Tunai',
            reason: 'Test batas',
          ),
        ),
        throwsA(isA<ValidationException>()),
      );

      // Transaksi asal TIDAK pernah dihapus
      expect(await db.salesDao.getSaleById(saleBundle.sale.id), isNotNull);
    });

    test('enforces PRD §6.2 Rules 8 & 9 on partial-paid sale refunds', () async {
      final prodId = await productRepo.saveProduct(
        const ProductDraft(name: 'Kue Tart', sellingPrice: 100000),
      );
      final prod = (await db.catalogDao.getProductById(prodId))!;

      // Total 100k, DP 40k (Sebagian), sisa tagihan 60k
      final partialBundle = await posRepo.completeCheckout(
        CheckoutRequest(
          cart: CartState(
            customerName: 'Ibu Ani',
            items: [
              CartItem(lineId: IdGenerator.newId(), product: prod, quantity: 1),
            ],
          ),
          paymentMode: CheckoutPaymentMode.partial,
          paymentMethod: cashMethod,
          paidAmount: 40000,
        ),
      );
      final itemId = partialBundle.items.single.item.id;

      // DILARANG mengembalikan dana tunai 50k karena baru dibayar 40k!
      await expectLater(
        () => refundRepo.processRefund(
          ProcessRefundRequest(
            saleId: partialBundle.sale.id,
            isFullRefund: true,
            items: [RefundItemRequest(saleItemId: itemId, quantity: 1)],
            cashRefundAmount: 50000,
            refundMethod: 'Tunai',
            reason: 'Batal pesan',
          ),
        ),
        throwsA(isA<ValidationException>()),
      );

      // Refund penuh valid: salesAdjustment = 100k, cashRefund = 40k, sisa tagihan -> 0!
      final afterFull = await refundRepo.processRefund(
        ProcessRefundRequest(
          saleId: partialBundle.sale.id,
          isFullRefund: true,
          items: [RefundItemRequest(saleItemId: itemId, quantity: 1)],
          cashRefundAmount: 40000,
          refundMethod: 'Tunai',
          reason: 'Pelanggan membatalkan pesanan',
        ),
      );
      expect(afterFull.sale.refundedSalesAmount, 100000);
      expect(afterFull.sale.refundedCashAmount, 40000);
      expect(afterFull.sale.remainingBalance, 0);
      expect(afterFull.sale.paymentStatus, 'refunded');
      expect(afterFull.sale.saleStatus, 'refunded');
    });
  });
}
