import 'dart:io';

import 'package:catat_laris/core/constants/app_constants.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/core/services/file_storage_service.dart';
import 'package:catat_laris/features/dashboard/data/dashboard_repository.dart';
import 'package:catat_laris/features/feedback/data/feedback_repository.dart';
import 'package:catat_laris/features/feedback/domain/feedback_models.dart';
import 'package:catat_laris/features/finance/data/finance_repository.dart';
import 'package:catat_laris/features/pos/data/pos_repository.dart';
import 'package:catat_laris/features/pos/domain/pos_models.dart';
import 'package:catat_laris/features/products/data/product_repository.dart';
import 'package:catat_laris/features/products/domain/product_models.dart';
import 'package:catat_laris/features/refunds/data/refund_repository.dart';
import 'package:catat_laris/features/refunds/domain/refund_models.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeConnectivityChecker implements ConnectivityChecker {
  _FakeConnectivityChecker({required this.online});
  bool online;

  @override
  Future<bool> hasInternetConnection() async => online;
}

class _FakeFeedbackRemoteClient implements FeedbackRemoteClient {
  _FakeFeedbackRemoteClient({
    this.configured = true,
  });

  bool configured;
  bool shouldFail = false;
  final List<Map<String, Object?>> submittedPayloads = [];

  @override
  bool get isConfigured => configured;

  @override
  Future<FeedbackSubmissionResult> submit({
    required String clientDraftId,
    required FeedbackCategory category,
    required String subject,
    required String description,
    required String appVersion,
    required String platform,
    String? screenshotFilePath,
  }) async {
    if (shouldFail) {
      throw const NetworkAppException('Simulasi gangguan server sementara');
    }
    submittedPayloads.add({
      'clientDraftId': clientDraftId,
      'category': category.value,
      'subject': subject,
      'description': description,
      'appVersion': appVersion,
      'platform': platform,
      'screenshotFilePath': screenshotFilePath,
    });
    return FeedbackSubmissionResult(
      remoteId: 'remote-${submittedPayloads.length}',
      sentAt: DateTime.now(),
    );
  }
}

void main() {
  group('Phase 12 — FeedbackRepository (Offline Drafts & Online Supabase)', () {
    late Directory tempDir;
    late AppDatabase db;
    late FileStorageService storage;

    setUp(() async {
      tempDir =
          await Directory.systemTemp.createTemp('catat_laris_feedback_test_');
      db = AppDatabase.forTesting();
      storage = FileStorageService(rootDirectoryResolver: () async => tempDir);
    });

    tearDown(() async {
      await db.close();
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('validates input and preserves local draft when offline without blocking app', () async {
      final connectivity = _FakeConnectivityChecker(online: false);
      final remote = _FakeFeedbackRemoteClient(configured: true);
      final repo = FeedbackRepository(
        db: db,
        fileStorage: storage,
        connectivityChecker: connectivity,
        remoteClient: remote,
      );

      // Validasi panjang judul & deskripsi
      await expectLater(
        () => repo.submitFeedback(
          category: FeedbackCategory.bugReport,
          subject: 'Hi',
          description: 'Terlalu pendek',
        ),
        throwsA(isA<ValidationException>()),
      );

      // Offline -> tetap simpan draf lokal & lempar NetworkAppException(OFFLINE)
      await expectLater(
        () => repo.submitFeedback(
          category: FeedbackCategory.featureRequest,
          subject: 'Tambah cetak Bluetooth thermal',
          description:
              'Mohon dukungan printer thermal Bluetooth 58mm untuk kasir Android.',
        ),
        throwsA(
          isA<NetworkAppException>().having((e) => e.code, 'code', 'OFFLINE'),
        ),
      );

      final drafts = await db.operationsDao.watchFeedbackDrafts().first;
      expect(drafts.length, 1);
      expect(drafts.first.status, 'draft');
      expect(drafts.first.category, 'feature_request');
      expect(drafts.first.appVersion, AppConstants.appVersion);
      expect(remote.submittedPayloads, isEmpty);

      // Saat kembali online -> kirim ulang draf berhasil & status jadi 'sent'
      connectivity.online = true;
      final res = await repo.resendDraft(drafts.first);
      expect(res.remoteId, 'remote-1');
      expect(remote.submittedPayloads.length, 1);

      final updated = await db.operationsDao.watchFeedbackDrafts().first;
      expect(updated.first.status, 'sent');
      expect(updated.first.remoteId, 'remote-1');
      expect(updated.first.sentAt, isNotNull);
    });

    test('handles unconfigured Supabase & failed submission with retry cleanly', () async {
      final connectivity = _FakeConnectivityChecker(online: true);
      final remote = _FakeFeedbackRemoteClient(configured: false);
      final repo = FeedbackRepository(
        db: db,
        fileStorage: storage,
        connectivityChecker: connectivity,
        remoteClient: remote,
      );

      await expectLater(
        () => repo.submitFeedback(
          category: FeedbackCategory.criticism,
          subject: 'Ukuran font struk terlalu kecil',
          description:
              'Mohon perbesar sedikit ukuran font total belanja pada struk PDF.',
        ),
        throwsA(
          isA<NetworkAppException>().having(
            (e) => e.code,
            'code',
            'SUPABASE_NOT_CONFIGURED',
          ),
        ),
      );

      // Aktifkan konfigurasi tapi simulasikan error server
      remote.configured = true;
      remote.shouldFail = true;
      var drafts = await db.operationsDao.watchFeedbackDrafts().first;
      await expectLater(
        () => repo.resendDraft(drafts.first),
        throwsA(isA<NetworkAppException>()),
      );

      drafts = await db.operationsDao.watchFeedbackDrafts().first;
      expect(drafts.first.status, 'failed');
      expect(drafts.first.errorMessage, isNotNull);

      // Server pulih -> resend sukses
      remote.shouldFail = false;
      await repo.resendDraft(drafts.first);
      drafts = await db.operationsDao.watchFeedbackDrafts().first;
      expect(drafts.first.status, 'sent');

      // Hapus catatan lokal
      await repo.deleteDraft(drafts.first);
      expect(await db.operationsDao.watchFeedbackDrafts().first, isEmpty);
    });
  });

  group('Phase 13 — DashboardRepository (Real SQLite Aggregation)', () {
    late AppDatabase db;
    late ProductRepository productRepo;
    late PosRepository posRepo;
    late RefundRepository refundRepo;
    late FinanceRepository financeRepo;
    late DashboardRepository dashboardRepo;

    setUp(() {
      db = AppDatabase.forTesting();
      productRepo = ProductRepository(db);
      posRepo = PosRepository(db);
      refundRepo = RefundRepository(db);
      financeRepo = FinanceRepository(db);
      dashboardRepo = DashboardRepository(
        db: db,
        financeRepository: financeRepo,
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('computes real today KPIs, 7-day trend, top products net of refunds, and low-stock warnings', () async {
      // 1. Produk A (bermodal, terlacak stok, akan menipis setelah terjual)
      final prodAId = await productRepo.saveProduct(
        const ProductDraft(
          name: 'Ayam Bakar Madu',
          sellingPrice: 30000,
          costPrice: 18000,
          trackStock: true,
          initialStock: 5,
          minStock: 3,
          unit: 'porsi',
        ),
      );
      // 2. Produk B (harga modal kosong NULL, tidak melacak stok)
      final prodBId = await productRepo.saveProduct(
        const ProductDraft(
          name: 'Es Jeruk Peras',
          sellingPrice: 10000,
          costPrice: null,
          trackStock: false,
          unit: 'gelas',
        ),
      );

      final prodA = (await productRepo.getProductDetails(prodAId))!.product;
      final prodB = (await productRepo.getProductDetails(prodBId))!.product;
      final cashMethod =
          (await db.salesDao.watchPaymentMethods().first).first;

      // Transaksi 1 (Lunas): 3 Ayam Bakar (Rp 90.000) -> stok sisa 2 <= minStock 3 (LOW STOCK!)
      final sale1Bundle = await posRepo.completeCheckout(
        CheckoutRequest(
          cart: CartState(
            items: [
              CartItem(
                lineId: 'a',
                product: prodA,
                quantity: 3,
              ),
            ],
          ),
          paymentMode: CheckoutPaymentMode.paid,
          paymentMethod: cashMethod,
          paidAmount: 90000,
          tenderedAmount: 90000,
        ),
      );

      // Transaksi 2 (Sebagian): 2 Es Jeruk (Rp 20.000), bayar Rp 10.000, sisa piutang Rp 10.000
      await posRepo.completeCheckout(
        CheckoutRequest(
          cart: CartState(
            items: [
              CartItem(
                lineId: 'b',
                product: prodB,
                quantity: 2,
              ),
            ],
          ),
          paymentMode: CheckoutPaymentMode.partial,
          paymentMethod: cashMethod,
          paidAmount: 10000,
          tenderedAmount: 10000,
        ),
      );

      // Refund parsial 1 porsi Ayam Bakar (Rp 30.000) tanpa restock (makanan rusak)
      final sale1Items = await db.salesDao.getSaleItems(sale1Bundle.sale.id);
      await refundRepo.processRefund(
        ProcessRefundRequest(
          saleId: sale1Bundle.sale.id,
          isFullRefund: false,
          items: [
            RefundItemRequest(
              saleItemId: sale1Items.first.id,
              quantity: 1,
              restockItem: false,
            ),
          ],
          cashRefundAmount: 30000,
          reason: 'Pesanan terlalu pedas',
          refundMethod: 'Tunai',
        ),
      );

      // Catat Pengeluaran Hari Ini: Bahan baku Rp 25.000
      final expenseCats = await db.financeDao.watchExpenseCategories().first;
      await financeRepo.saveExpense(
        expenseCategoryId: expenseCats.first.id,
        title: 'Beli Arang & Bumbu',
        amount: 25000,
        expenseDate: DateTime.now(),
      );

      final snap = await dashboardRepo.loadDashboardSnapshot();

      // Verifikasi KPI Hari Ini sesuai PRD
      // Gross = 90.000 + 20.000 = 110.000; Refund = 30.000 => Net Sales = 80.000
      expect(snap.todaySummary.grossSales, 110000);
      expect(snap.todaySummary.salesRefundTotal, 30000);
      expect(snap.todaySummary.netSales, 80000);
      expect(snap.todaySummary.transactionCount, 2);

      // Pembayaran diterima = 90.000 + 10.000 = 100.000 (berbeda dari Omzet!)
      expect(snap.todaySummary.paymentsReceived, 100000);
      expect(snap.todaySummary.outstandingReceivables, 10000);
      expect(snap.unpaidOrPartialSaleCount, 1);

      // Pengeluaran = 25.000
      expect(snap.todaySummary.operatingExpenses, 25000);

      // Kelengkapan data modal = parsial (Es Jeruk costPrice == null)
      expect(snap.todaySummary.isCostDataComplete, isFalse);
      expect(snap.todaySummary.missingCostLineCount, 1);

      // Grafik tren 7 hari
      expect(snap.trend7Days.length, 7);
      expect(snap.trend7Days.last.netSales, 80000);
      expect(snap.trend7Days.last.expenses, 25000);
      expect(snap.hasAnyTrendActivity, isTrue);

      // Produk terlaris: Ayam Bakar (3 - 1 refund = 2 unit, Rp 60.000) & Es Jeruk (2 unit, Rp 20.000)
      expect(snap.topProducts.length, 2);
      expect(snap.topProducts.first.productName, 'Ayam Bakar Madu');
      expect(snap.topProducts.first.netUnitsSold, 2);
      expect(snap.topProducts.first.netRevenue, 60000);

      // Peringatan stok menipis: hanya Ayam Bakar (sisa 2 <= min 3), Es Jeruk tidak terlacak
      expect(snap.lowStockProducts.length, 1);
      expect(snap.lowStockProducts.first.name, 'Ayam Bakar Madu');
      expect(snap.lowStockProducts.first.currentStock, 2);
    });
  });
}
