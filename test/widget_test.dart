import 'package:catat_laris/app/app.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/core/security/secure_storage_service.dart';
import 'package:catat_laris/features/onboarding/presentation/store_setup_screen.dart';
import 'package:drift/drift.dart' show Value;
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
    String initialStoreName = 'Kedai Kopi Uji',
  }) async {
    final db = AppDatabase.forTesting();
    if (initialStoreName.isNotEmpty) {
      await tester.runAsync(
        () => db.updateStoreProfile(
          StoreProfilesCompanion(name: Value(initialStoreName)),
        ),
      );
    }
    final store = await tester.runAsync(() => db.getStoreProfile());

    tester.view.physicalSize = surfaceSize;
    tester.view.devicePixelRatio = 1.0;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          if (initialStoreName.isNotEmpty)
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
      expect(find.text('Kedai Kopi Uji'), findsOneWidget);
      expect(find.text('Menu Utama'), findsOneWidget);
      expect(find.text('Kelola Usaha'), findsOneWidget);

      await tester.tap(find.text('Kasir').first);
      await tester.pumpAndSettle();
      expect(find.text('Keranjang (0)'), findsOneWidget);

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
      for (final label in const [
        'Dashboard',
        'Kasir',
        'Keuangan',
        'Kalkulator',
        'Masukan',
      ]) {
        expect(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text(label),
          ),
          findsOneWidget,
        );
      }
    });

    testWidgets('prompts new user to fill store name before entering Dashboard', (
      tester,
    ) async {
      final db = await pumpApp(
        tester,
        surfaceSize: const Size(1280, 800),
        initialStoreName: '',
      );
      addTearDown(() => disposeApp(tester, db));

      expect(find.byType(StoreSetupScreen), findsOneWidget);
      expect(find.text('Selamat Datang di Catat Laris'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField), 'Warung Bakso Maju');
      await tester.tap(find.text('Mulai Aplikasi'));
      await tester.pumpAndSettle();

      expect(find.byType(StoreSetupScreen), findsNothing);
      expect(find.text('Warung Bakso Maju'), findsOneWidget);
    });
  });
}
