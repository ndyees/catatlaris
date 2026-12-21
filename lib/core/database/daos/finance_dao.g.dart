// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'finance_dao.dart';

// ignore_for_file: type=lint
mixin _$FinanceDaoMixin on DatabaseAccessor<AppDatabase> {
  $ExpenseCategoriesTable get expenseCategories =>
      attachedDatabase.expenseCategories;
  $ExpensesTable get expenses => attachedDatabase.expenses;
  $OtherIncomesTable get otherIncomes => attachedDatabase.otherIncomes;
  $ProfitCalculationsTable get profitCalculations =>
      attachedDatabase.profitCalculations;
  $SalesTable get sales => attachedDatabase.sales;
  $CategoriesTable get categories => attachedDatabase.categories;
  $ProductsTable get products => attachedDatabase.products;
  $ProductVariantsTable get productVariants => attachedDatabase.productVariants;
  $SaleItemsTable get saleItems => attachedDatabase.saleItems;
  $PaymentMethodsTable get paymentMethods => attachedDatabase.paymentMethods;
  $PaymentsTable get payments => attachedDatabase.payments;
  $RefundsTable get refunds => attachedDatabase.refunds;
  $RefundItemsTable get refundItems => attachedDatabase.refundItems;
  FinanceDaoManager get managers => FinanceDaoManager(this);
}

class FinanceDaoManager {
  final _$FinanceDaoMixin _db;
  FinanceDaoManager(this._db);
  $$ExpenseCategoriesTableTableManager get expenseCategories =>
      $$ExpenseCategoriesTableTableManager(
        _db.attachedDatabase,
        _db.expenseCategories,
      );
  $$ExpensesTableTableManager get expenses =>
      $$ExpensesTableTableManager(_db.attachedDatabase, _db.expenses);
  $$OtherIncomesTableTableManager get otherIncomes =>
      $$OtherIncomesTableTableManager(_db.attachedDatabase, _db.otherIncomes);
  $$ProfitCalculationsTableTableManager get profitCalculations =>
      $$ProfitCalculationsTableTableManager(
        _db.attachedDatabase,
        _db.profitCalculations,
      );
  $$SalesTableTableManager get sales =>
      $$SalesTableTableManager(_db.attachedDatabase, _db.sales);
  $$CategoriesTableTableManager get categories =>
      $$CategoriesTableTableManager(_db.attachedDatabase, _db.categories);
  $$ProductsTableTableManager get products =>
      $$ProductsTableTableManager(_db.attachedDatabase, _db.products);
  $$ProductVariantsTableTableManager get productVariants =>
      $$ProductVariantsTableTableManager(
        _db.attachedDatabase,
        _db.productVariants,
      );
  $$SaleItemsTableTableManager get saleItems =>
      $$SaleItemsTableTableManager(_db.attachedDatabase, _db.saleItems);
  $$PaymentMethodsTableTableManager get paymentMethods =>
      $$PaymentMethodsTableTableManager(
        _db.attachedDatabase,
        _db.paymentMethods,
      );
  $$PaymentsTableTableManager get payments =>
      $$PaymentsTableTableManager(_db.attachedDatabase, _db.payments);
  $$RefundsTableTableManager get refunds =>
      $$RefundsTableTableManager(_db.attachedDatabase, _db.refunds);
  $$RefundItemsTableTableManager get refundItems =>
      $$RefundItemsTableTableManager(_db.attachedDatabase, _db.refundItems);
}
