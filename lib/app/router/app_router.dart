import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:catat_laris/app/router/app_routes.dart';
import 'package:catat_laris/app/shell/app_shell.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/features/authentication/presentation/auth_controller.dart';
import 'package:catat_laris/features/authentication/presentation/lock_screen.dart';
import 'package:catat_laris/features/backup/presentation/backup_page.dart';
import 'package:catat_laris/features/dashboard/presentation/dashboard_page.dart';
import 'package:catat_laris/features/expenses/presentation/expenses_page.dart';
import 'package:catat_laris/features/feedback/presentation/feedback_page.dart';
import 'package:catat_laris/features/finance/presentation/finance_page.dart';
import 'package:catat_laris/features/inventory/presentation/inventory_page.dart';
import 'package:catat_laris/features/onboarding/presentation/store_setup_screen.dart';
import 'package:catat_laris/features/pos/presentation/pos_page.dart';
import 'package:catat_laris/features/products/presentation/products_page.dart';
import 'package:catat_laris/features/profit_calculator/presentation/profit_calculator_page.dart';
import 'package:catat_laris/features/settings/presentation/settings_page.dart';
import 'package:catat_laris/features/transactions/presentation/transactions_page.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

/// Status kunci aplikasi yang terhubung langsung ke [authControllerProvider].
final isAppLockedProvider = Provider<bool>((ref) {
  return ref.watch(authControllerProvider.select((s) => s.isLocked));
});

/// Status apakah pengguna baru perlu mengisi nama toko terlebih dahulu.
final needsStoreSetupProvider = Provider<bool>((ref) {
  final storeAsync = ref.watch(storeProfileProvider);
  if (storeAsync.isLoading) return false;
  final name = storeAsync.value?.name.trim() ?? '';
  return name.isEmpty;
});

final appRouterProvider = Provider<GoRouter>((ref) {
  final isLocked = ref.watch(isAppLockedProvider);
  final needsStoreSetup = ref.watch(needsStoreSetupProvider);

  final initialLocation = isLocked
      ? AppRoutes.lock
      : needsStoreSetup
          ? AppRoutes.storeSetup
          : AppRoutes.dashboard;

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: initialLocation,
    redirect: (context, state) {
      final path = state.uri.path;
      final goingToLock = path == AppRoutes.lock;
      final goingToStoreSetup = path == AppRoutes.storeSetup;

      if (isLocked) {
        return goingToLock ? null : AppRoutes.lock;
      }
      if (needsStoreSetup) {
        return goingToStoreSetup ? null : AppRoutes.storeSetup;
      }
      if (goingToLock || goingToStoreSetup) {
        return AppRoutes.dashboard;
      }
      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.lock,
        name: 'lock',
        pageBuilder: (context, state) => const NoTransitionPage(
          child: LockScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.storeSetup,
        name: 'store_setup',
        pageBuilder: (context, state) => const NoTransitionPage(
          child: StoreSetupScreen(),
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.dashboard,
                name: 'dashboard',
                pageBuilder: (context, state) => const NoTransitionPage(
                  child: DashboardPage(),
                ),
              ),
              GoRoute(
                path: AppRoutes.products,
                name: 'products',
                pageBuilder: (context, state) => const NoTransitionPage(
                  child: ProductsPage(),
                ),
              ),
              GoRoute(
                path: AppRoutes.transactions,
                name: 'transactions',
                pageBuilder: (context, state) => const NoTransitionPage(
                  child: TransactionsPage(),
                ),
              ),
              GoRoute(
                path: AppRoutes.expenses,
                name: 'expenses',
                pageBuilder: (context, state) => const NoTransitionPage(
                  child: ExpensesPage(),
                ),
              ),
              GoRoute(
                path: AppRoutes.inventory,
                name: 'inventory',
                pageBuilder: (context, state) => const NoTransitionPage(
                  child: InventoryPage(),
                ),
              ),
              GoRoute(
                path: AppRoutes.backup,
                name: 'backup',
                pageBuilder: (context, state) => const NoTransitionPage(
                  child: BackupPage(),
                ),
              ),
              GoRoute(
                path: AppRoutes.settings,
                name: 'settings',
                pageBuilder: (context, state) => const NoTransitionPage(
                  child: SettingsPage(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.pos,
                name: 'pos',
                builder: (context, state) => const PosPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.finance,
                name: 'finance',
                builder: (context, state) => const FinancePage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.profitCalculator,
                name: 'profit_calculator',
                builder: (context, state) => const ProfitCalculatorPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.feedback,
                name: 'feedback',
                builder: (context, state) => const FeedbackPage(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
