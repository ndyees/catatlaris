import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:catat_laris/core/widgets/module_scaffold.dart';

class BackupPage extends StatelessWidget {
  const BackupPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const ModuleScaffold(
      title: 'Backup & Restore',
      subtitle: 'Pencadangan lokal ZIP, checksum SHA-256, dan enkripsi AES-256',
      body: ModuleFoundationOverview(
        icon: LucideIcons.databaseBackup,
        heading: 'Backup & Restore Data Lokal',
        description:
            'Cadangkan database SQLite dan foto produk secara manual maupun '
            'otomatis saat aplikasi aktif dengan verifikasi integritas.',
        plannedPhase: 'Phase 11 (Backup & Restore)',
      ),
    );
  }
}
