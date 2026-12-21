import 'package:catat_laris/core/errors/app_exception.dart';

/// Hasil kalkulasi laba & margin per produk (PRD §4.5).
class ProductProfitResult {
  const ProductProfitResult({
    required this.sellingPrice,
    required this.costPrice,
    required this.profitPerUnit,
    required this.marginPercent,
    required this.markupPercent,
  });

  final int sellingPrice;
  final int costPrice;
  final int profitPerUnit;
  final double? marginPercent;
  final double? markupPercent;
}

/// Hasil kalkulasi rekomendasi harga jual dari target margin (%).
class TargetSellingPriceResult {
  const TargetSellingPriceResult({
    required this.costPrice,
    required this.targetMarginPercent,
    required this.recommendedSellingPrice,
    required this.profitPerUnit,
  });

  final int costPrice;
  final double targetMarginPercent;
  final int recommendedSellingPrice;
  final int profitPerUnit;
}

/// Hasil estimasi keuntungan harian/bulanan & Break-Even Point (BEP).
class DailyAndBepResult {
  const DailyAndBepResult({
    required this.sellingPrice,
    required this.variableCostPerUnit,
    required this.fixedCost,
    required this.estimatedDailyQty,
    required this.dailyOperatingCost,
    required this.contributionMarginPerUnit,
    required this.dailyRevenue,
    required this.dailyGrossProfit,
    required this.dailyNetProfit,
    required this.monthlyNetProfit,
    required this.isBepAchievable,
    required this.bepUnitsExact,
    required this.bepUnitsRoundedUp,
    required this.bepRevenue,
  });

  final int sellingPrice;
  final int variableCostPerUnit;
  final int fixedCost;
  final int estimatedDailyQty;
  final int dailyOperatingCost;
  final int contributionMarginPerUnit;
  final int dailyRevenue;
  final int dailyGrossProfit;
  final int dailyNetProfit;
  final int monthlyNetProfit;
  final bool isBepAchievable;
  final double? bepUnitsExact;
  final int? bepUnitsRoundedUp;
  final int? bepRevenue;
}

/// Hasil simulasi perbandingan skenario perubahan harga jual & biaya modal.
class PriceCostSimulationResult {
  const PriceCostSimulationResult({
    required this.current,
    required this.simulated,
    required this.dailyQty,
    required this.profitDeltaPerUnit,
    required this.dailyProfitDelta,
    required this.monthlyProfitDelta,
  });

  final ProductProfitResult current;
  final ProductProfitResult simulated;
  final int dailyQty;
  final int profitDeltaPerUnit;
  final int dailyProfitDelta;
  final int monthlyProfitDelta;
}

/// Mesin kalkulasi murni Kalkulator Laba (simulasi, terpisah dari laporan aktual — PRD §4.5).
abstract final class ProfitCalculatorEngine {
  static ProductProfitResult calculateProductProfit({
    required int sellingPrice,
    required int costPrice,
  }) {
    if (sellingPrice < 0 || costPrice < 0) {
      throw const ValidationException(
        'Harga jual dan harga modal tidak boleh bernilai negatif.',
      );
    }
    final profit = sellingPrice - costPrice;
    final double? margin =
        sellingPrice > 0 ? (profit / sellingPrice) * 100.0 : null;
    final double? markup =
        costPrice > 0 ? (profit / costPrice) * 100.0 : null;

    return ProductProfitResult(
      sellingPrice: sellingPrice,
      costPrice: costPrice,
      profitPerUnit: profit,
      marginPercent: margin,
      markupPercent: markup,
    );
  }

  static TargetSellingPriceResult calculateSellingPriceFromMargin({
    required int costPrice,
    required double targetMarginPercent,
  }) {
    if (costPrice < 0) {
      throw const ValidationException('Harga modal tidak boleh negatif.');
    }
    if (targetMarginPercent < 0 || targetMarginPercent >= 100) {
      throw const ValidationException(
        'Target margin harus berada di antara 0% hingga kurang dari 100%.',
      );
    }
    final divisor = 1.0 - (targetMarginPercent / 100.0);
    final recommended = (costPrice / divisor).ceil();
    return TargetSellingPriceResult(
      costPrice: costPrice,
      targetMarginPercent: targetMarginPercent,
      recommendedSellingPrice: recommended,
      profitPerUnit: recommended - costPrice,
    );
  }

  static DailyAndBepResult calculateDailyAndBep({
    required int sellingPrice,
    required int variableCostPerUnit,
    required int fixedCost,
    int estimatedDailyQty = 0,
    int dailyOperatingCost = 0,
  }) {
    if (sellingPrice < 0 ||
        variableCostPerUnit < 0 ||
        fixedCost < 0 ||
        estimatedDailyQty < 0 ||
        dailyOperatingCost < 0) {
      throw const ValidationException(
        'Seluruh nilai input simulasi tidak boleh negatif.',
      );
    }

    final contribution = sellingPrice - variableCostPerUnit;
    final dailyRevenue = sellingPrice * estimatedDailyQty;
    final dailyGrossProfit = contribution * estimatedDailyQty;
    final dailyNetProfit = dailyGrossProfit - dailyOperatingCost;
    final monthlyNetProfit = dailyNetProfit * 30;

    final achievable = contribution > 0;
    final double? bepExact =
        achievable ? fixedCost / contribution : null;
    final int? bepCeil = bepExact?.ceil();
    final int? bepRevenue =
        achievable ? (bepExact! * sellingPrice).ceil() : null;

    return DailyAndBepResult(
      sellingPrice: sellingPrice,
      variableCostPerUnit: variableCostPerUnit,
      fixedCost: fixedCost,
      estimatedDailyQty: estimatedDailyQty,
      dailyOperatingCost: dailyOperatingCost,
      contributionMarginPerUnit: contribution,
      dailyRevenue: dailyRevenue,
      dailyGrossProfit: dailyGrossProfit,
      dailyNetProfit: dailyNetProfit,
      monthlyNetProfit: monthlyNetProfit,
      isBepAchievable: achievable,
      bepUnitsExact: bepExact,
      bepUnitsRoundedUp: bepCeil,
      bepRevenue: bepRevenue,
    );
  }

  static PriceCostSimulationResult simulateScenario({
    required int currentSellingPrice,
    required int currentCostPrice,
    required int newSellingPrice,
    required int newCostPrice,
    required int dailyQty,
  }) {
    if (dailyQty < 0) {
      throw const ValidationException('Estimasi qty harian tidak boleh negatif.');
    }
    final current = calculateProductProfit(
      sellingPrice: currentSellingPrice,
      costPrice: currentCostPrice,
    );
    final simulated = calculateProductProfit(
      sellingPrice: newSellingPrice,
      costPrice: newCostPrice,
    );
    final deltaUnit = simulated.profitPerUnit - current.profitPerUnit;
    final deltaDaily = deltaUnit * dailyQty;

    return PriceCostSimulationResult(
      current: current,
      simulated: simulated,
      dailyQty: dailyQty,
      profitDeltaPerUnit: deltaUnit,
      dailyProfitDelta: deltaDaily,
      monthlyProfitDelta: deltaDaily * 30,
    );
  }
}
