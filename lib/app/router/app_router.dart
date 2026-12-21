import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:catat_laris/app/router/app_routes.dart';
import 'package:catat_laris/app/shell/app_shell.dart';
import 'package:catat_laris/features/authentication/presentation/lock_screen.dart';
import 'package:catat_laris/features/backup/presentation/backup_page.dart';
import 'package:catat_laris/features/dashboard/presentation/dashboard_page.dart';
import 'package:catat_laris/features/expenses/presentation/expenses_page.dart';
import 'package:catat_laris/features/feedback/presentation/feedback_page.dart';
import 'package:catat_laris/features/finance/presentation/finance_page.dart';
import 'package:catat_laris/features/inventory/presentation/inventory_page.dart';
import 'package:catat_laris/features/pos/presentation/pos_page.dart';
import 'package:catat_laris/features/products/presentation/products_page.dart';
import 'package:catat_laris/features/profit_calculator/presentation/profit_calculator_page.dart';
import 'package:catat_laris/features/settings/presentation/settings_page.dart';
import 'package:catat_laris/features/transactions/presentation/transactions_page.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

/// Status kunci aplikasi sementara di Phase 1 (akan dihubungkan ke PIN Service di Phase 4).
final isAppLockedProvider =
    NotifierProvider<AppLockStateNotifier, bool>(AppLockStateNotifier.new);

class AppLockStateNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void lock() => state = true;
  void unlock() => state = false;
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final isLocked = ref.watch(isAppLockedProvider);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: AppRoutes.dashboard,
    redirect: (context, state) {
      final goingToLock = state.uri.path == AppRoutes.lock;
      if (isLocked && !goingToLock) {
        return AppRoutes.lock;
      }
      if (!isLocked && goingToLock) {
        return AppRoutes.dashboard;
      }
      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.lock,
        name: 'lock',
        builder: (context, state) => const LockScreen(),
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
                builder: (context, state) => const DashboardPage(),
              ),
              GoRoute(
                path: AppRoutes.products,
                name: 'products',
                builder: (context, state) => const ProductsPage(),
              ),
              GoRoute(
                path: AppRoutes.transactions,
                name: 'transactions',
                builder: (context, state) => const TransactionsPage(),
              ),
              GoRoute(
                path: AppRoutes.expenses,
                name: 'expenses',
                builder: (context, state) => const ExpensesPage(),
              ),
              GoRoute(
                path: AppRoutes.inventory,
                name: 'inventory',
                builder: (context, state) => const InventoryPage(),
              ),
              GoRoute(
                path: AppRoutes.backup,
                name: 'backup',
                builder: (context, state) => const BackupPage(),
              ),
              GoRoute(
                path: AppRoutes.settings,
                name: 'settings',
                builder: (context, state) => const SettingsPage(),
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
