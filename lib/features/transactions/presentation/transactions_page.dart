import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:catat_laris/core/widgets/module_scaffold.dart';

class TransactionsPage extends StatelessWidget {
  const TransactionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const ModuleScaffold(
      title: 'Riwayat Transaksi',
      subtitle: 'Detail penjualan, pembayaran lanjutan, dan refund',
      body: ModuleFoundationOverview(
        icon: LucideIcons.receiptText,
        heading: 'Riwayat Transaksi & Refund',
        description:
            'Telusuri transaksi historis dengan snapshot harga, tambahkan '
            'pembayaran lanjutan untuk transaksi belum lunas/sebagian, serta '
            'proses refund penuh atau parsial.',
        plannedPhase: 'Phase 6 & Phase 7 (POS & Refund Management)',
      ),
    );
  }
}
