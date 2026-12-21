import 'dart:math' as math;

import 'package:catat_laris/core/constants/app_constants.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/core/utils/date_formatter.dart';
import 'package:catat_laris/features/dashboard/domain/dashboard_models.dart';
import 'package:catat_laris/features/finance/data/finance_repository.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  return DashboardRepository(
    db: ref.watch(appDatabaseProvider),
    financeRepository: ref.watch(financeRepositoryProvider),
  );
});

/// Snapshot riil Dashboard dari SQLite; otomatis segar saat database di-reload.
final dashboardSnapshotProvider = FutureProvider<DashboardSnapshot>((ref) {
  ref.watch(appDatabaseProvider);
  return ref.read(dashboardRepositoryProvider).loadDashboardSnapshot();
});

/// Controller privasi sembunyikan/tampilkan nominal keuangan di Dashboard (PRD §4.1).
class HideFinancialAmountsController extends Notifier<bool> {
  bool _loaded = false;

  @override
  bool build() {
    ref.watch(appDatabaseProvider);
    if (!_loaded) {
      _loaded = true;
      Future.microtask(_loadPersisted);
    }
    return false;
  }

  Future<void> _loadPersisted() async {
    try {
      final raw = await ref
          .read(appDatabaseProvider)
          .getSetting(AppSettingKeys.hideFinancialAmounts);
      if (raw == 'true' && !state) {
        state = true;
      }
    } catch (_) {}
  }

  Future<void> toggle() async {
    final next = !state;
    state = next;
    await ref.read(appDatabaseProvider).upsertSetting(
          AppSettingKeys.hideFinancialAmounts,
          next ? 'true' : 'false',
        );
  }
}

final hideFinancialAmountsProvider =
    NotifierProvider<HideFinancialAmountsController, bool>(
  HideFinancialAmountsController.new,
);

/// Repository agregasi Dashboard berbasis sumber data SQLite & business logic aktual (PRD §4.1).
class DashboardRepository {
  DashboardRepository({
    required this.db,
    required this.financeRepository,
  });

  final AppDatabase db;
  final FinanceRepository financeRepository;

  Future<DashboardSnapshot> loadDashboardSnapshot({DateTime? now}) async {
    final current = (now ?? DateTime.now()).toLocal();
    final todayStart = DateFormatter.startOfDay(current);
    final todayEnd = DateFormatter.endOfDay(current);

    // 1. Ringkasan keuangan hari ini memakai rumus identik FinanceRepository (single source of truth)
    final todaySummary = await financeRepository.getFinancialSummary(
      start: todayStart,
      end: todayEnd,
    );

    // 2. Tren 7 hari terakhir (termasuk hari ini)
    final trendStart = DateFormatter.startOfDay(
      todayStart.subtract(const Duration(days: 6)),
    );
    final trendStartMs = trendStart.millisecondsSinceEpoch;
    final trendEndMs = todayEnd.millisecondsSinceEpoch;

    final sales7d = await db.financeDao.getSalesInRange(trendStartMs, trendEndMs);
    final refunds7d =
        await db.financeDao.getRefundsInRange(trendStartMs, trendEndMs);
    final expenses7d =
        await db.financeDao.getExpensesInRange(trendStartMs, trendEndMs);

    final grossByDay = <String, int>{};
    final countByDay = <String, int>{};
    for (final s in sales7d) {
      final key = _dayKey(DateTime.fromMillisecondsSinceEpoch(s.saleDate));
      grossByDay[key] = (grossByDay[key] ?? 0) + s.totalAmount;
      countByDay[key] = (countByDay[key] ?? 0) + 1;
    }

    final refundByDay = <String, int>{};
    for (final r in refunds7d) {
      final key = _dayKey(DateTime.fromMillisecondsSinceEpoch(r.refundDate));
      refundByDay[key] = (refundByDay[key] ?? 0) + r.salesAdjustmentAmount;
    }

    final expenseByDay = <String, int>{};
    for (final e in expenses7d) {
      final key = _dayKey(DateTime.fromMillisecondsSinceEpoch(e.expenseDate));
      expenseByDay[key] = (expenseByDay[key] ?? 0) + e.amount;
    }

    final trendPoints = <DailyTrendPoint>[];
    for (var i = 0; i < 7; i++) {
      final day = DateTime(
        trendStart.year,
        trendStart.month,
        trendStart.day + i,
      );
      final key = _dayKey(day);
      final netSales = math.max(
        0,
        (grossByDay[key] ?? 0) - (refundByDay[key] ?? 0),
      );
      trendPoints.add(
        DailyTrendPoint(
          date: day,
          netSales: netSales,
          expenses: expenseByDay[key] ?? 0,
          transactionCount: countByDay[key] ?? 0,
        ),
      );
    }

    // 3. Produk terlaris (30 hari terakhir, memperhitungkan pengurangan refund)
    final topStart = DateFormatter.startOfDay(
      todayStart.subtract(const Duration(days: 29)),
    );
    final items30d = await db.financeDao.getSaleItemsInRange(
      topStart.millisecondsSinceEpoch,
      trendEndMs,
    );
    final qtyMap = <String, int>{};
    final revMap = <String, int>{};
    final nameMap = <String, String>{};

    for (final item in items30d) {
      final netQty = math.max(0, item.quantity - item.refundedQuantity);
      if (netQty <= 0) continue;
      final key = item.productId ?? 'snapshot:${item.productNameSnapshot}';
      final netRev = item.quantity > 0
          ? (item.subtotal * netQty) ~/ item.quantity
          : 0;
      qtyMap[key] = (qtyMap[key] ?? 0) + netQty;
      revMap[key] = (revMap[key] ?? 0) + netRev;
      nameMap[key] = item.productNameSnapshot;
    }

    final topProducts = qtyMap.keys
        .map(
          (id) => TopSellingProduct(
            productId: id,
            productName: nameMap[id] ?? 'Produk',
            netUnitsSold: qtyMap[id] ?? 0,
            netRevenue: revMap[id] ?? 0,
          ),
        )
        .toList()
      ..sort((a, b) {
        final byQty = b.netUnitsSold.compareTo(a.netUnitsSold);
        if (byQty != 0) return byQty;
        return b.netRevenue.compareTo(a.netRevenue);
      });

    // 4. Peringatan stok menipis & hitungan ringkas lainnya
    final lowStockProducts = await db.operationsDao.getLowStockProducts();

    final activeProductCount = await _countActiveProducts();
    final unpaidOrPartialSaleCount = await _countOutstandingSales();

    return DashboardSnapshot(
      generatedAt: current,
      todaySummary: todaySummary,
      trend7Days: trendPoints,
      topProducts: topProducts.take(5).toList(),
      lowStockProducts: lowStockProducts,
      activeProductCount: activeProductCount,
      unpaidOrPartialSaleCount: unpaidOrPartialSaleCount,
    );
  }

  Future<int> _countActiveProducts() async {
    final countExp = db.products.id.count();
    final query = db.selectOnly(db.products)
      ..addColumns([countExp])
      ..where(
        db.products.deletedAt.isNull() & db.products.isActive.equals(true),
      );
    final row = await query.getSingle();
    return row.read(countExp) ?? 0;
  }

  Future<int> _countOutstandingSales() async {
    final countExp = db.sales.id.count();
    final query = db.selectOnly(db.sales)
      ..addColumns([countExp])
      ..where(db.sales.remainingBalance.isBiggerThanValue(0));
    final row = await query.getSingle();
    return row.read(countExp) ?? 0;
  }

  String _dayKey(DateTime dt) {
    final local = dt.toLocal();
    return '${local.year}-${local.month}-${local.day}';
  }
}
