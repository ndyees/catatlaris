import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:catat_laris/core/widgets/module_scaffold.dart';

class InventoryPage extends StatelessWidget {
  const InventoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const ModuleScaffold(
      title: 'Inventori & Stok',
      subtitle: 'Pelacakan stok opsional & riwayat pergerakan stok',
      body: ModuleFoundationOverview(
        icon: LucideIcons.boxes,
        heading: 'Manajemen Inventori Opsional',
        description:
            'Aktifkan pelacakan stok per produk, atur stok minimum, catat '
            'penambahan/penyesuaian stok, dan pantau riwayat stock movements.',
        plannedPhase: 'Phase 9 (Inventory Management)',
      ),
    );
  }
}
