import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:catat_laris/core/widgets/module_scaffold.dart';

class ProductsPage extends StatelessWidget {
  const ProductsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const ModuleScaffold(
      title: 'Produk & Kategori',
      subtitle: 'Kelola menu, harga modal opsional, varian, dan modifier',
      body: ModuleFoundationOverview(
        icon: LucideIcons.package,
        heading: 'Manajemen Produk & Kategori',
        description:
            'Tambah, ubah, dan nonaktifkan produk kuliner beserta foto lokal, '
            'harga modal opsional, varian, modifier, dan pengaturan stok.',
        plannedPhase: 'Phase 5 (Product Management)',
      ),
    );
  }
}
