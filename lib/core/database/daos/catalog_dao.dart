import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/tables/catalog_tables.dart';
import 'package:drift/drift.dart';

part 'catalog_dao.g.dart';

/// Data Access Object untuk modul Kategori, Produk, Varian, dan Modifier.
@DriftAccessor(
  tables: [
    Categories,
    Products,
    ProductVariants,
    ModifierGroups,
    ModifierGroupItems,
    ProductModifiers,
  ],
)
class CatalogDao extends DatabaseAccessor<AppDatabase> with _$CatalogDaoMixin {
  CatalogDao(super.db);

  // ---- Categories ----

  Stream<List<CategoryRecord>> watchCategories({bool activeOnly = false}) {
    final query = select(categories)
      ..orderBy([
        (t) => OrderingTerm.asc(t.sortOrder),
        (t) => OrderingTerm.asc(t.name),
      ]);
    if (activeOnly) {
      query.where((t) => t.isActive.equals(true));
    }
    return query.watch();
  }

  Future<void> insertCategory(CategoriesCompanion companion) {
    return into(categories).insert(companion);
  }

  Future<bool> updateCategory(CategoriesCompanion companion) {
    return (update(categories)
          ..where((t) => t.id.equals(companion.id.value)))
        .write(companion)
        .then((rows) => rows > 0);
  }

  Future<int> deleteCategory(String categoryId) {
    return (delete(categories)..where((t) => t.id.equals(categoryId))).go();
  }

  // ---- Products ----

  Stream<List<ProductRecord>> watchProducts({
    String? searchQuery,
    String? categoryId,
    bool activeOnly = false,
    bool includeDeleted = false,
  }) {
    final query = select(products)
      ..orderBy([(t) => OrderingTerm.asc(t.name)]);

    query.where((t) {
      Expression<bool> predicate = const Constant(true);
      if (!includeDeleted) {
        predicate = predicate & t.deletedAt.isNull();
      }
      if (activeOnly) {
        predicate = predicate & t.isActive.equals(true);
      }
      if (categoryId != null && categoryId.isNotEmpty) {
        predicate = predicate & t.categoryId.equals(categoryId);
      }
      if (searchQuery != null && searchQuery.trim().isNotEmpty) {
        final pattern = '%${searchQuery.trim().toLowerCase()}%';
        predicate = predicate &
            (t.name.lower().like(pattern) |
                t.sku.lower().like(pattern) |
                t.description.lower().like(pattern));
      }
      return predicate;
    });

    return query.watch();
  }

  Future<ProductRecord?> getProductById(String id) {
    return (select(products)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<void> insertProduct(ProductsCompanion companion) {
    return into(products).insert(companion);
  }

  Future<int> updateProduct(String id, ProductsCompanion companion) {
    return (update(products)..where((t) => t.id.equals(id))).write(companion);
  }

  Future<int> softDeleteProduct(String id) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return (update(products)..where((t) => t.id.equals(id))).write(
      ProductsCompanion(
        isActive: const Value(false),
        deletedAt: Value(now),
        updatedAt: Value(now),
      ),
    );
  }

  // ---- Variants ----

  Stream<List<ProductVariantRecord>> watchVariantsForProduct(String productId) {
    return (select(productVariants)
          ..where((t) => t.productId.equals(productId))
          ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
        .watch();
  }

  Future<List<ProductVariantRecord>> getVariantsForProduct(String productId) {
    return (select(productVariants)
          ..where((t) => t.productId.equals(productId))
          ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
        .get();
  }

  Future<void> replaceVariantsForProduct(
    String productId,
    List<ProductVariantsCompanion> variants,
  ) {
    return transaction(() async {
      await (delete(productVariants)
            ..where((t) => t.productId.equals(productId)))
          .go();
      for (final variant in variants) {
        await into(productVariants).insert(variant);
      }
    });
  }

  // ---- Modifiers ----

  Stream<List<ModifierGroupRecord>> watchModifierGroups() {
    return (select(modifierGroups)
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .watch();
  }

  Future<List<ModifierGroupItemRecord>> getModifierItemsForGroup(
    String groupId,
  ) {
    return (select(modifierGroupItems)
          ..where((t) => t.modifierGroupId.equals(groupId))
          ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
        .get();
  }

  Future<void> saveModifierGroupWithItems({
    required ModifierGroupsCompanion group,
    required List<ModifierGroupItemsCompanion> items,
  }) {
    return transaction(() async {
      await into(modifierGroups).insertOnConflictUpdate(group);
      final groupId = group.id.value;
      await (delete(modifierGroupItems)
            ..where((t) => t.modifierGroupId.equals(groupId)))
          .go();
      for (final item in items) {
        await into(modifierGroupItems).insert(item);
      }
    });
  }

  Future<List<ModifierGroupRecord>> getModifierGroupsForProduct(
    String productId,
  ) async {
    final query = select(modifierGroups).join([
      innerJoin(
        productModifiers,
        productModifiers.modifierGroupId.equalsExp(modifierGroups.id),
      ),
    ])
      ..where(productModifiers.productId.equals(productId))
      ..orderBy([OrderingTerm.asc(productModifiers.sortOrder)]);

    final rows = await query.get();
    return rows.map((row) => row.readTable(modifierGroups)).toList();
  }

  Future<void> setProductModifierGroups(
    String productId,
    List<ProductModifiersCompanion> links,
  ) {
    return transaction(() async {
      await (delete(productModifiers)
            ..where((t) => t.productId.equals(productId)))
          .go();
      for (final link in links) {
        await into(productModifiers).insert(link);
      }
    });
  }
}
