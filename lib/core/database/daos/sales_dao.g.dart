// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sales_dao.dart';

// ignore_for_file: type=lint
mixin _$SalesDaoMixin on DatabaseAccessor<AppDatabase> {
  $PaymentMethodsTable get paymentMethods => attachedDatabase.paymentMethods;
  $SalesTable get sales => attachedDatabase.sales;
  $CategoriesTable get categories => attachedDatabase.categories;
  $ProductsTable get products => attachedDatabase.products;
  $ProductVariantsTable get productVariants => attachedDatabase.productVariants;
  $SaleItemsTable get saleItems => attachedDatabase.saleItems;
  $ModifierGroupsTable get modifierGroups => attachedDatabase.modifierGroups;
  $ModifierGroupItemsTable get modifierGroupItems =>
      attachedDatabase.modifierGroupItems;
  $SaleItemModifiersTable get saleItemModifiers =>
      attachedDatabase.saleItemModifiers;
  $PaymentsTable get payments => attachedDatabase.payments;
  $RefundsTable get refunds => attachedDatabase.refunds;
  $RefundItemsTable get refundItems => attachedDatabase.refundItems;
  SalesDaoManager get managers => SalesDaoManager(this);
}

class SalesDaoManager {
  final _$SalesDaoMixin _db;
  SalesDaoManager(this._db);
  $$PaymentMethodsTableTableManager get paymentMethods =>
      $$PaymentMethodsTableTableManager(
        _db.attachedDatabase,
        _db.paymentMethods,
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
  $$ModifierGroupsTableTableManager get modifierGroups =>
      $$ModifierGroupsTableTableManager(
        _db.attachedDatabase,
        _db.modifierGroups,
      );
  $$ModifierGroupItemsTableTableManager get modifierGroupItems =>
      $$ModifierGroupItemsTableTableManager(
        _db.attachedDatabase,
        _db.modifierGroupItems,
      );
  $$SaleItemModifiersTableTableManager get saleItemModifiers =>
      $$SaleItemModifiersTableTableManager(
        _db.attachedDatabase,
        _db.saleItemModifiers,
      );
  $$PaymentsTableTableManager get payments =>
      $$PaymentsTableTableManager(_db.attachedDatabase, _db.payments);
  $$RefundsTableTableManager get refunds =>
      $$RefundsTableTableManager(_db.attachedDatabase, _db.refunds);
  $$RefundItemsTableTableManager get refundItems =>
      $$RefundItemsTableTableManager(_db.attachedDatabase, _db.refundItems);
}
