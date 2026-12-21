import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/features/finance/domain/finance_models.dart';

/// Satu titik harian untuk grafik tren 7 hari terakhir di Dashboard.
class DailyTrendPoint {
  const DailyTrendPoint({
    required this.date,
    required this.netSales,
    required this.expenses,
    required this.transactionCount,
  });

  final DateTime date;
  final int netSales;
  final int expenses;
  final int transactionCount;
}

/// Ringkasan produk terlaris berdasarkan kuantitas bersih terjual (`qty - refundedQty`).
class TopSellingProduct {
  const TopSellingProduct({
    required this.productId,
    required this.productName,
    required this.netUnitsSold,
    required this.netRevenue,
  });

  final String productId;
  final String productName;
  final int netUnitsSold;
  final int netRevenue;
}

/// Snapshot lengkap data riil Dashboard dari SQLite (PRD v1.1 §4.1).
class DashboardSnapshot {
  const DashboardSnapshot({
    required this.generatedAt,
    required this.todaySummary,
    required this.trend7Days,
    required this.topProducts,
    required this.lowStockProducts,
    required this.activeProductCount,
    required this.unpaidOrPartialSaleCount,
  });

  final DateTime generatedAt;
  final FinancialSummary todaySummary;
  final List<DailyTrendPoint> trend7Days;
  final List<TopSellingProduct> topProducts;
  final List<ProductRecord> lowStockProducts;
  final int activeProductCount;
  final int unpaidOrPartialSaleCount;

  bool get hasAnyTrendActivity =>
      trend7Days.any((p) => p.netSales > 0 || p.expenses > 0);
}
