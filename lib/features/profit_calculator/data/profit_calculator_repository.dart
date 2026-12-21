import 'dart:convert';

import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/core/utils/id_generator.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final profitCalculatorRepositoryProvider =
    Provider<ProfitCalculatorRepository>((ref) {
  return ProfitCalculatorRepository(ref.watch(appDatabaseProvider));
});

final savedProfitCalculationsProvider =
    StreamProvider<List<ProfitCalculationRecord>>((ref) {
  return ref.watch(financeDaoProvider).watchProfitCalculations();
});

/// Repository riwayat simulasi Kalkulator Laba (`profit_calculations`).
/// Terpisah total dari tabel transaksi aktual (`sales`/`expenses`).
class ProfitCalculatorRepository {
  ProfitCalculatorRepository(this._db);

  final AppDatabase _db;

  Future<String> saveSimulation({
    required String calculationType,
    required String title,
    required Map<String, Object?> input,
    required Map<String, Object?> result,
    String? notes,
  }) async {
    final id = IdGenerator.newId();
    await _db.financeDao.insertProfitCalculation(
      ProfitCalculationsCompanion.insert(
        id: id,
        calculationType: calculationType,
        title: title.trim().isEmpty ? 'Simulasi Laba' : title.trim(),
        inputJson: jsonEncode(input),
        resultJson: jsonEncode(result),
        notes: Value(
          notes == null || notes.trim().isEmpty ? null : notes.trim(),
        ),
        createdAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    return id;
  }

  Future<void> deleteSimulation(String id) async {
    await _db.financeDao.deleteProfitCalculation(id);
  }
}
