// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'catalog_dao.dart';

// ignore_for_file: type=lint
mixin _$CatalogDaoMixin on DatabaseAccessor<AppDatabase> {
  $CategoriesTable get categories => attachedDatabase.categories;
  $ProductsTable get products => attachedDatabase.products;
  $ProductVariantsTable get productVariants => attachedDatabase.productVariants;
  $ModifierGroupsTable get modifierGroups => attachedDatabase.modifierGroups;
  $ModifierGroupItemsTable get modifierGroupItems =>
      attachedDatabase.modifierGroupItems;
  $ProductModifiersTable get productModifiers =>
      attachedDatabase.productModifiers;
  CatalogDaoManager get managers => CatalogDaoManager(this);
}

class CatalogDaoManager {
  final _$CatalogDaoMixin _db;
  CatalogDaoManager(this._db);
  $$CategoriesTableTableManager get categories =>
      $$CategoriesTableTableManager(_db.attachedDatabase, _db.categories);
  $$ProductsTableTableManager get products =>
      $$ProductsTableTableManager(_db.attachedDatabase, _db.products);
  $$ProductVariantsTableTableManager get productVariants =>
      $$ProductVariantsTableTableManager(
        _db.attachedDatabase,
        _db.productVariants,
      );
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
  $$ProductModifiersTableTableManager get productModifiers =>
      $$ProductModifiersTableTableManager(
        _db.attachedDatabase,
        _db.productModifiers,
      );
}
