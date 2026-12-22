import 'package:catat_laris/app/app.dart';
import 'package:catat_laris/app/theme/app_theme.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/core/security/crypto_service.dart';
import 'package:catat_laris/core/security/secure_storage_service.dart';
import 'package:catat_laris/features/authentication/presentation/auth_controller.dart';
import 'package:catat_laris/features/authentication/presentation/lock_screen.dart';
import 'package:catat_laris/features/products/presentation/products_page.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  group('Phase 4 PIN LockScreen Widget', () {
    testWidgets('rejects wrong PIN and unlocks app with correct 6-digit PIN', (
      tester,
    ) async {
      final db = AppDatabase.forTesting();
      final secureStorage = InMemorySecureStorageService();
      final fastCrypto = CryptoService(pinIterations: 500, backupIterations: 500);
      await tester.runAsync(
        () => db.updateStoreProfile(
          const StoreProfilesCompanion(name: Value('Kedai Uji PIN')),
        ),
      );
      final store = await tester.runAsync(() => db.getStoreProfile());

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          storeProfileProvider.overrideWith((ref) => Stream.value(store)),
          secureStorageServiceProvider.overrideWithValue(secureStorage),
          cryptoServiceProvider.overrideWithValue(fastCrypto),
        ],
      );

      // Aktifkan PIN lalu kunci aplikasi sebelum widget dirender
      await tester.runAsync(() async {
        await container.read(authControllerProvider.notifier).setupPin('123456');
        container.read(authControllerProvider.notifier).lockNow();
      });

      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 100));
        container.dispose();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.runAsync(db.close);
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const CatatLarisApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Harus langsung diarahkan ke LockScreen
      expect(find.byType(LockScreen), findsOneWidget);

      // Masukkan PIN salah: 999999
      for (var i = 0; i < 6; i++) {
        await tester.tap(find.text('9'));
        await tester.pump();
      }
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
      await tester.pumpAndSettle();
      expect(find.textContaining('PIN salah'), findsOneWidget);
      expect(find.byType(LockScreen), findsOneWidget);

      // Masukkan PIN benar: 123456
      for (final d in ['1', '2', '3', '4', '5', '6']) {
        await tester.tap(find.text(d));
        await tester.pump();
      }
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
      await tester.pumpAndSettle();

      // Berhasil terbuka menuju Dashboard
      expect(find.byType(LockScreen), findsNothing);
      expect(find.text('Kedai Uji PIN'), findsOneWidget);
    });
  });

  group('Phase 5 ProductsPage Widget', () {
    testWidgets('creates a product without optional cost price via form dialog', (
      tester,
    ) async {
      final db = AppDatabase.forTesting();
      await tester.runAsync(() => db.getStoreProfile());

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
            home: const ProductsPage(),
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pumpAndSettle();

      expect(find.text('Belum ada produk'), findsOneWidget);

      // Buka modal Tambah Produk
      await tester.tap(find.text('Tambah Produk').first);
      await tester.pumpAndSettle();
      expect(find.text('Tambah Produk Baru'), findsOneWidget);

      // Isi Nama Produk & Harga Jual saja (biarkan Harga Modal kosong)
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('product_name_field')),
          matching: find.byType(TextFormField),
        ),
        'Soto Ayam Lamongan',
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('product_selling_price_field')),
          matching: find.byType(TextFormField),
        ),
        '22000',
      );
      await tester.pump();

      await tester.ensureVisible(find.text('Simpan Produk'));
      await tester.tap(find.text('Simpan Produk'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Soto Ayam Lamongan'), findsOneWidget);
      expect(find.text('Rp 22.000'), findsOneWidget);
      expect(find.text('Belum diisi'), findsOneWidget);
    });
  });
}
