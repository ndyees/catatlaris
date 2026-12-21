import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/tables/finance_tables.dart';
import 'package:catat_laris/core/database/tables/sales_tables.dart';
import 'package:drift/drift.dart';

part 'finance_dao.g.dart';

/// Data Access Object untuk Pembukuan Sederhana, Pengeluaran, Pemasukan Lain, dan Simulasi Laba.
@DriftAccessor(
  tables: [
    ExpenseCategories,
    Expenses,
    OtherIncomes,
    ProfitCalculations,
    Sales,
    SaleItems,
    Payments,
    Refunds,
    RefundItems,
  ],
)
class FinanceDao extends DatabaseAccessor<AppDatabase> with _$FinanceDaoMixin {
  FinanceDao(super.db);

  // ---- Expense Categories ----

  Stream<List<ExpenseCategoryRecord>> watchExpenseCategories({
    bool activeOnly = true,
  }) {
    final query = select(expenseCategories)
      ..orderBy([
        (t) => OrderingTerm.asc(t.sortOrder),
        (t) => OrderingTerm.asc(t.name),
      ]);
    if (activeOnly) {
      query.where((t) => t.isActive.equals(true));
    }
    return query.watch();
  }

  Future<List<ExpenseCategoryRecord>> getExpenseCategories({
    bool activeOnly = true,
  }) {
    final query = select(expenseCategories)
      ..orderBy([
        (t) => OrderingTerm.asc(t.sortOrder),
        (t) => OrderingTerm.asc(t.name),
      ]);
    if (activeOnly) {
      query.where((t) => t.isActive.equals(true));
    }
    return query.get();
  }

  Future<void> insertExpenseCategory(ExpenseCategoriesCompanion companion) {
    return into(expenseCategories).insert(companion);
  }

  // ---- Expenses ----

  Stream<List<ExpenseRecord>> watchExpensesInRange({
    required int startMs,
    required int endMs,
    String? categoryId,
  }) {
    final query = select(expenses)
      ..where((t) {
        var predicate = t.expenseDate.isBetweenValues(startMs, endMs);
        if (categoryId != null && categoryId.isNotEmpty) {
          predicate = predicate & t.expenseCategoryId.equals(categoryId);
        }
        return predicate;
      })
      ..orderBy([(t) => OrderingTerm.desc(t.expenseDate)]);
    return query.watch();
  }

  Future<void> insertExpense(ExpensesCompanion companion) {
    return into(expenses).insert(companion);
  }

  Future<int> updateExpense(String id, ExpensesCompanion companion) {
    return (update(expenses)..where((t) => t.id.equals(id))).write(companion);
  }

  Future<int> deleteExpense(String id) {
    return (delete(expenses)..where((t) => t.id.equals(id))).go();
  }

  // ---- Other Incomes (PRD §4.4.1) ----

  Stream<List<OtherIncomeRecord>> watchOtherIncomesInRange({
    required int startMs,
    required int endMs,
  }) {
    return (select(otherIncomes)
          ..where((t) => t.incomeDate.isBetweenValues(startMs, endMs))
          ..orderBy([(t) => OrderingTerm.desc(t.incomeDate)]))
        .watch();
  }

  Future<void> insertOtherIncome(OtherIncomesCompanion companion) {
    return into(otherIncomes).insert(companion);
  }

  Future<int> deleteOtherIncome(String id) {
    return (delete(otherIncomes)..where((t) => t.id.equals(id))).go();
  }

  // ---- Profit Calculations (Simulasi terpisah dari laporan aktual) ----

  Stream<List<ProfitCalculationRecord>> watchProfitCalculations() {
    return (select(profitCalculations)
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch();
  }

  Future<void> insertProfitCalculation(ProfitCalculationsCompanion companion) {
    return into(profitCalculations).insert(companion);
  }

  Future<int> deleteProfitCalculation(String id) {
    return (delete(profitCalculations)..where((t) => t.id.equals(id))).go();
  }

  // ---- Period Queries untuk Laporan Keuangan & Dashboard ----

  Future<List<SaleRecord>> getSalesInRange(int startMs, int endMs) {
    return (select(sales)
          ..where((t) => t.saleDate.isBetweenValues(startMs, endMs))
          ..orderBy([(t) => OrderingTerm.desc(t.saleDate)]))
        .get();
  }

  Future<List<SaleItemRecord>> getSaleItemsInRange(
    int startMs,
    int endMs,
  ) async {
    final query = select(saleItems).join([
      innerJoin(sales, sales.id.equalsExp(saleItems.saleId)),
    ])
      ..where(sales.saleDate.isBetweenValues(startMs, endMs));
    final rows = await query.get();
    return rows.map((row) => row.readTable(saleItems)).toList();
  }

  Future<List<PaymentRecord>> getPaymentsInRange(int startMs, int endMs) {
    return (select(payments)
          ..where((t) => t.paymentDate.isBetweenValues(startMs, endMs))
          ..orderBy([(t) => OrderingTerm.desc(t.paymentDate)]))
        .get();
  }

  Future<List<RefundRecord>> getRefundsInRange(int startMs, int endMs) {
    return (select(refunds)
          ..where((t) => t.refundDate.isBetweenValues(startMs, endMs))
          ..orderBy([(t) => OrderingTerm.desc(t.refundDate)]))
        .get();
  }

  Future<List<RefundItemRecord>> getRefundItemsInRange(
    int startMs,
    int endMs,
  ) async {
    final query = select(refundItems).join([
      innerJoin(refunds, refunds.id.equalsExp(refundItems.refundId)),
    ])
      ..where(refunds.refundDate.isBetweenValues(startMs, endMs));
    final rows = await query.get();
    return rows.map((row) => row.readTable(refundItems)).toList();
  }

  Future<List<ExpenseRecord>> getExpensesInRange(int startMs, int endMs) {
    return (select(expenses)
          ..where((t) => t.expenseDate.isBetweenValues(startMs, endMs))
          ..orderBy([(t) => OrderingTerm.desc(t.expenseDate)]))
        .get();
  }

  Future<List<OtherIncomeRecord>> getOtherIncomesInRange(
    int startMs,
    int endMs,
  ) {
    return (select(otherIncomes)
          ..where((t) => t.incomeDate.isBetweenValues(startMs, endMs))
          ..orderBy([(t) => OrderingTerm.desc(t.incomeDate)]))
        .get();
  }

  Future<int> getTotalOutstandingReceivables() async {
    final sumExp = sales.remainingBalance.sum();
    final query = selectOnly(sales)
      ..addColumns([sumExp])
      ..where(sales.remainingBalance.isBiggerThanValue(0));
    final row = await query.getSingle();
    return row.read(sumExp) ?? 0;
  }
}
