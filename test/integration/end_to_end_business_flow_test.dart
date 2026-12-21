import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:catat_laris/core/constants/app_constants.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/security/crypto_service.dart';
import 'package:catat_laris/core/security/secure_storage_service.dart';
import 'package:catat_laris/core/services/file_storage_service.dart';
import 'package:catat_laris/features/authentication/data/pin_repository_impl.dart';
import 'package:catat_laris/features/backup/data/backup_service.dart';
import 'package:catat_laris/features/dashboard/data/dashboard_repository.dart';
import 'package:catat_laris/features/finance/data/finance_export_service.dart';
import 'package:catat_laris/features/finance/data/finance_repository.dart';
import 'package:catat_laris/features/pos/data/pos_repository.dart';
import 'package:catat_laris/features/pos/data/receipt_pdf_service.dart';
import 'package:catat_laris/features/pos/domain/pos_models.dart';
import 'package:catat_laris/features/products/data/product_repository.dart';
import 'package:catat_laris/features/products/domain/product_models.dart';
import 'package:catat_laris/features/profit_calculator/data/profit_calculator_repository.dart';
import 'package:catat_laris/features/profit_calculator/domain/profit_calculator_models.dart';
import 'package:catat_laris/features/refunds/data/refund_repository.dart';
import 'package:catat_laris/features/refunds/domain/refund_models.dart';
import 'package:drift/drift.dart' show Value;
import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:path/path.dart' as p;

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  group('Phase 14 — End-to-End Business Flow Integration (PRD v1.1)', () {
    late Directory sandboxDir;
    late File dbFile;
    late AppDatabase db;
    late FileStorageService storage;
    late CryptoService crypto;
    late BackupService backupService;

    setUp(() async {
      sandboxDir =
          await Directory.systemTemp.createTemp('catat_laris_e2e_phase14_');
      dbFile = File(p.join(sandboxDir.path, AppConstants.databaseFileName));
      db = AppDatabase.forFile(dbFile);
      storage = FileStorageService(rootDirectoryResolver: () async => sandboxDir);
      crypto = CryptoService(pinIterations: 1000, backupIterations: 1000);
      backupService = BackupService(
        dbGetter: () => db,
        fileStorage: storage,
        crypto: crypto,
        databaseFileResolver: () async => dbFile,
        closeCurrentDatabase: () async => db.close(),
        reloadDatabaseProviders: () {
          db = AppDatabase.forFile(dbFile);
        },
      );
    });

    tearDown(() async {
      try {
        await db.close();
      } catch (_) {}
      if (sandboxDir.existsSync()) {
        await sandboxDir.delete(recursive: true);
      }
    });

    test(
      'executes full UMKM workflow: PIN -> Product -> POS -> Follow-Up -> Refund -> Stock -> Finance/Export -> Dashboard -> Encrypted Backup & Restore',
      () async {
        // 1. Profil toko & keamanan PIN (PIN hanya di SecureStorage, tidak di SQLite/Backup)
        await db.updateStoreProfile(
          const StoreProfilesCompanion(
            name: Value('Warung Soto Berkah'),
            businessType: Value('Warung Makan'),
          ),
        );
        final secureStorage = InMemorySecureStorageService();
        final pinRepo = PinRepositoryImpl(
          secureStorage: secureStorage,
          cryptoService: crypto,
          database: db,
        );
        final recoveryKey = await pinRepo.setupPin('135790');
        expect((await pinRepo.verifyPin('135790')).isValid, isTrue);

        // 2. Buat kategori, foto lokal, produk bermodal + terlacak stok & produk tanpa modal (NULL)
        final productRepo = ProductRepository(db);
        final catId = await productRepo.saveCategory(name: 'Makanan Utama');

        final rawPhoto = File(p.join(sandboxDir.path, 'soto.jpg'));
        await rawPhoto.writeAsBytes([0xFF, 0xD8, 0xFF, 0xE0, 10, 20, 30, 40]);
        final savedPhotoRel = await storage.saveImageToLocalPhotos(rawPhoto);

        final sotoId = await productRepo.saveProduct(
          ProductDraft(
            name: 'Soto Ayam Lamongan',
            categoryId: catId,
            sellingPrice: 25000,
            costPrice: 14000,
            imagePath: savedPhotoRel,
            trackStock: true,
            initialStock: 20,
            minStock: 5,
            unit: 'mangkok',
          ),
        );
        final tehId = await productRepo.saveProduct(
          const ProductDraft(
            name: 'Teh Tarik Hangat',
            sellingPrice: 12000,
            costPrice: null, // Harga modal opsional NULL (PRD §4.3.1)
            trackStock: false,
            unit: 'gelas',
          ),
        );

        final soto = (await productRepo.getProductDetails(sotoId))!.product;
        final teh = (await productRepo.getProductDetails(tehId))!.product;
        final cash = (await db.salesDao.watchPaymentMethods().first).first;

        final day1 = DateTime(2026, 6, 10, 11, 30);
        final day2 = DateTime(2026, 6, 11, 14, 0);

        final posRepo = PosRepository(db);
        final refundRepo = RefundRepository(db);
        final financeRepo = FinanceRepository(db);

        // 3. Hari 1 — Transaksi A (Lunas): 4 Soto + 2 Teh = Rp 124.000, bayar Rp 150.000 (kembalian Rp 26.000)
        final saleA = await posRepo.completeCheckout(
          CheckoutRequest(
            cart: CartState(
              items: [
                CartItem(lineId: 'l1', product: soto, quantity: 4),
                CartItem(lineId: 'l2', product: teh, quantity: 2),
              ],
            ),
            paymentMode: CheckoutPaymentMode.paid,
            paymentMethod: cash,
            paidAmount: 124000,
            tenderedAmount: 150000,
            saleDate: day1,
          ),
        );
        expect(saleA.sale.totalAmount, 124000);
        expect(saleA.sale.paymentStatus, 'paid');
        expect(saleA.payments.single.changeAmount, 26000);

        // Cetak struk PDF 80mm untuk Transaksi A
        final store = await db.getStoreProfile();
        final receiptBytes = await ReceiptPdfService.generateReceiptPdfBytes(
          bundle: saleA,
          store: store,
        );
        expect(utf8.decode(receiptBytes.take(5).toList()), '%PDF-');

        // 4. Hari 1 — Transaksi B (Sebagian): 12 Soto = Rp 300.000, bayar awal Rp 100.000, sisa Rp 200.000
        // Stok Soto: 20 - 4 - 12 = 4 (<= minStock 5 -> memicu peringatan stok menipis!)
        final saleB = await posRepo.completeCheckout(
          CheckoutRequest(
            cart: CartState(
              items: [CartItem(lineId: 'l3', product: soto, quantity: 12)],
              customerName: 'Bu Rina Catering',
            ),
            paymentMode: CheckoutPaymentMode.partial,
            paymentMethod: cash,
            paidAmount: 100000,
            tenderedAmount: 100000,
            saleDate: day1,
          ),
        );
        expect(saleB.sale.remainingBalance, 200000);
        expect(saleB.sale.paymentStatus, 'partial');
        expect(
          (await productRepo.getProductDetails(sotoId))!.product.currentStock,
          4,
        );

        // 5. Ubah harga jual & modal master produk Soto -> snapshot historis TIDAK boleh berubah!
        await productRepo.saveProduct(
          ProductDraft(
            id: sotoId,
            name: 'Soto Ayam Lamongan',
            categoryId: catId,
            sellingPrice: 30000,
            costPrice: 18000,
            imagePath: savedPhotoRel,
            trackStock: true,
            initialStock: 4,
            minStock: 5,
            unit: 'mangkok',
          ),
        );
        final saleBItems = await db.salesDao.getSaleItems(saleB.sale.id);
        expect(saleBItems.single.unitPrice, 25000);
        expect(saleBItems.single.unitCost, 14000);

        // 6. Hari 2 — Pembayaran Lanjutan Rp 150.000 atas Transaksi B (BUKAN omzet baru!)
        final afterFollowUp = await posRepo.recordFollowUpPayment(
          saleId: saleB.sale.id,
          paymentMethod: cash,
          amount: 150000,
          tenderedAmount: 150000,
          paymentDate: day2,
          notes: 'Pelunasan tahap 2',
        );
        expect(afterFollowUp.sale.paidAmount, 250000);
        expect(afterFollowUp.sale.remainingBalance, 50000);
        expect(afterFollowUp.sale.paymentStatus, 'partial');

        // 7. Hari 2 — Refund Parsial 3 mangkok Soto (Rp 75.000) dengan pengembalian kas Rp 25.000
        // dan restock barang layak jual (stok 4 -> 7), melunasi sisa tagihan Rp 50.000 -> Rp 0!
        final afterRefund = await refundRepo.processRefund(
          ProcessRefundRequest(
            saleId: saleB.sale.id,
            isFullRefund: false,
            items: [
              RefundItemRequest(
                saleItemId: saleBItems.single.id,
                quantity: 3,
                restockItem: true,
                itemCondition: 'good',
              ),
            ],
            cashRefundAmount: 25000,
            refundMethod: 'Tunai',
            reason: '3 porsi batal dikirim sebelum dimasak',
            refundDate: day2,
          ),
        );
        expect(afterRefund.sale.refundedSalesAmount, 75000);
        expect(afterRefund.sale.refundedCashAmount, 25000);
        expect(afterRefund.sale.remainingBalance, 0);
        expect(afterRefund.sale.paymentStatus, 'paid');
        expect(afterRefund.sale.saleStatus, 'partially_refunded');

        // Stok Soto bertambah kembali dari 4 -> 7
        expect(
          (await productRepo.getProductDetails(sotoId))!.product.currentStock,
          7,
        );

        // 8. Pengeluaran Hari 1 Rp 60.000 & Simulasi Kalkulator Laba (tidak boleh mencemari laporan)
        final expCats = await db.financeDao.getExpenseCategories();
        await financeRepo.saveExpense(
          expenseCategoryId: expCats.first.id,
          title: 'Belanja Ayam & Rempah',
          amount: 60000,
          expenseDate: day1,
        );
        final sim = ProfitCalculatorEngine.calculateDailyAndBep(
          sellingPrice: 25000,
          variableCostPerUnit: 14000,
          fixedCost: 1100000,
          estimatedDailyQty: 30,
        );
        expect(sim.bepUnitsRoundedUp, 100);
        await ProfitCalculatorRepository(db).saveSimulation(
          calculationType: 'bep',
          title: 'Simulasi BEP Soto',
          input: {'fixedCost': 1100000},
          result: {'bepUnits': sim.bepUnitsRoundedUp},
        );

        // 9. Verifikasi Rekap Keuangan Hari 1 vs Hari 2 vs Gabungan (PRD §11)
        final day2Finance = await financeRepo.getFinancialSummary(
          start: day2,
          end: day2,
        );
        // Hari 2 tidak ada penjualan baru; pembayaran lanjutan Rp 150.000 bukan omzet!
        expect(day2Finance.grossSales, 0);
        expect(day2Finance.salesRefundTotal, 75000);
        expect(day2Finance.netSales, -75000);
        expect(day2Finance.paymentsReceived, 150000);
        expect(day2Finance.netProfitMarginPercent, isNull);

        final combinedFinance = await financeRepo.getFinancialSummary(
          start: day1,
          end: day2,
        );
        // Gross = 124.000 + 300.000 = 424.000; Refund = 75.000 => Net Sales = 349.000
        expect(combinedFinance.grossSales, 424000);
        expect(combinedFinance.salesRefundTotal, 75000);
        expect(combinedFinance.netSales, 349000);
        // Pembayaran diterima = 124.000 + 100.000 + 150.000 = 374.000; Kas refund = 25.000
        expect(combinedFinance.paymentsReceived, 374000);
        expect(combinedFinance.cashRefunded, 25000);
        expect(combinedFinance.outstandingReceivables, 0);
        // HPP snapshot bersih: (4 + 12 - 3) = 13 Soto * 14.000 = 182.000 (Teh modal NULL tidak dianggap 0)
        expect(combinedFinance.knownCogs, 182000);
        expect(combinedFinance.isCostDataComplete, isFalse);
        expect(combinedFinance.grossProfit, 167000);
        expect(combinedFinance.operatingExpenses, 60000);
        expect(combinedFinance.estimatedNetProfit, 107000);

        // Ekspor PDF & Excel 3 sheet terverifikasi
        final pdfBytes = await FinanceExportService.generatePdfReportBytes(
          summary: combinedFinance,
          store: store,
        );
        expect(utf8.decode(pdfBytes.take(5).toList()), '%PDF-');

        final xlsxBytes = FinanceExportService.generateExcelReportBytes(
          summary: combinedFinance,
          store: store,
        );
        final workbook = Excel.decodeBytes(xlsxBytes);
        expect(workbook.tables.keys, containsAll(['Ringkasan', 'Pengeluaran', 'Riwayat Keuangan']));

        // Verifikasi konsistensi Dashboard pada Hari 1
        final dashDay1 = await DashboardRepository(
          db: db,
          financeRepository: financeRepo,
        ).loadDashboardSnapshot(now: day1);
        final finDay1 = await financeRepo.getFinancialSummary(
          start: day1,
          end: day1,
        );
        expect(dashDay1.todaySummary.netSales, finDay1.netSales);
        expect(
          dashDay1.todaySummary.paymentsReceived,
          finDay1.paymentsReceived,
        );
        expect(
          dashDay1.todaySummary.estimatedNetProfit,
          finDay1.estimatedNetProfit,
        );

        // 10. Backup Terenkripsi AES-256-GCM + Verifikasi Bebas PIN + Simulasi Bencana + Restore
        const passphrase = 'backup-e2e-password-2026';
        final encBackup = await backupService.createBackup(
          backupType: 'manual',
          encrypt: true,
          passphrase: passphrase,
        );
        expect(encBackup.verified, isTrue);
        expect(encBackup.isEncrypted, isTrue);
        expect(encBackup.photoCount, 1);

        // Dekripsi in-memory untuk memverifikasi PIN & Recovery Key 100% absen dari arsip
        final encFile = File(encBackup.filePath);
        final plainZip = await crypto.decryptAes256Gcm(
          encryptedPayload: await encFile.readAsBytes(),
          passphrase: passphrase,
        );
        final archive = ZipDecoder().decodeBytes(plainZip);
        for (final entry in archive.files) {
          if (!entry.isFile) continue;
          final txt = utf8.decode(
            entry.content as List<int>,
            allowMalformed: true,
          );
          expect(txt.contains('135790'), isFalse);
          expect(txt.contains(recoveryKey), isFalse);
        }

        // Simulasi bencana: hapus foto lokal & ubah nama toko di DB aktif
        await storage.deleteRelativeFile(savedPhotoRel);
        await db.updateStoreProfile(
          const StoreProfilesCompanion(name: Value('Data Korup Sementara')),
        );

        // Restore dari arsip terenkripsi AES-256-GCM
        await backupService.restoreFromBackup(
          backupFile: encFile,
          passphrase: passphrase,
        );

        // Pastikan seluruh data bisnis, riwayat stok, simulasi & foto kembali 100% utuh!
        expect((await db.getStoreProfile())?.name, 'Warung Soto Berkah');
        expect(
          (await ProductRepository(db).getProductDetails(sotoId))!
              .product
              .currentStock,
          7,
        );
        final restoredFinance = await FinanceRepository(db).getFinancialSummary(
          start: day1,
          end: day2,
        );
        expect(restoredFinance.netSales, 349000);
        expect(restoredFinance.paymentsReceived, 374000);
        expect(restoredFinance.knownCogs, 182000);
        expect(restoredFinance.estimatedNetProfit, 107000);

        final restoredPhoto = await storage.resolveRelativePath(savedPhotoRel);
        expect(File(restoredPhoto!).existsSync(), isTrue);
      },
    );
  });
}
