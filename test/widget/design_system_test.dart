import 'package:catat_laris/app/theme/app_theme.dart';
import 'package:catat_laris/core/widgets/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap(Widget child, {ThemeData? theme}) {
  return MaterialApp(
    theme: theme ?? AppTheme.light,
    home: Scaffold(body: child),
  );
}

void main() {
  group('Phase 2 Design System Widgets', () {
    testWidgets('PrimaryButton and SecondaryButton handle taps and loading lock', (
      tester,
    ) async {
      var primaryTapped = 0;
      var secondaryTapped = 0;

      await tester.pumpWidget(
        _wrap(
          Column(
            children: [
              PrimaryButton(
                label: 'Simpan Produk',
                icon: LucideIcons.check,
                onPressed: () => primaryTapped++,
              ),
              PrimaryButton(
                label: 'Memproses',
                isLoading: true,
                onPressed: () => primaryTapped++,
              ),
              SecondaryButton(
                label: 'Batal',
                onPressed: () => secondaryTapped++,
              ),
            ],
          ),
        ),
      );

      await tester.tap(find.text('Simpan Produk'));
      await tester.tap(find.text('Batal'));
      expect(primaryTapped, 1);
      expect(secondaryTapped, 1);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('AppCurrencyInputField formats Rupiah live and parses integer', (
      tester,
    ) async {
      int? lastParsed;
      final controller = TextEditingController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(
          Padding(
            padding: const EdgeInsets.all(16),
            child: AppCurrencyInputField(
              label: 'Harga Jual',
              controller: controller,
              isRequired: true,
              onAmountChanged: (val) => lastParsed = val,
            ),
          ),
        ),
      );

      await tester.enterText(find.byType(TextFormField), '25000');
      await tester.pump();

      expect(controller.text, '25.000');
      expect(lastParsed, 25000);
    });

    testWidgets('ProductCard shows optional cost badge and respects trackStock rule', (
      tester,
    ) async {
      var untrackedTaps = 0;
      var outOfStockTaps = 0;

      await tester.pumpWidget(
        _wrap(
          Row(
            children: [
              SizedBox(
                width: 220,
                child: ProductCard(
                  name: 'Es Kopi Susu',
                  sellingPrice: 18000,
                  hasCostPrice: false,
                  trackStock: false,
                  currentStock: 0,
                  onTap: () => untrackedTaps++,
                ),
              ),
              SizedBox(
                width: 220,
                child: ProductCard(
                  name: 'Croissant Habis',
                  sellingPrice: 24000,
                  trackStock: true,
                  currentStock: 0,
                  onTap: () => outOfStockTaps++,
                ),
              ),
            ],
          ),
        ),
      );

      expect(find.text('Modal belum diisi'), findsOneWidget);
      expect(find.text('Stok habis'), findsOneWidget);

      await tester.tap(find.text('Es Kopi Susu'));
      await tester.tap(find.text('Croissant Habis'));
      expect(untrackedTaps, 1);
      expect(outOfStockTaps, 0);
    });

    testWidgets('StatisticCard masks currency values when hideAmount is true', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          Column(
            children: [
              StatisticCard.currency(
                label: 'Omzet Hari Ini',
                amount: 1250000,
                icon: LucideIcons.trendingUp,
                tone: StatusTone.success,
              ),
              StatisticCard.currency(
                label: 'Estimasi Laba',
                amount: 450000,
                icon: LucideIcons.wallet,
                hideAmount: true,
              ),
            ],
          ),
        ),
      );

      expect(find.text('Rp 1.250.000'), findsOneWidget);
      expect(find.text('Rp ••••••'), findsOneWidget);
    });

    testWidgets('AppDataTable switches between desktop table and mobile cards', (
      tester,
    ) async {
      const rows = ['Nasi Goreng', 'Mie Ayam'];

      Widget buildTable() => SingleChildScrollView(
            child: AppDataTable<String>(
              items: rows,
              columns: [
                AppTableColumn<String>(
                  label: 'Menu',
                  cellBuilder: (_, item) => Text(item),
                ),
              ],
              mobileCardBuilder: (_, item) => Card(
                child: ListTile(title: Text('Mobile: $item')),
              ),
            ),
          );

      // Desktop layout
      tester.view.physicalSize = const Size(1024, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(_wrap(buildTable()));
      expect(find.text('Menu'), findsOneWidget);
      expect(find.text('Nasi Goreng'), findsOneWidget);

      // Mobile layout
      tester.view.physicalSize = const Size(375, 700);
      await tester.pumpWidget(_wrap(buildTable()));
      await tester.pumpAndSettle();
      expect(find.text('Mobile: Nasi Goreng'), findsOneWidget);
      expect(find.text('Menu'), findsNothing);
    });

    testWidgets('AppConfirmationDialog and AppSnackbar interact cleanly', (
      tester,
    ) async {
      bool? confirmed;

      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (context) => PrimaryButton(
              label: 'Hapus Item',
              onPressed: () async {
                confirmed = await AppConfirmationDialog.show(
                  context,
                  title: 'Hapus Pengeluaran',
                  message: 'Yakin ingin menghapus catatan ini?',
                  confirmLabel: 'Hapus',
                  isDestructive: true,
                );
                if (confirmed == true && context.mounted) {
                  AppSnackbar.showSuccess(context, 'Pengeluaran dihapus');
                }
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('Hapus Item'));
      await tester.pumpAndSettle();
      expect(find.text('Hapus Pengeluaran'), findsOneWidget);

      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();
      expect(confirmed, isTrue);
      expect(find.text('Pengeluaran dihapus'), findsOneWidget);
    });
  });
}
