import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:catat_laris/app/theme/app_spacing.dart';
import 'package:catat_laris/app/theme/theme_provider.dart';
import 'package:catat_laris/core/constants/app_constants.dart';
import 'package:catat_laris/core/widgets/module_scaffold.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final themeMode = ref.watch(themeModeProvider);

    return ModuleScaffold(
      title: 'Pengaturan',
      subtitle: 'Tampilan, profil usaha, keamanan PIN, dan sistem',
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            LucideIcons.palette,
                            size: 20,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Text(
                            'Tampilan Aplikasi',
                            style: theme.textTheme.titleMedium,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      SegmentedButton<ThemeMode>(
                        segments: const [
                          ButtonSegment(
                            value: ThemeMode.light,
                            label: Text('Terang'),
                            icon: Icon(LucideIcons.sun, size: 16),
                          ),
                          ButtonSegment(
                            value: ThemeMode.dark,
                            label: Text('Gelap'),
                            icon: Icon(LucideIcons.moon, size: 16),
                          ),
                          ButtonSegment(
                            value: ThemeMode.system,
                            label: Text('Sistem'),
                            icon: Icon(LucideIcons.monitor, size: 16),
                          ),
                        ],
                        selected: {themeMode},
                        onSelectionChanged: (selection) {
                          ref
                              .read(themeModeProvider.notifier)
                              .setThemeMode(selection.first);
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              const Card(
                child: ListTile(
                  leading: Icon(LucideIcons.info),
                  title: Text(AppConstants.appName),
                  subtitle: Text(
                    'Versi ${AppConstants.appVersion} • Skema DB v${AppConstants.databaseSchemaVersion}',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
