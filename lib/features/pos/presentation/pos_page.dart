import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:catat_laris/core/widgets/module_scaffold.dart';

class PosPage extends StatelessWidget {
  const PosPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const ModuleScaffold(
      title: 'Kasir (Point of Sale)',
      subtitle: 'Pencatatan transaksi penjualan offline-first',
      body: ModuleFoundationOverview(
        icon: LucideIcons.shoppingBag,
        heading: 'Modul Kasir (POS)',
        description:
            'Katalog cepat, keranjang belanja, varian & modifier, diskon, '
            'dine-in/takeaway/delivery, pembayaran Lunas/Belum Lunas/Sebagian, '
            'dan cetak atau bagikan struk.',
        plannedPhase: 'Phase 6 (Point of Sale)',
      ),
    );
  }
}
