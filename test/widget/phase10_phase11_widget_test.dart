import 'package:catat_laris/app/theme/app_theme.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/features/backup/presentation/backup_page.dart';
import 'package:catat_laris/features/profit_calculator/presentation/profit_calculator_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  group('Phase 10 & Phase 11 Widget Tests', () {
    testWidgets('ProfitCalculatorPage renders simulation banner, calculates live, and saves to history', (tester) async {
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
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(body: ProfitCalculatorPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Pastikan banner pemisahan simulasi vs laporan aktual selalu tampil
      expect(find.textContaining('Mode Simulasi'), findsWidgets);
      expect(find.text('Kalkulator Laba'), findsOneWidget);

      // Default input (25.000 jual - 12.000 modal = Rp 13.000 laba, 52.0% margin)
      expect(find.text('Rp 13.000'), findsWidgets);
      expect(find.text('52.0%'), findsWidgets);

      // Simpan simulasi ke profit_calculations dan cek tab Riwayat Simulasi
      await tester.tap(find.text('Simpan Simulasi'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Riwayat Simulasi'));
      await tester.pumpAndSettle();

      expect(find.text('Simulasi Laba Produk'), findsOneWidget);
    });

    testWidgets('BackupPage renders manual backup, AES-256 toggle, auto-backup, and pre-restore advice modal', (tester) async {
      final db = AppDatabase.forTesting();
      await tester.runAsync(() => db.getStoreProfile());

      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 100));
        await tester.runAsync(db.close);
      });

      await tester.binding.setSurfaceSize(const Size(1280, 960));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(body: BackupPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Backup & Restore'), findsOneWidget);
      expect(find.text('Backup Manual Lokal'), findsOneWidget);
      expect(find.text('Backup Otomatis Saat Aplikasi Aktif'), findsOneWidget);
      expect(find.text('Keamanan Data & Privasi PIN'), findsOneWidget);

      // Aktifkan toggle enkripsi AES-256 -> field kata sandi harus muncul
      await tester.tap(find.text('Enkripsi File Backup (AES-256-GCM)'));
      await tester.pumpAndSettle();
      expect(find.text('Kata Sandi Enkripsi (min. 6 karakter)'), findsOneWidget);
      expect(find.text('Buat Backup Terenkripsi (AES-256)'), findsOneWidget);

      // Klik Restore Backup -> wajib muncul dialog saran backup data saat ini terlebih dahulu (PRD §8)
      await tester.tap(find.text('Restore Backup'));
      await tester.pumpAndSettle();
      expect(find.text('Sarankan Backup Data Saat Ini'), findsOneWidget);
      expect(
        find.text('Buat Backup Pengaman Dulu (Disarankan)'),
        findsOneWidget,
      );
    });
  });
}
