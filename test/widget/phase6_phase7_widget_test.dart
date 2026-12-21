import 'package:catat_laris/app/theme/app_theme.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/core/security/secure_storage_service.dart';
import 'package:catat_laris/features/pos/presentation/pos_page.dart';
import 'package:catat_laris/features/products/data/product_repository.dart';
import 'package:catat_laris/features/products/domain/product_models.dart';
import 'package:catat_laris/features/transactions/presentation/transactions_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  group('Phase 6 & 7 POS and Transactions Widget Flow', () {
    testWidgets('adds product to cart in PosPage, completes Lunas checkout, and persists sale', (
      tester,
    ) async {
      final db = AppDatabase.forTesting();
      await tester.runAsync(() async {
        await db.getStoreProfile();
        await ProductRepository(db).saveProduct(
          const ProductDraft(
            name: 'Es Teh Tarik',
            sellingPrice: 12000,
          ),
        );
      });

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;

      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 100));
        await tester.runAsync(db.close);
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            secureStorageServiceProvider.overrideWithValue(
              InMemorySecureStorageService(),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const PosPage(),
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pumpAndSettle();

      // Ketuk produk di katalog untuk masuk ke keranjang
      expect(find.text('Es Teh Tarik'), findsOneWidget);
      await tester.tap(find.text('Es Teh Tarik'));
      await tester.pumpAndSettle();
      expect(find.text('Keranjang (1)'), findsOneWidget);

      // Buka modal pembayaran
      await tester.tap(find.byKey(const Key('pos_pay_button')));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Pembayaran & Selesaikan Transaksi'), findsOneWidget);

      // Simpan transaksi Lunas
      await tester.ensureVisible(find.byKey(const Key('checkout_confirm_button')));
      await tester.tap(find.byKey(const Key('checkout_confirm_button')));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Transaksi Berhasil Disimpan'), findsOneWidget);

      // Verifikasi tersimpan di SQLite
      final savedSales = await tester.runAsync(() => db.select(db.sales).get());
      expect(savedSales, hasLength(1));
      expect(savedSales!.single.totalAmount, 12000);
      expect(savedSales.single.paymentStatus, 'paid');
    });

    testWidgets('displays persisted sale in TransactionsPage and opens detail modal', (
      tester,
    ) async {
      final db = AppDatabase.forTesting();
      await tester.runAsync(() async {
        await db.getStoreProfile();
        final prodId = await ProductRepository(db).saveProduct(
          const ProductDraft(name: 'Nasi Uduk Betawi', sellingPrice: 18000),
        );
        final prod = (await db.catalogDao.getProductById(prodId))!;
        final cash =
            (await db.salesDao.watchPaymentMethods().first).first;
        await db.salesDao.insertSaleAtomically(
          sale: SalesCompanion.insert(
            id: 'sale-widget-1',
            invoiceNumber: 'CL-20261221-0099',
            saleDate: DateTime.now().millisecondsSinceEpoch,
            orderType: 'dine_in',
            subtotal: 18000,
            totalAmount: 18000,
            paymentStatus: 'paid',
            saleStatus: 'completed',
            createdAt: DateTime.now().millisecondsSinceEpoch,
            updatedAt: DateTime.now().millisecondsSinceEpoch,
          ),
          items: [
            SaleItemsCompanion.insert(
              id: 'si-widget-1',
              saleId: 'sale-widget-1',
              productNameSnapshot: prod.name,
              unitPrice: prod.sellingPrice,
              quantity: 1,
              subtotal: 18000,
              createdAt: DateTime.now().millisecondsSinceEpoch,
            ),
          ],
          itemModifiers: const [],
          initialPayment: PaymentsCompanion.insert(
            id: 'pay-widget-1',
            saleId: 'sale-widget-1',
            paymentMethodName: cash.name,
            amount: 18000,
            tenderedAmount: 20000,
            paymentDate: DateTime.now().millisecondsSinceEpoch,
            createdAt: DateTime.now().millisecondsSinceEpoch,
          ),
        );
      });

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;

      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 100));
        await tester.runAsync(db.close);
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            secureStorageServiceProvider.overrideWithValue(
              InMemorySecureStorageService(),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const TransactionsPage(),
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pumpAndSettle();

      expect(find.text('CL-20261221-0099'), findsOneWidget);

      await tester.tap(find.text('CL-20261221-0099'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Detail Transaksi'), findsOneWidget);
      expect(find.text('Nasi Uduk Betawi'), findsOneWidget);
      expect(find.text('Proses Refund'), findsOneWidget);
    });
  });
}
