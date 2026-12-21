import 'package:catat_laris/app/app.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/core/security/secure_storage_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  Future<AppDatabase> pumpApp(
    WidgetTester tester, {
    required Size surfaceSize,
  }) async {
    final db = AppDatabase.forTesting();
    final store = await tester.runAsync(() => db.getStoreProfile());

    tester.view.physicalSize = surfaceSize;
    tester.view.devicePixelRatio = 1.0;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          storeProfileProvider.overrideWith((ref) => Stream.value(store)),
          secureStorageServiceProvider.overrideWithValue(
            InMemorySecureStorageService(),
          ),
        ],
        child: const CatatLarisApp(),
      ),
    );
    await tester.pumpAndSettle();
    return db;
  }

  Future<void> disposeApp(WidgetTester tester, AppDatabase db) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));
    await tester.runAsync(db.close);
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  }

  group('CatatLarisApp Adaptive Shell', () {
    testWidgets('renders desktop sidebar and navigates across primary modules', (
      tester,
    ) async {
      final db = await pumpApp(tester, surfaceSize: const Size(1280, 800));
      addTearDown(() => disposeApp(tester, db));

      expect(find.text('Catat Laris'), findsOneWidget);
      expect(find.text('Usaha Kuliner Saya'), findsOneWidget);
      expect(find.text('Menu Utama'), findsOneWidget);
      expect(find.text('Kelola Usaha'), findsOneWidget);

      await tester.tap(find.text('Kasir').first);
      await tester.pumpAndSettle();
      expect(find.text('Modul Kasir (POS)'), findsOneWidget);

      await tester.tap(find.text('Pengaturan').first);
      await tester.pumpAndSettle();
      expect(find.text('Profil Toko'), findsOneWidget);

      await tester.ensureVisible(find.text('Gelap'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gelap'));
      await tester.pumpAndSettle();
      final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.themeMode, ThemeMode.dark);
    });

    testWidgets('renders mobile bottom navigation bar cleanly at 390px width', (
      tester,
    ) async {
      final db = await pumpApp(tester, surfaceSize: const Size(390, 844));
      addTearDown(() => disposeApp(tester, db));

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('Dashboard'), findsAtLeastNWidgets(1));
      expect(find.text('Kasir'), findsOneWidget);
      expect(find.text('Keuangan'), findsOneWidget);
      expect(find.text('Kalkulator'), findsOneWidget);
      expect(find.text('Masukan'), findsOneWidget);
    });
  });
}
