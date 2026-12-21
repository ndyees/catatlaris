import 'package:drift/drift.dart';

/// Tabel `expense_categories` — kategori pengeluaran operasional UMKM (PRD §4.4.1).
@DataClassName('ExpenseCategoryRecord')
class ExpenseCategories extends Table {
  @override
  String get tableName => 'expense_categories';

  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get iconName => text().nullable()();
  BoolColumn get isSystem => boolean().withDefault(const Constant(false))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Tabel `expenses` — pencatatan pengeluaran usaha (memengaruhi estimasi laba bersih).
@DataClassName('ExpenseRecord')
@TableIndex(name: 'idx_expenses_expense_date', columns: {#expenseDate})
@TableIndex(name: 'idx_expenses_category', columns: {#expenseCategoryId})
class Expenses extends Table {
  @override
  String get tableName => 'expenses';

  TextColumn get id => text()();
  TextColumn get expenseCategoryId =>
      text().references(ExpenseCategories, #id, onDelete: KeyAction.restrict)();
  TextColumn get title => text()();
  IntColumn get amount => integer()();
  IntColumn get expenseDate => integer()();
  TextColumn get paymentMethod => text().withDefault(const Constant('Tunai'))();
  TextColumn get notes => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => const [
        'CHECK (amount > 0)',
      ];
}

/// Tabel `other_incomes` — pemasukan lain di luar transaksi penjualan POS (PRD §4.4.1).
@DataClassName('OtherIncomeRecord')
@TableIndex(name: 'idx_other_incomes_date', columns: {#incomeDate})
class OtherIncomes extends Table {
  @override
  String get tableName => 'other_incomes';

  TextColumn get id => text()();
  TextColumn get title => text()();
  IntColumn get amount => integer()();
  IntColumn get incomeDate => integer()();
  TextColumn get paymentMethod => text().withDefault(const Constant('Tunai'))();
  TextColumn get notes => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => const [
        'CHECK (amount > 0)',
      ];
}

/// Tabel `profit_calculations` — riwayat simulasi Kalkulator Laba (terpisah dari laporan aktual).
@DataClassName('ProfitCalculationRecord')
@TableIndex(name: 'idx_profit_calc_created', columns: {#createdAt})
class ProfitCalculations extends Table {
  @override
  String get tableName => 'profit_calculations';

  TextColumn get id => text()();
  TextColumn get calculationType =>
      text()(); // product_profit, margin, selling_price, daily_estimate, bep, simulation
  TextColumn get title => text()();
  TextColumn get inputJson => text()();
  TextColumn get resultJson => text()();
  TextColumn get notes => text().nullable()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
