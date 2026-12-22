import 'package:catat_laris/app/app.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/core/security/secure_storage_service.dart';
import 'package:catat_laris/features/feedback/data/feedback_repository.dart';
import 'package:catat_laris/features/feedback/domain/feedback_models.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

class _OfflineConnectivityStub implements ConnectivityChecker {
  @override
  Future<bool> hasInternetConnection() async => false;
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  group('Phase 14 — Full 11-Module Navigation & Responsive QA', () {
    testWidgets(
      'navigates cleanly across all 11 screens on Desktop (1280x800) with zero exceptions',
      (tester) async {
        final db = AppDatabase.forTesting();
        await tester.runAsync(
          () => db.updateStoreProfile(
            const StoreProfilesCompanion(name: Value('Kedai QA Desktop')),
          ),
        );
        final store = await tester.runAsync(() => db.getStoreProfile());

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
              storeProfileProvider.overrideWith((ref) => Stream.value(store)),
              secureStorageServiceProvider.overrideWithValue(
                InMemorySecureStorageService(),
              ),
              connectivityCheckerProvider.overrideWithValue(
                _OfflineConnectivityStub(),
              ),
            ],
            child: const CatatLarisApp(),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Dashboard (awal)
        expect(find.text('Omzet Bersih Hari Ini'), findsOneWidget);

        // 2–11. Navigasi ke seluruh 10 modul lainnya via sidebar desktop
        final targets = <(String navLabel, String expectedText)>[
          ('Kasir', 'Keranjang (0)'),
          ('Keuangan', 'Keuangan'),
          ('Kalkulator', 'Laba & Margin'),
          ('Masukan', 'Halaman ini hanya bisa diakses ketika online'),
          ('Produk & Kategori', 'Produk & Kategori'),
          ('Riwayat Transaksi', 'Riwayat Transaksi'),
          ('Pengeluaran', 'Pengeluaran'),
          ('Inventori & Stok', 'Inventori & Stok'),
          ('Backup & Restore', 'Backup Manual Lokal'),
          ('Pengaturan', 'Profil Toko'),
        ];

        for (final (navLabel, expected) in targets) {
          final navFinder = find.text(navLabel).first;
          await tester.ensureVisible(navFinder);
          await tester.tap(navFinder);
          await tester.pumpAndSettle();
          expect(
            find.text(expected),
            findsAtLeastNWidgets(1),
            reason: 'Gagal memuat halaman untuk menu "$navLabel"',
          );
          expect(tester.takeException(), isNull);
        }

        // Uji klik tombol Restore Backup pada Desktop (Dialog + GoRouter)
        await tester.tap(find.text('Backup & Restore').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Restore Backup'));
        await tester.pumpAndSettle();
        expect(find.text('Sarankan Backup Data Saat Ini'), findsOneWidget);
        await tester.tap(find.text('Lewati & Lanjut Pilih File Backup'));
        await tester.pumpAndSettle();
        expect(find.text('Backup Manual Lokal'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'navigates cleanly across mobile BottomNav and Drawer (390x844) with zero exceptions',
      (tester) async {
        final db = AppDatabase.forTesting();
        await tester.runAsync(
          () => db.updateStoreProfile(
            const StoreProfilesCompanion(name: Value('Kedai QA Desktop')),
          ),
        );
        final store = await tester.runAsync(() => db.getStoreProfile());

        tester.view.physicalSize = const Size(390, 844);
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
              storeProfileProvider.overrideWith((ref) => Stream.value(store)),
              secureStorageServiceProvider.overrideWithValue(
                InMemorySecureStorageService(),
              ),
              connectivityCheckerProvider.overrideWithValue(
                _OfflineConnectivityStub(),
              ),
            ],
            child: const CatatLarisApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Uji seluruh 5 tab menu utama pada NavigationBar mobile
        for (final tab in const ['Kasir', 'Keuangan', 'Kalkulator', 'Masukan', 'Dashboard']) {
          await tester.tap(find.text(tab).last);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }

        // Buka Drawer mobile dan akses modul pendukung Backup & Restore
        await tester.tap(find.byTooltip('Menu Kelola Usaha'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(Drawer),
            matching: find.text('Backup & Restore'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Backup Manual Lokal'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Regresi bug layar hitam saat klik Restore di Android/mobile (AppBottomSheet + GoRouter)
        final mobileRestoreBtn = find.text('Restore Backup');
        await tester.ensureVisible(mobileRestoreBtn);
        await tester.tap(mobileRestoreBtn);
        await tester.pumpAndSettle();
        expect(find.text('Sarankan Backup Data Saat Ini'), findsOneWidget);

        // Tutup modal saran pra-restore dengan tombol opsi di dalam body bottom sheet
        await tester.tap(find.text('Lewati & Lanjut Pilih File Backup'));
        await tester.pumpAndSettle();

        // Pastikan GoRouter tidak ter-pop ke layar hitam dan halaman Backup tetap tampil
        expect(find.text('Backup Manual Lokal'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Pastikan saat berada di Kelola Usaha (Backup), NavigationBar tidak menampilkan indikator aktif
        final navThemeOnSecondary = tester.widget<NavigationBarTheme>(
          find.ancestor(
            of: find.byType(NavigationBar),
            matching: find.byType(NavigationBarTheme),
          ),
        );
        expect(navThemeOnSecondary.data.indicatorColor, Colors.transparent);

        // Kembali ke Dashboard dari Kelola Usaha via BottomNav
        await tester.tap(find.text('Dashboard').last);
        await tester.pumpAndSettle();
        expect(find.text('Omzet Bersih Hari Ini'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
