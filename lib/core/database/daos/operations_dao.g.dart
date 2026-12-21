// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'operations_dao.dart';

// ignore_for_file: type=lint
mixin _$OperationsDaoMixin on DatabaseAccessor<AppDatabase> {
  $CategoriesTable get categories => attachedDatabase.categories;
  $ProductsTable get products => attachedDatabase.products;
  $InventorySettingsTable get inventorySettings =>
      attachedDatabase.inventorySettings;
  $ProductVariantsTable get productVariants => attachedDatabase.productVariants;
  $StockMovementsTable get stockMovements => attachedDatabase.stockMovements;
  $BackupHistoryTable get backupHistory => attachedDatabase.backupHistory;
  $FeedbackDraftsTable get feedbackDrafts => attachedDatabase.feedbackDrafts;
  OperationsDaoManager get managers => OperationsDaoManager(this);
}

class OperationsDaoManager {
  final _$OperationsDaoMixin _db;
  OperationsDaoManager(this._db);
  $$CategoriesTableTableManager get categories =>
      $$CategoriesTableTableManager(_db.attachedDatabase, _db.categories);
  $$ProductsTableTableManager get products =>
      $$ProductsTableTableManager(_db.attachedDatabase, _db.products);
  $$InventorySettingsTableTableManager get inventorySettings =>
      $$InventorySettingsTableTableManager(
        _db.attachedDatabase,
        _db.inventorySettings,
      );
  $$ProductVariantsTableTableManager get productVariants =>
      $$ProductVariantsTableTableManager(
        _db.attachedDatabase,
        _db.productVariants,
      );
  $$StockMovementsTableTableManager get stockMovements =>
      $$StockMovementsTableTableManager(
        _db.attachedDatabase,
        _db.stockMovements,
      );
  $$BackupHistoryTableTableManager get backupHistory =>
      $$BackupHistoryTableTableManager(_db.attachedDatabase, _db.backupHistory);
  $$FeedbackDraftsTableTableManager get feedbackDrafts =>
      $$FeedbackDraftsTableTableManager(
        _db.attachedDatabase,
        _db.feedbackDrafts,
      );
}
