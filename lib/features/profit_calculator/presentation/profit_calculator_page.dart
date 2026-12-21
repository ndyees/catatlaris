import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:catat_laris/core/widgets/module_scaffold.dart';

class ProfitCalculatorPage extends StatelessWidget {
  const ProfitCalculatorPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const ModuleScaffold(
      title: 'Kalkulator Laba',
      subtitle: 'Simulasi harga, margin, dan Break-Even Point (BEP)',
      body: ModuleFoundationOverview(
        icon: LucideIcons.calculator,
        heading: 'Kalkulator Laba & Simulasi Usaha',
        description:
            'Hitung laba per produk, margin keuntungan, target harga jual, '
            'estimasi keuntungan harian, serta Break-Even Point (BEP) secara '
            'terpisah dari laporan transaksi aktual.',
        plannedPhase: 'Phase 10 (Profit Calculator)',
      ),
    );
  }
}
