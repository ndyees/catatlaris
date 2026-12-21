import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:catat_laris/core/widgets/module_scaffold.dart';

class FeedbackPage extends StatelessWidget {
  const FeedbackPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const ModuleScaffold(
      title: 'Kritik & Saran',
      subtitle: 'Kirim masukan ke pengembang (memerlukan koneksi internet)',
      body: ModuleFoundationOverview(
        icon: LucideIcons.messageSquareText,
        heading: 'Kritik & Saran',
        description:
            'Formulir kritik, saran, keluhan, laporan bug, dan permintaan fitur '
            'dengan simpan draf offline lokal serta pengiriman online ke Supabase.',
        plannedPhase: 'Phase 12 (Feedback System)',
      ),
    );
  }
}
