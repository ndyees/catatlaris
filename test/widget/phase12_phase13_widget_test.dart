import 'package:catat_laris/app/theme/app_theme.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/features/dashboard/presentation/dashboard_page.dart';
import 'package:catat_laris/features/feedback/data/feedback_repository.dart';
import 'package:catat_laris/features/feedback/domain/feedback_models.dart';
import 'package:catat_laris/features/feedback/presentation/feedback_page.dart';
import 'package:catat_laris/features/pos/data/pos_repository.dart';
import 'package:catat_laris/features/pos/domain/pos_models.dart';
import 'package:catat_laris/features/products/data/product_repository.dart';
import 'package:catat_laris/features/products/domain/product_models.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

class _StubConnectivity implements ConnectivityChecker {
  _StubConnectivity(this.online);
  final bool online;

  @override
  Future<bool> hasInternetConnection() async => online;
}

class _StubRemoteClient implements FeedbackRemoteClient {
  @override
  bool get isConfigured => true;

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
    return FeedbackSubmissionResult(
      remoteId: 'fb-001',
      sentAt: DateTime.now(),
    );
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  group('Phase 12 & Phase 13 Widget Tests', () {
    testWidgets('FeedbackPage shows offline banner and saves local draft cleanly', (tester) async {
      final db = AppDatabase.forTesting();
      await tester.runAsync(() => db.getStoreProfile());

      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 100));
        await tester.runAsync(db.close);
      });

      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            connectivityCheckerProvider.overrideWithValue(
              _StubConnectivity(false),
            ),
            feedbackRemoteClientProvider.overrideWithValue(_StubRemoteClient()),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(body: FeedbackPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Kritik & Saran'), findsOneWidget);
      expect(find.text('Perangkat Sedang Offline'), findsOneWidget);

      await tester.enterText(
        find.byType(TextFormField).at(0),
        'Saran shortcut keyboard kasir',
      );
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'Tambahkan shortcut F2 untuk fokus ke pencarian produk pada halaman kasir.',
      );
      await tester.tap(find.text('Kirim Masukan'));
      await tester.pumpAndSettle();

      expect(find.text('Saran shortcut keyboard kasir'), findsAtLeastNWidgets(1));
      expect(find.text('Draf Lokal'), findsWidgets);
    });

    testWidgets('DashboardPage renders real SQLite KPIs, BarChart, top product, low stock, and privacy toggle', (tester) async {
      final db = AppDatabase.forTesting();
      await tester.runAsync(() async {
        await db.getStoreProfile();
        final prodRepo = ProductRepository(db);
        final prodId = await prodRepo.saveProduct(
          const ProductDraft(
            name: 'Nasi Goreng Kampung',
            sellingPrice: 25000,
            costPrice: null, // sengaja kosong agar banner modal parsial muncul
            trackStock: true,
            initialStock: 3,
            minStock: 2,
          ),
        );
        final prod = (await prodRepo.getProductDetails(prodId))!.product;
        final cash = (await db.salesDao.watchPaymentMethods().first).first;

        await PosRepository(db).completeCheckout(
          CheckoutRequest(
            cart: CartState(
              items: [
                CartItem(
                  lineId: 'ng',
                  product: prod,
                  quantity: 2,
                ),
              ],
            ),
            paymentMode: CheckoutPaymentMode.paid,
            paymentMethod: cash,
            paidAmount: 50000,
            tenderedAmount: 50000,
          ),
        );
      });

      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 100));
        await tester.runAsync(db.close);
      });

      await tester.binding.setSurfaceSize(const Size(1280, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(body: DashboardPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Pastikan data riil tampil: Omzet Rp 50.000, produk terlaris & stok menipis (sisa 1 <= min 2)
      expect(find.text('Omzet Bersih Hari Ini'), findsOneWidget);
      expect(find.text('Rp 50.000'), findsWidgets);
      expect(find.textContaining('Estimasi Laba Parsial'), findsOneWidget);
      expect(find.byType(BarChart), findsOneWidget);
      expect(find.text('Nasi Goreng Kampung'), findsAtLeastNWidgets(2));

      // Klik toggle sembunyikan nominal -> nominal berubah menjadi Rp ••••••
      await tester.tap(find.byTooltip('Sembunyikan nominal keuangan'));
      await tester.pumpAndSettle();
      expect(find.text('Rp ••••••'), findsWidgets);
    });
  });
}
