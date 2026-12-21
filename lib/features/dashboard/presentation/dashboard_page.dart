import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:catat_laris/app/router/app_routes.dart';
import 'package:catat_laris/app/theme/app_colors.dart';
import 'package:catat_laris/app/theme/app_spacing.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/core/utils/date_formatter.dart';
import 'package:catat_laris/core/widgets/module_scaffold.dart';

/// Menu Utama 1: Dashboard.
/// Phase 1 menghubungkan profil toko & status SQLite secara langsung;
/// metrik omzet, transaksi, piutang, dan grafik diintegrasikan pada Phase 13.
class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storeAsync = ref.watch(storeProfileProvider);
    final theme = Theme.of(context);
    final semantic = context.semanticColors;
    final todayLabel = DateFormatter.formatDateFull(DateTime.now());

    return ModuleScaffold(
      title: 'Dashboard',
      subtitle: todayLabel,
      body: SingleChildScrollView(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSpacing.maxReadableContentWidth,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  color: semantic.brandWarmSurface,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: storeAsync.when(
                      data: (store) => Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(
                              AppSpacing.radiusMd,
                            ),
                            child: Image.asset(
                              'assets/images/logo.png',
                              width: 56,
                              height: 56,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                width: 56,
                                height: 56,
                                color: theme.colorScheme.primaryContainer,
                                child: const Icon(LucideIcons.store),
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  store?.name ?? 'Usaha Kuliner Saya',
                                  style: theme.textTheme.headlineMedium,
                                ),
                                const SizedBox(height: AppSpacing.xxs),
                                Text(
                                  '${store?.businessType ?? 'UMKM Kuliner'} • Database SQLite lokal aktif',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: semantic.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          FilledButton.icon(
                            onPressed: () => context.go(AppRoutes.pos),
                            icon: const Icon(LucideIcons.shoppingBag, size: 18),
                            label: const Text('Buka Kasir'),
                          ),
                        ],
                      ),
                      loading: () => const SizedBox(
                        height: 56,
                        child: Center(child: CircularProgressIndicator()),
                      ),
                      error: (err, _) => Text(
                        'Gagal memuat profil toko: $err',
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Akses Cepat Modul',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    _QuickModuleCard(
                      icon: LucideIcons.shoppingBag,
                      title: 'Kasir (POS)',
                      subtitle: 'Catat transaksi penjualan',
                      onTap: () => context.go(AppRoutes.pos),
                    ),
                    _QuickModuleCard(
                      icon: LucideIcons.package,
                      title: 'Produk & Kategori',
                      subtitle: 'Kelola menu & harga modal',
                      onTap: () => context.go(AppRoutes.products),
                    ),
                    _QuickModuleCard(
                      icon: LucideIcons.wallet,
                      title: 'Rekap Keuangan',
                      subtitle: 'Omzet, HPP, & laba usaha',
                      onTap: () => context.go(AppRoutes.finance),
                    ),
                    _QuickModuleCard(
                      icon: LucideIcons.calculator,
                      title: 'Kalkulator Laba',
                      subtitle: 'Simulasi margin & BEP',
                      onTap: () => context.go(AppRoutes.profitCalculator),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Row(
                      children: [
                        Icon(
                          LucideIcons.shieldCheck,
                          color: semantic.success,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'Fondasi arsitektur, tema adaptif, GoRouter, Riverpod, '
                            'dan SQLite/Drift lokal telah aktif. Data transaksi '
                            'dan ringkasan keuangan aktual akan tampil di sini '
                            'setelah modul transaksi dan keuangan terintegrasi.',
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                      ],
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

class _QuickModuleCard extends StatelessWidget {
  const _QuickModuleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 240,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  ),
                  child: Icon(
                    icon,
                    size: 20,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.textTheme.titleSmall),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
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
