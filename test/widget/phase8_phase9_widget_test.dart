import 'package:catat_laris/app/theme/app_theme.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/core/security/secure_storage_service.dart';
import 'package:catat_laris/core/utils/id_generator.dart';
import 'package:catat_laris/features/finance/presentation/finance_page.dart';
import 'package:catat_laris/features/inventory/presentation/inventory_page.dart';
import 'package:catat_laris/features/pos/data/pos_repository.dart';
import 'package:catat_laris/features/pos/domain/pos_models.dart';
import 'package:catat_laris/features/products/data/product_repository.dart';
import 'package:catat_laris/features/products/domain/product_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  group('Phase 8 & 9 Finance and Inventory Widgets', () {
    testWidgets('FinancePage renders real KPI totals and incomplete-cost estimation banner', (
      tester,
    ) async {
      final db = AppDatabase.forTesting();
      await tester.runAsync(() async {
        await db.getStoreProfile();
        final prodId = await ProductRepository(db).saveProduct(
          const ProductDraft(name: 'Sate Ayam', sellingPrice: 25000), // cost NULL
        );
        final prod = (await db.catalogDao.getProductById(prodId))!;
        final cash = (await db.salesDao.watchPaymentMethods().first).first;
        await PosRepository(db).completeCheckout(
          CheckoutRequest(
            cart: CartState(
              items: [
                CartItem(lineId: IdGenerator.newId(), product: prod, quantity: 2),
              ],
            ),
            paymentMode: CheckoutPaymentMode.paid,
            paymentMethod: cash,
            tenderedAmount: 50000,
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
            home: const FinancePage(),
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Estimasi Keuntungan (Data Modal Belum Lengkap)'), findsOneWidget);
      expect(find.text('Rp 50.000'), findsAtLeastNWidgets(1));
      expect(find.text('Ekspor PDF'), findsOneWidget);
      expect(find.text('Ekspor Excel'), findsOneWidget);
    });

    testWidgets('InventoryPage renders tracked product stock and movement history tab', (
      tester,
    ) async {
      final db = AppDatabase.forTesting();
      await tester.runAsync(() async {
        await db.getStoreProfile();
        await ProductRepository(db).saveProduct(
          const ProductDraft(
            name: 'Puding Karamel',
            sellingPrice: 15000,
            trackStock: true,
            initialStock: 4,
            minStock: 5,
            unit: 'cup',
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
            home: const InventoryPage(),
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Puding Karamel'), findsOneWidget);
      expect(find.text('4 cup (Min 5)'), findsOneWidget);

      await tester.tap(find.text('Riwayat Pergerakan'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Stok Awal'), findsOneWidget);
    });
  });
}
