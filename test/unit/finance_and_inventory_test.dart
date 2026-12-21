import 'dart:convert';

import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/core/utils/id_generator.dart';
import 'package:catat_laris/features/finance/data/finance_export_service.dart';
import 'package:catat_laris/features/finance/data/finance_repository.dart';
import 'package:catat_laris/features/inventory/data/inventory_repository.dart';
import 'package:catat_laris/features/pos/data/pos_repository.dart';
import 'package:catat_laris/features/pos/domain/pos_models.dart';
import 'package:catat_laris/features/products/data/product_repository.dart';
import 'package:catat_laris/features/products/domain/product_models.dart';
import 'package:catat_laris/features/refunds/data/refund_repository.dart';
import 'package:catat_laris/features/refunds/domain/refund_models.dart';
import 'package:excel/excel.dart';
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
  late FinanceRepository financeRepo;
  late InventoryRepository invRepo;
  late PaymentMethodRecord cashMethod;
  late ExpenseCategoryRecord bahanBakuCat;

  setUp(() async {
    db = AppDatabase.forTesting();
    productRepo = ProductRepository(db);
    posRepo = PosRepository(db);
    refundRepo = RefundRepository(db);
    financeRepo = FinanceRepository(db);
    invRepo = InventoryRepository(db);

    final methods = await db.salesDao.watchPaymentMethods().first;
    cashMethod = methods.firstWhere((m) => m.type == 'cash');
    final expCats = await db.financeDao.watchExpenseCategories().first;
    bahanBakuCat = expCats.first;
  });

  tearDown(() async {
    await db.close();
  });

  group('Phase 8 Financial Management & Export (PRD §4.4, §11 & §15.5)', () {
    test('separates follow-up payment cashflow from new sales revenue and returns null margin when omzet is 0', () async {
      final prodId = await productRepo.saveProduct(
        const ProductDraft(name: 'Catering Box', sellingPrice: 100000, costPrice: 60000),
      );
      final prod = (await db.catalogDao.getProductById(prodId))!;

      final yesterday = DateTime(2026, 12, 20, 11, 0);
      final today = DateTime(2026, 12, 21, 10, 0);

      // Penjualan kemarin (Belum Lunas)
      final sale = await posRepo.completeCheckout(
        CheckoutRequest(
          cart: CartState(
            items: [CartItem(lineId: IdGenerator.newId(), product: prod)],
          ),
          paymentMode: CheckoutPaymentMode.unpaid,
          saleDate: yesterday,
        ),
      );

      // Pelunasan sebagian HARI INI sebesar 60k
      await posRepo.recordFollowUpPayment(
        saleId: sale.sale.id,
        paymentMethod: cashMethod,
        amount: 60000,
        paymentDate: today,
      );

      // Laporan HARI INI: omzet = 0 (pembayaran susulan BUKAN omzet baru!),
      // tapi pembayaran diterima = 60k, piutang = 40k, margin = null (Tidak tersedia).
      final todayReport = await financeRepo.getFinancialSummary(
        start: today,
        end: today,
      );
      expect(todayReport.grossSales, 0);
      expect(todayReport.netSales, 0);
      expect(todayReport.paymentsReceived, 60000);
      expect(todayReport.outstandingReceivables, 40000);
      expect(todayReport.netProfitMarginPercent, isNull);
    });

    test('computes Net Sales, Snapshot HPP, Cost Completeness, Expenses, Margin & exports PDF/Excel', () async {
      final kopiId = await productRepo.saveProduct(
        const ProductDraft(name: 'Kopi Tubruk', sellingPrice: 20000, costPrice: 8000),
      );
      final kueId = await productRepo.saveProduct(
        const ProductDraft(name: 'Kue Tradisional', sellingPrice: 30000), // costPrice = NULL
      );
      final kopi = (await db.catalogDao.getProductById(kopiId))!;
      final kue = (await db.catalogDao.getProductById(kueId))!;

      final day = DateTime(2026, 12, 21, 14, 0);

      // Sale: 2x Kopi (40k, modal 16k) + 1x Kue (30k, modal NULL) = 70k Lunas
      final sale = await posRepo.completeCheckout(
        CheckoutRequest(
          cart: CartState(
            items: [
              CartItem(lineId: IdGenerator.newId(), product: kopi, quantity: 2),
              CartItem(lineId: IdGenerator.newId(), product: kue, quantity: 1),
            ],
          ),
          paymentMode: CheckoutPaymentMode.paid,
          paymentMethod: cashMethod,
          tenderedAmount: 70000,
          saleDate: day,
        ),
      );

      // Refund 1x Kopi (20k penjualan, 20k kas, 8k HPP snapshot)
      final kopiItemId =
          sale.items.firstWhere((l) => l.item.productId == kopiId).item.id;
      await refundRepo.processRefund(
        ProcessRefundRequest(
          saleId: sale.sale.id,
          isFullRefund: false,
          items: [RefundItemRequest(saleItemId: kopiItemId, quantity: 1)],
          cashRefundAmount: 20000,
          refundMethod: 'Tunai',
          reason: 'Kelebihan pesanan',
          refundDate: day,
        ),
      );

      // Pengeluaran 15k + Pemasukan lain 5k
      await financeRepo.saveExpense(
        expenseCategoryId: bahanBakuCat.id,
        title: 'Beli Gula Pasir',
        amount: 15000,
        expenseDate: day,
      );
      await financeRepo.saveOtherIncome(
        title: 'Komisi Titipan',
        amount: 5000,
        incomeDate: day,
      );

      final summary = await financeRepo.getFinancialSummary(
        start: day,
        end: day,
      );

      expect(summary.grossSales, 70000);
      expect(summary.salesRefundTotal, 20000);
      expect(summary.netSales, 50000);
      expect(summary.paymentsReceived, 70000);
      expect(summary.cashRefunded, 20000);
      expect(summary.netSalesCashFlow, 50000);
      expect(summary.knownCogs, 8000); // (2*8k) - (1*8k), Kue NULL tidak dianggap 0
      expect(summary.isCostDataComplete, isFalse);
      expect(summary.missingCostLineCount, 1);
      expect(summary.totalSoldUnits, 3);
      expect(summary.knownCostUnits, 2);
      expect(summary.grossProfit, 42000); // 50k - 8k
      expect(summary.operatingExpenses, 15000);
      expect(summary.estimatedNetProfit, 27000); // 42k - 15k
      expect(summary.netProfitMarginPercent, closeTo(54.0, 0.01));
      expect(summary.otherIncomeTotal, 5000);

      // Ekspor PDF valid
      final store = await db.getStoreProfile();
      final pdfBytes = await FinanceExportService.generatePdfReportBytes(
        summary: summary,
        store: store,
      );
      expect(utf8.decode(pdfBytes.sublist(0, 5)), '%PDF-');

      // Ekspor Excel (.xlsx) valid dan memiliki 3 sheet
      final xlsxBytes = FinanceExportService.generateExcelReportBytes(
        summary: summary,
        store: store,
      );
      final decodedExcel = Excel.decodeBytes(xlsxBytes);
      expect(
        decodedExcel.tables.keys,
        containsAll(['Ringkasan', 'Pengeluaran', 'Riwayat Keuangan']),
      );
    });
  });

  group('Phase 9 InventoryRepository (PRD §7)', () {
    test('tracks stock in/out/opname movements, triggers low stock alert, and blocks negative stock by default', () async {
      final prodId = await productRepo.saveProduct(
        const ProductDraft(name: 'Brownies Panggang', sellingPrice: 35000),
      );

      // Aktifkan pelacakan stok dengan stok awal 10, min 3
      await invRepo.setTrackStock(
        productId: prodId,
        trackStock: true,
        initialStock: 10,
        minStock: 3,
      );
      expect((await db.catalogDao.getProductById(prodId))!.currentStock, 10);

      // Stok masuk +5 -> 15
      expect(await invRepo.stockIn(productId: prodId, quantity: 5), 15);

      // Stok keluar -12 -> 3 (masuk daftar low stock karena <= minStock 3)
      expect(await invRepo.stockOut(productId: prodId, quantity: 12), 3);
      final lowStock = await db.operationsDao.watchLowStockProducts().first;
      expect(lowStock.map((p) => p.id), contains(prodId));

      // Stok keluar melebihi tersedia -> ditolak secara default
      await expectLater(
        () => invRepo.stockOut(productId: prodId, quantity: 5),
        throwsA(isA<ValidationException>()),
      );

      // Opname ke 8 -> delta +5
      expect(
        await invRepo.adjustStockToExact(productId: prodId, targetStock: 8),
        8,
      );

      final movements =
          await db.operationsDao.watchStockMovements(productId: prodId).first;
      expect(movements, hasLength(4)); // initial, stock_in, stock_out, adjustment
      expect(
        movements.map((m) => m.movementType),
        containsAll(['initial', 'stock_in', 'stock_out', 'adjustment']),
      );
    });
  });
}
