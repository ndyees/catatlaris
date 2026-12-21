import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:catat_laris/core/widgets/module_scaffold.dart';

class ExpensesPage extends StatelessWidget {
  const ExpensesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const ModuleScaffold(
      title: 'Pengeluaran',
      subtitle: 'Catat biaya operasional usaha harian',
      body: ModuleFoundationOverview(
        icon: LucideIcons.banknoteArrowDown,
        heading: 'Pengelolaan Pengeluaran Usaha',
        description:
            'Catat bahan baku, gaji karyawan, sewa tempat, listrik & air, '
            'transportasi, peralatan, dan biaya operasional lainnya yang '
            'otomatis memengaruhi estimasi laba bersih.',
        plannedPhase: 'Phase 8 (Financial Management)',
      ),
    );
  }
}
