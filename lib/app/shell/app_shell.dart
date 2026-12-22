import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:catat_laris/app/router/app_routes.dart';
import 'package:catat_laris/app/theme/app_colors.dart';
import 'package:catat_laris/app/theme/app_spacing.dart';
import 'package:catat_laris/core/constants/app_constants.dart';

class _NavItem {
  const _NavItem({
    required this.label,
    required this.route,
    required this.icon,
    required this.activeIcon,
  });

  final String label;
  final String route;
  final IconData icon;
  final IconData activeIcon;
}

const List<_NavItem> _primaryNavItems = [
  _NavItem(
    label: 'Dashboard',
    route: AppRoutes.dashboard,
    icon: LucideIcons.layoutDashboard,
    activeIcon: LucideIcons.layoutDashboard,
  ),
  _NavItem(
    label: 'Kasir',
    route: AppRoutes.pos,
    icon: LucideIcons.shoppingBag,
    activeIcon: LucideIcons.shoppingBag,
  ),
  _NavItem(
    label: 'Keuangan',
    route: AppRoutes.finance,
    icon: LucideIcons.wallet,
    activeIcon: LucideIcons.wallet,
  ),
  _NavItem(
    label: 'Kalkulator',
    route: AppRoutes.profitCalculator,
    icon: LucideIcons.calculator,
    activeIcon: LucideIcons.calculator,
  ),
  _NavItem(
    label: 'Masukan',
    route: AppRoutes.feedback,
    icon: LucideIcons.messageSquareText,
    activeIcon: LucideIcons.messageSquareText,
  ),
];

const List<_NavItem> _secondaryNavItems = [
  _NavItem(
    label: 'Produk & Kategori',
    route: AppRoutes.products,
    icon: LucideIcons.package,
    activeIcon: LucideIcons.package,
  ),
  _NavItem(
    label: 'Riwayat Transaksi',
    route: AppRoutes.transactions,
    icon: LucideIcons.receiptText,
    activeIcon: LucideIcons.receiptText,
  ),
  _NavItem(
    label: 'Pengeluaran',
    route: AppRoutes.expenses,
    icon: LucideIcons.banknoteArrowDown,
    activeIcon: LucideIcons.banknoteArrowDown,
  ),
  _NavItem(
    label: 'Inventori & Stok',
    route: AppRoutes.inventory,
    icon: LucideIcons.boxes,
    activeIcon: LucideIcons.boxes,
  ),
  _NavItem(
    label: 'Backup & Restore',
    route: AppRoutes.backup,
    icon: LucideIcons.databaseBackup,
    activeIcon: LucideIcons.databaseBackup,
  ),
  _NavItem(
    label: 'Pengaturan',
    route: AppRoutes.settings,
    icon: LucideIcons.settings,
    activeIcon: LucideIcons.settings,
  ),
];

/// Adaptive Navigation Shell lintas Windows (Sidebar), Tablet (NavigationRail),
/// dan Mobile (Bottom NavigationBar 5 menu utama + Drawer modul pendukung).
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  bool _sidebarCollapsed = false;

  void _onSelectPrimary(int index) {
    widget.navigationShell.goBranch(
      index,
      // Pastikan menekan Dashboard selalu kembali ke /dashboard (bukan tertahan
      // pada rute sekunder Kelola Usaha yang berada di branch 0).
      initialLocation:
          index == 0 || index == widget.navigationShell.currentIndex,
    );
  }

  void _openSecondaryRoute(BuildContext context, String route) {
    final scaffoldState = Scaffold.maybeOf(context);
    if (scaffoldState?.isDrawerOpen ?? false) {
      scaffoldState!.closeDrawer();
    }
    context.go(route);
  }

  @override
  Widget build(BuildContext context) {
    final currentLocation = GoRouterState.of(context).uri.path;
    final isSecondaryRoute = _secondaryNavItems.any(
      (item) => currentLocation.startsWith(item.route),
    );
    final activePrimaryIndex =
        isSecondaryRoute ? -1 : widget.navigationShell.currentIndex;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        if (AppSpacing.isDesktop(width)) {
          return Scaffold(
            body: Row(
              children: [
                _DesktopSidebar(
                  collapsed: _sidebarCollapsed,
                  currentLocation: currentLocation,
                  activePrimaryIndex: activePrimaryIndex,
                  onToggleCollapse: () {
                    setState(() => _sidebarCollapsed = !_sidebarCollapsed);
                  },
                  onSelectPrimary: _onSelectPrimary,
                  onSelectSecondary: (route) =>
                      _openSecondaryRoute(context, route),
                ),
                Expanded(child: widget.navigationShell),
              ],
            ),
          );
        }

        if (AppSpacing.isTablet(width)) {
          return Scaffold(
            drawer: _SecondaryModulesDrawer(
              currentLocation: currentLocation,
              onSelectRoute: (drawerContext, route) =>
                  _openSecondaryRoute(drawerContext, route),
            ),
            body: Row(
              children: [
                Builder(
                  builder: (railContext) => NavigationRail(
                    selectedIndex:
                        isSecondaryRoute ? null : widget.navigationShell.currentIndex,
                    onDestinationSelected: _onSelectPrimary,
                    labelType: NavigationRailLabelType.all,
                    backgroundColor: Theme.of(context).colorScheme.surface,
                    leading: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.sm,
                      ),
                      child: Column(
                        children: [
                          const _BrandLogoMark(size: 36),
                          const SizedBox(height: AppSpacing.xs),
                          IconButton(
                            tooltip: 'Menu Kelola Usaha',
                            onPressed: () =>
                                Scaffold.of(railContext).openDrawer(),
                            icon: const Icon(LucideIcons.menu),
                          ),
                        ],
                      ),
                    ),
                    destinations: [
                      for (final item in _primaryNavItems)
                        NavigationRailDestination(
                          icon: Icon(item.icon, size: 22),
                          selectedIcon: Icon(item.activeIcon, size: 22),
                          label: Text(item.label),
                        ),
                    ],
                  ),
                ),
                const VerticalDivider(width: 1),
                Expanded(child: widget.navigationShell),
              ],
            ),
          );
        }

        final theme = Theme.of(context);
        final semantic = context.semanticColors;
        final baseNavTheme = theme.navigationBarTheme;

        return Scaffold(
          drawer: _SecondaryModulesDrawer(
            currentLocation: currentLocation,
            onSelectRoute: (drawerContext, route) =>
                _openSecondaryRoute(drawerContext, route),
          ),
          body: widget.navigationShell,
          bottomNavigationBar: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: semantic.border),
              ),
            ),
            child: NavigationBarTheme(
              data: isSecondaryRoute
                  ? baseNavTheme.copyWith(
                      indicatorColor: Colors.transparent,
                      overlayColor:
                          const WidgetStatePropertyAll(Colors.transparent),
                      iconTheme: WidgetStatePropertyAll(
                        IconThemeData(
                          color: semantic.textSecondary,
                          size: 22,
                        ),
                      ),
                      labelTextStyle: WidgetStatePropertyAll(
                        theme.textTheme.labelSmall?.copyWith(
                          color: semantic.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    )
                  : baseNavTheme,
              child: NavigationBar(
                selectedIndex: widget.navigationShell.currentIndex,
                onDestinationSelected: _onSelectPrimary,
                destinations: [
                  for (final item in _primaryNavItems)
                    NavigationDestination(
                      icon: Icon(item.icon),
                      selectedIcon: Icon(
                        isSecondaryRoute ? item.icon : item.activeIcon,
                      ),
                      label: item.label,
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DesktopSidebar extends StatelessWidget {
  const _DesktopSidebar({
    required this.collapsed,
    required this.currentLocation,
    required this.activePrimaryIndex,
    required this.onToggleCollapse,
    required this.onSelectPrimary,
    required this.onSelectSecondary,
  });

  final bool collapsed;
  final String currentLocation;
  final int activePrimaryIndex;
  final VoidCallback onToggleCollapse;
  final ValueChanged<int> onSelectPrimary;
  final ValueChanged<String> onSelectSecondary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;
    final sidebarWidth = collapsed ? 76.0 : 256.0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      width: sidebarWidth,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(right: BorderSide(color: semantic.border)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final showExpanded = !collapsed && constraints.maxWidth >= 180;
          return Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  showExpanded ? AppSpacing.md : AppSpacing.xs,
                  AppSpacing.md,
                  showExpanded ? AppSpacing.sm : AppSpacing.xs,
                  AppSpacing.sm,
                ),
                child: showExpanded
                    ? Row(
                        children: [
                          const _BrandLogoMark(size: 36),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppConstants.appName,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: theme.colorScheme.primary,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  'POS & Keuangan UMKM',
                                  style: theme.textTheme.labelSmall,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Ciutkan sidebar',
                            onPressed: onToggleCollapse,
                            icon: const Icon(
                              LucideIcons.panelLeftClose,
                              size: 18,
                            ),
                          ),
                        ],
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const _BrandLogoMark(size: 36),
                          const SizedBox(height: AppSpacing.xs),
                          IconButton(
                            tooltip: 'Perluas sidebar',
                            onPressed: onToggleCollapse,
                            icon: const Icon(
                              LucideIcons.panelLeftOpen,
                              size: 18,
                            ),
                          ),
                        ],
                      ),
              ),
              const Divider(),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: AppSpacing.sm,
                  ),
                  children: [
                    if (showExpanded)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.sm,
                          AppSpacing.xs,
                          AppSpacing.sm,
                          AppSpacing.xs,
                        ),
                        child: Text(
                          'Menu Utama',
                          style: theme.textTheme.labelMedium,
                        ),
                      ),
                    for (var i = 0; i < _primaryNavItems.length; i++)
                      _SidebarTile(
                        item: _primaryNavItems[i],
                        collapsed: !showExpanded,
                        selected: activePrimaryIndex == i &&
                            currentLocation.startsWith(_primaryNavItems[i].route),
                        onTap: () => onSelectPrimary(i),
                      ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
                      child: Divider(),
                    ),
                    if (showExpanded)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.sm,
                          AppSpacing.xxs,
                          AppSpacing.sm,
                          AppSpacing.xs,
                        ),
                        child: Text(
                          'Kelola Usaha',
                          style: theme.textTheme.labelMedium,
                        ),
                      ),
                    for (final item in _secondaryNavItems)
                      _SidebarTile(
                        item: item,
                        collapsed: !showExpanded,
                        selected: currentLocation.startsWith(item.route),
                        onTap: () => onSelectSecondary(item.route),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SidebarTile extends StatelessWidget {
  const _SidebarTile({
    required this.item,
    required this.collapsed,
    required this.selected,
    required this.onTap,
  });

  final _NavItem item;
  final bool collapsed;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;

    final tile = Material(
      color: selected ? theme.colorScheme.primaryContainer : Colors.transparent,
      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      child: InkWell(
        canRequestFocus: false,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: EdgeInsets.symmetric(
            horizontal: collapsed ? AppSpacing.xs : AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          child: Row(
            mainAxisAlignment:
                collapsed ? MainAxisAlignment.center : MainAxisAlignment.start,
            children: [
              Icon(
                selected ? item.activeIcon : item.icon,
                size: 20,
                color: selected
                    ? theme.colorScheme.onPrimaryContainer
                    : semantic.textSecondary,
              ),
              if (!collapsed) ...[
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    item.label,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected
                          ? theme.colorScheme.onPrimaryContainer
                          : theme.colorScheme.onSurface,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: collapsed ? Tooltip(message: item.label, child: tile) : tile,
    );
  }
}

class _SecondaryModulesDrawer extends StatelessWidget {
  const _SecondaryModulesDrawer({
    required this.currentLocation,
    required this.onSelectRoute,
  });

  final String currentLocation;
  final void Function(BuildContext drawerContext, String route) onSelectRoute;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  const _BrandLogoMark(size: 40),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppConstants.appName,
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Kelola Usaha Kuliner',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.xs),
                children: [
                  for (final item in _secondaryNavItems)
                    _SidebarTile(
                      item: item,
                      collapsed: false,
                      selected: currentLocation.startsWith(item.route),
                      onTap: () => onSelectRoute(context, item.route),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BrandLogoMark extends StatelessWidget {
  const _BrandLogoMark({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      child: Image.asset(
        'assets/images/logo.png',
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Container(
          width: size,
          height: size,
          color: AppBrandColors.warmCream,
          alignment: Alignment.center,
          child: const Icon(
            LucideIcons.store,
            color: AppBrandColors.darkBrown,
            size: 20,
          ),
        ),
      ),
    );
  }
}
