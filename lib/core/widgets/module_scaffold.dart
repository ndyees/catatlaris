import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:catat_laris/app/theme/app_spacing.dart';
import 'package:catat_laris/app/theme/theme_provider.dart';
import 'package:catat_laris/features/authentication/presentation/auth_controller.dart';

/// Kerangka halaman standar lintas modul agar header, drawer mobile,
/// dan padding responsif selalu konsisten.
class ModuleScaffold extends ConsumerWidget {
  const ModuleScaffold({
    super.key,
    required this.title,
    required this.body,
    this.subtitle,
    this.actions = const [],
    this.floatingActionButton,
    this.padding,
  });

  final String title;
  final String? subtitle;
  final Widget body;
  final List<Widget> actions;
  final Widget? floatingActionButton;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final width = MediaQuery.sizeOf(context).width;
    final isMobile = AppSpacing.isMobile(width);
    final theme = Theme.of(context);
    final themeMode = ref.watch(themeModeProvider);
    final isPinEnabled =
        ref.watch(authControllerProvider.select((s) => s.isPinEnabled));

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: isMobile
            ? IconButton(
                tooltip: 'Menu Kelola Usaha',
                icon: const Icon(LucideIcons.menu),
                onPressed: () {
                  Scaffold.maybeOf(context)?.openDrawer();
                },
              )
            : null,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title),
            if (subtitle != null)
              Text(
                subtitle!,
                style: theme.textTheme.bodySmall,
              ),
          ],
        ),
        actions: [
          ...actions,
          if (isPinEnabled)
            IconButton(
              tooltip: 'Kunci Aplikasi',
              onPressed: () =>
                  ref.read(authControllerProvider.notifier).lockNow(),
              icon: const Icon(LucideIcons.lock, size: 20),
            ),
          IconButton(
            tooltip: themeMode == ThemeMode.dark
                ? 'Ganti ke mode terang'
                : 'Ganti ke mode gelap',
            onPressed: () =>
                ref.read(themeModeProvider.notifier).toggleLightDark(),
            icon: Icon(
              themeMode == ThemeMode.dark
                  ? LucideIcons.sun
                  : LucideIcons.moon,
              size: 20,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      floatingActionButton: floatingActionButton,
      body: SafeArea(
        child: Padding(
          padding: padding ?? AppSpacing.pagePadding(width),
          child: body,
        ),
      ),
    );
  }
}

/// Kartu status modul untuk fase fondasi sebelum logika bisnis fase lanjutan terhubung.
class ModuleFoundationOverview extends StatelessWidget {
  const ModuleFoundationOverview({
    super.key,
    required this.icon,
    required this.heading,
    required this.description,
    required this.plannedPhase,
  });

  final IconData icon;
  final String heading;
  final String description;
  final String plannedPhase;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  ),
                  child: Icon(
                    icon,
                    size: 28,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  heading,
                  style: theme.textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  description,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xxs + 2,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  ),
                  child: Text(
                    'Dijadwalkan pada $plannedPhase',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSecondaryContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
