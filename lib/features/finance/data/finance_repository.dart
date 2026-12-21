import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/core/utils/date_formatter.dart';
import 'package:catat_laris/core/utils/id_generator.dart';
import 'package:catat_laris/features/finance/domain/finance_models.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final financeRepositoryProvider = Provider<FinanceRepository>((ref) {
  return FinanceRepository(ref.watch(appDatabaseProvider));
});

/// Repository pembukuan sederhana, pengeluaran operasional, dan pemasukan lain (PRD §4.4).
class FinanceRepository {
  FinanceRepository(this._db);

  final AppDatabase _db;

  /// Menghitung ringkasan keuangan lengkap untuk rentang tanggal lokal `[start, end]`.
  Future<FinancialSummary> getFinancialSummary({
    required DateTime start,
    required DateTime end,
  }) async {
    final startBoundary = DateFormatter.startOfDay(start);
    final endBoundary = DateFormatter.endOfDay(end);
    final startMs = startBoundary.millisecondsSinceEpoch;
    final endMs = endBoundary.millisecondsSinceEpoch;

    final dao = _db.financeDao;
    final sales = await dao.getSalesInRange(startMs, endMs);
    final saleItems = await dao.getSaleItemsInRange(startMs, endMs);
    final payments = await dao.getPaymentsInRange(startMs, endMs);
    final refunds = await dao.getRefundsInRange(startMs, endMs);
    final refundItems = await dao.getRefundItemsInRange(startMs, endMs);
    final expenses = await dao.getExpensesInRange(startMs, endMs);
    final otherIncomes = await dao.getOtherIncomesInRange(startMs, endMs);
    final receivables = await dao.getTotalOutstandingReceivables();
    final categories = await dao.watchExpenseCategories(activeOnly: false).first;
    final catNames = {for (final c in categories) c.id: c.name};

    return FinanceCalculator.calculate(
      startDate: startBoundary,
      endDate: endBoundary,
      sales: sales,
      saleItems: saleItems,
      payments: payments,
      refunds: refunds,
      refundItems: refundItems,
      expenses: expenses,
      otherIncomes: otherIncomes,
      expenseCategoryNames: catNames,
      outstandingReceivables: receivables,
    );
  }

  // ---- Pengeluaran Operasional (PRD §4.4.3) ----

  Future<String> saveExpense({
    String? id,
    required String expenseCategoryId,
    required String title,
    required int amount,
    required DateTime expenseDate,
    String paymentMethod = 'Tunai',
    String? notes,
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) {
      throw const ValidationException('Judul pengeluaran wajib diisi.');
    }
    if (amount <= 0) {
      throw const ValidationException('Nominal pengeluaran harus lebih dari Rp 0.');
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final dateMs = expenseDate.millisecondsSinceEpoch;
    final cleanNotes =
        (notes == null || notes.trim().isEmpty) ? null : notes.trim();

    if (id == null) {
      final newId = IdGenerator.newId();
      await _db.financeDao.insertExpense(
        ExpensesCompanion.insert(
          id: newId,
          expenseCategoryId: expenseCategoryId,
          title: cleanTitle,
          amount: amount,
          expenseDate: dateMs,
          paymentMethod: Value(paymentMethod),
          notes: Value(cleanNotes),
          createdAt: now,
          updatedAt: now,
        ),
      );
      return newId;
    }

    await _db.financeDao.updateExpense(
      id,
      ExpensesCompanion(
        expenseCategoryId: Value(expenseCategoryId),
        title: Value(cleanTitle),
        amount: Value(amount),
        expenseDate: Value(dateMs),
        paymentMethod: Value(paymentMethod),
        notes: Value(cleanNotes),
        updatedAt: Value(now),
      ),
    );
    return id;
  }

  Future<void> deleteExpense(String id) async {
    await _db.financeDao.deleteExpense(id);
  }

  Future<String> addExpenseCategory(String name) async {
    final clean = name.trim();
    if (clean.isEmpty) {
      throw const ValidationException('Nama kategori pengeluaran wajib diisi.');
    }
    final id = IdGenerator.newId();
    await _db.financeDao.insertExpenseCategory(
      ExpenseCategoriesCompanion.insert(
        id: id,
        name: clean,
        sortOrder: const Value(50),
        createdAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    return id;
  }

  // ---- Pemasukan Lain (PRD §4.4.1) ----

  Future<String> saveOtherIncome({
    required String title,
    required int amount,
    required DateTime incomeDate,
    String paymentMethod = 'Tunai',
    String? notes,
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) {
      throw const ValidationException('Judul pemasukan wajib diisi.');
    }
    if (amount <= 0) {
      throw const ValidationException('Nominal pemasukan harus lebih dari Rp 0.');
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final id = IdGenerator.newId();
    await _db.financeDao.insertOtherIncome(
      OtherIncomesCompanion.insert(
        id: id,
        title: cleanTitle,
        amount: amount,
        incomeDate: incomeDate.millisecondsSinceEpoch,
        paymentMethod: Value(paymentMethod),
        notes: Value(
          notes == null || notes.trim().isEmpty ? null : notes.trim(),
        ),
        createdAt: now,
        updatedAt: now,
      ),
    );
    return id;
  }

  Future<void> deleteOtherIncome(String id) async {
    await _db.financeDao.deleteOtherIncome(id);
  }
}
