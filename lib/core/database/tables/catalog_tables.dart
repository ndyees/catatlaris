import 'package:drift/drift.dart';

/// Tabel `categories` — kategori produk kuliner.
@DataClassName('CategoryRecord')
class Categories extends Table {
  @override
  String get tableName => 'categories';

  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get description => text().nullable()();
  TextColumn get colorHex => text().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Tabel `products` — master produk UMKM kuliner.
/// Harga modal (`costPrice`) bersifat opsional dan wajib disimpan sebagai `NULL` jika belum diisi (PRD §4.3.1).
@DataClassName('ProductRecord')
@TableIndex(
  name: 'idx_products_category_active',
  columns: {#categoryId, #isActive},
)
@TableIndex(name: 'idx_products_name', columns: {#name})
class Products extends Table {
  @override
  String get tableName => 'products';

  TextColumn get id => text()();
  TextColumn get categoryId => text()
      .nullable()
      .references(Categories, #id, onDelete: KeyAction.setNull)();
  TextColumn get sku => text().nullable()();
  TextColumn get name => text()();
  TextColumn get description => text().nullable()();
  TextColumn get imagePath => text().nullable()();
  IntColumn get sellingPrice => integer()();
  IntColumn get costPrice => integer().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  BoolColumn get trackStock => boolean().withDefault(const Constant(false))();
  IntColumn get currentStock => integer().withDefault(const Constant(0))();
  IntColumn get minStock => integer().withDefault(const Constant(0))();
  TextColumn get unit => text().withDefault(const Constant('pcs'))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => const [
        'CHECK (selling_price >= 0)',
        'CHECK (cost_price IS NULL OR cost_price >= 0)',
      ];
}

/// Tabel `product_variants` — varian produk (ukuran, level pedas, porsi).
@DataClassName('ProductVariantRecord')
@TableIndex(name: 'idx_product_variants_product', columns: {#productId})
class ProductVariants extends Table {
  @override
  String get tableName => 'product_variants';

  TextColumn get id => text()();
  TextColumn get productId =>
      text().references(Products, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text()();
  TextColumn get sku => text().nullable()();
  IntColumn get sellingPrice => integer()();
  IntColumn get costPrice => integer().nullable()();
  IntColumn get stockQty => integer().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => const [
        'CHECK (selling_price >= 0)',
        'CHECK (cost_price IS NULL OR cost_price >= 0)',
      ];
}

/// Tabel `modifier_groups` — grup tambahan produk (Topping, Level Gula, Ekstra).
@DataClassName('ModifierGroupRecord')
class ModifierGroups extends Table {
  @override
  String get tableName => 'modifier_groups';

  TextColumn get id => text()();
  TextColumn get name => text()();
  BoolColumn get isRequired => boolean().withDefault(const Constant(false))();
  IntColumn get minSelection => integer().withDefault(const Constant(0))();
  IntColumn get maxSelection => integer().withDefault(const Constant(1))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Tabel `modifier_group_items` — pilihan item di dalam grup modifier.
@DataClassName('ModifierGroupItemRecord')
@TableIndex(name: 'idx_modifier_items_group', columns: {#modifierGroupId})
class ModifierGroupItems extends Table {
  @override
  String get tableName => 'modifier_group_items';

  TextColumn get id => text()();
  TextColumn get modifierGroupId =>
      text().references(ModifierGroups, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text()();
  IntColumn get priceDelta => integer().withDefault(const Constant(0))();
  IntColumn get costDelta => integer().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Tabel `product_modifiers` — relasi many-to-many antara produk dan grup modifier.
@DataClassName('ProductModifierRecord')
class ProductModifiers extends Table {
  @override
  String get tableName => 'product_modifiers';

  TextColumn get id => text()();
  TextColumn get productId =>
      text().references(Products, #id, onDelete: KeyAction.cascade)();
  TextColumn get modifierGroupId =>
      text().references(ModifierGroups, #id, onDelete: KeyAction.cascade)();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
        {productId, modifierGroupId},
      ];
}
