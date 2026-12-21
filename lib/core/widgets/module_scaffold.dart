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
