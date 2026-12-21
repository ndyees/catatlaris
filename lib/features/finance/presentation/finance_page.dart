import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:catat_laris/core/widgets/module_scaffold.dart';

class FinancePage extends StatelessWidget {
  const FinancePage({super.key});

  @override
  Widget build(BuildContext context) {
    return const ModuleScaffold(
      title: 'Rekap Keuangan',
      subtitle: 'Pembukuan sederhana UMKM kuliner',
      body: ModuleFoundationOverview(
        icon: LucideIcons.wallet,
        heading: 'Rekap Keuangan & Laporan',
        description:
            'Ringkasan omzet kotor & bersih, pembayaran diterima, sisa tagihan, '
            'HPP snapshot dengan indikator kelengkapan modal, laba kotor, '
            'pengeluaran, estimasi laba bersih, margin, dan ekspor PDF/Excel.',
        plannedPhase: 'Phase 8 (Financial Management)',
      ),
    );
  }
}
