import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/core/utils/id_generator.dart';
import 'package:catat_laris/features/products/domain/product_models.dart';
import 'package:drift/drift.dart';

/// Repository domain Manajemen Produk, Kategori, Varian, dan Modifier.
///
/// Menegakkan aturan PRD §4.3:
/// - Produk valid hanya dengan nama & harga jual (`costPrice` boleh `NULL`).
/// - Perubahan harga produk tidak memengaruhi snapshot transaksi historis.
/// - Penghapusan produk memakai soft-delete (`deletedAt`).
class ProductRepository {
  ProductRepository(this._db);

  final AppDatabase _db;

  // ---- Categories ----

  Stream<List<CategoryRecord>> watchCategories({bool activeOnly = false}) {
    return _db.catalogDao.watchCategories(activeOnly: activeOnly);
  }

  Future<String> saveCategory({
    String? id,
    required String name,
    String? description,
    String? colorHex,
    int sortOrder = 0,
    bool isActive = true,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const ValidationException('Nama kategori wajib diisi.');
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final cleanDesc =
        (description == null || description.trim().isEmpty) ? null : description.trim();

    if (id == null) {
      final newId = IdGenerator.newId();
      await _db.catalogDao.insertCategory(
        CategoriesCompanion.insert(
          id: newId,
          name: trimmed,
          description: Value(cleanDesc),
          colorHex: Value(colorHex),
          sortOrder: Value(sortOrder),
          isActive: Value(isActive),
          createdAt: now,
          updatedAt: now,
        ),
      );
      return newId;
    }

    await _db.catalogDao.updateCategory(
      CategoriesCompanion(
        id: Value(id),
        name: Value(trimmed),
        description: Value(cleanDesc),
        colorHex: Value(colorHex),
        sortOrder: Value(sortOrder),
        isActive: Value(isActive),
        updatedAt: Value(now),
      ),
    );
    return id;
  }

  Future<void> toggleCategoryActive(String id, bool isActive) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await _db.catalogDao.updateCategory(
      CategoriesCompanion(
        id: Value(id),
        isActive: Value(isActive),
        updatedAt: Value(now),
      ),
    );
  }

  Future<void> deleteCategory(String id) async {
    await _db.catalogDao.deleteCategory(id);
  }

  // ---- Products ----

  Stream<List<ProductRecord>> watchProducts({
    String? searchQuery,
    String? categoryId,
    bool activeOnly = false,
  }) {
    return _db.catalogDao.watchProducts(
      searchQuery: searchQuery,
      categoryId: categoryId,
      activeOnly: activeOnly,
    );
  }

  Future<ProductDetails?> getProductDetails(String productId) async {
    final product = await _db.catalogDao.getProductById(productId);
    if (product == null) return null;
    final variants = await _db.catalogDao.getVariantsForProduct(productId);
    final groups = await _db.catalogDao.getModifierGroupsForProduct(productId);
    return ProductDetails(
      product: product,
      variants: variants,
      modifierGroupIds: groups.map((g) => g.id).toList(),
    );
  }

  /// Menyimpan produk baru atau memperbarui produk beserta varian & modifier secara atomik.
  Future<String> saveProduct(ProductDraft draft) async {
    final trimmedName = draft.name.trim();
    if (trimmedName.isEmpty) {
      throw const ValidationException('Nama produk wajib diisi.');
    }
    if (draft.sellingPrice < 0) {
      throw const ValidationException('Harga jual tidak boleh negatif.');
    }
    if (draft.costPrice != null && draft.costPrice! < 0) {
      throw const ValidationException('Harga modal tidak boleh negatif.');
    }
    if (draft.minStock < 0) {
      throw const ValidationException('Stok minimum tidak boleh negatif.');
    }
    if (draft.id == null && draft.initialStock < 0) {
      throw const ValidationException('Stok awal tidak boleh negatif.');
    }

    for (final v in draft.variants) {
      if (v.name.trim().isEmpty) {
        throw const ValidationException('Nama varian tidak boleh kosong.');
      }
      if (v.sellingPrice < 0) {
        throw const ValidationException(
          'Harga jual varian tidak boleh negatif.',
        );
      }
      if (v.costPrice != null && v.costPrice! < 0) {
        throw const ValidationException(
          'Harga modal varian tidak boleh negatif.',
        );
      }
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final cleanSku =
        (draft.sku == null || draft.sku!.trim().isEmpty) ? null : draft.sku!.trim();
    final cleanDesc = (draft.description == null || draft.description!.trim().isEmpty)
        ? null
        : draft.description!.trim();
    final cleanUnit = draft.unit.trim().isEmpty ? 'pcs' : draft.unit.trim();

    return _db.transaction(() async {
      final isNew = draft.id == null;
      final productId = draft.id ?? IdGenerator.newId();

      if (isNew) {
        await _db.catalogDao.insertProduct(
          ProductsCompanion.insert(
            id: productId,
            categoryId: Value(draft.categoryId),
            sku: Value(cleanSku),
            name: trimmedName,
            description: Value(cleanDesc),
            imagePath: Value(draft.imagePath),
            sellingPrice: draft.sellingPrice,
            costPrice: Value(draft.costPrice),
            isActive: Value(draft.isActive),
            trackStock: Value(draft.trackStock),
            currentStock: Value(draft.trackStock ? draft.initialStock : 0),
            minStock: Value(draft.minStock),
            unit: Value(cleanUnit),
            createdAt: now,
            updatedAt: now,
          ),
        );

        // Catat stock movement awal bila pelacakan stok aktif dan stok awal > 0
        if (draft.trackStock && draft.initialStock > 0) {
          await _db.into(_db.stockMovements).insert(
                StockMovementsCompanion.insert(
                  id: IdGenerator.newId(),
                  productId: productId,
                  movementType: 'initial',
                  quantityChange: draft.initialStock,
                  previousStock: 0,
                  newStock: draft.initialStock,
                  referenceType: const Value('manual'),
                  notes: const Value('Stok awal saat produk dibuat'),
                  createdAt: now,
                ),
              );
        }
      } else {
        await _db.catalogDao.updateProduct(
          productId,
          ProductsCompanion(
            categoryId: Value(draft.categoryId),
            sku: Value(cleanSku),
            name: Value(trimmedName),
            description: Value(cleanDesc),
            imagePath: Value(draft.imagePath),
            sellingPrice: Value(draft.sellingPrice),
            costPrice: Value(draft.costPrice),
            isActive: Value(draft.isActive),
            trackStock: Value(draft.trackStock),
            minStock: Value(draft.minStock),
            unit: Value(cleanUnit),
            updatedAt: Value(now),
          ),
        );
      }

      // Simpan varian produk
      final variantCompanions = <ProductVariantsCompanion>[];
      for (var i = 0; i < draft.variants.length; i++) {
        final v = draft.variants[i];
        variantCompanions.add(
          ProductVariantsCompanion.insert(
            id: v.id ?? IdGenerator.newId(),
            productId: productId,
            name: v.name.trim(),
            sku: Value(
              (v.sku == null || v.sku!.trim().isEmpty) ? null : v.sku!.trim(),
            ),
            sellingPrice: v.sellingPrice,
            costPrice: Value(v.costPrice),
            sortOrder: Value(i),
            isActive: Value(v.isActive),
            createdAt: now,
            updatedAt: now,
          ),
        );
      }
      await _db.catalogDao.replaceVariantsForProduct(
        productId,
        variantCompanions,
      );

      // Simpan relasi modifier produk
      final uniqueGroupIds = draft.modifierGroupIds.toSet().toList();
      final modLinks = <ProductModifiersCompanion>[];
      for (var i = 0; i < uniqueGroupIds.length; i++) {
        modLinks.add(
          ProductModifiersCompanion.insert(
            id: IdGenerator.newId(),
            productId: productId,
            modifierGroupId: uniqueGroupIds[i],
            sortOrder: Value(i),
            createdAt: now,
          ),
        );
      }
      await _db.catalogDao.setProductModifierGroups(productId, modLinks);

      return productId;
    });
  }

  Future<void> toggleProductActive(String productId, bool isActive) async {
    await _db.catalogDao.updateProduct(
      productId,
      ProductsCompanion(
        isActive: Value(isActive),
        updatedAt: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
  }

  /// Soft-delete produk agar riwayat transaksi historis tetap utuh.
  Future<void> deleteProduct(String productId) async {
    await _db.catalogDao.softDeleteProduct(productId);
  }

  // ---- Modifier Groups ----

  Stream<List<ModifierGroupWithItems>> watchModifierGroupsWithItems() {
    return _db.catalogDao.watchModifierGroups().asyncMap((groups) async {
      final result = <ModifierGroupWithItems>[];
      for (final group in groups) {
        final items = await _db.catalogDao.getModifierItemsForGroup(group.id);
        result.add(ModifierGroupWithItems(group: group, items: items));
      }
      return result;
    });
  }

  Future<String> saveModifierGroup(ModifierGroupDraft draft) async {
    final trimmedName = draft.name.trim();
    if (trimmedName.isEmpty) {
      throw const ValidationException('Nama grup modifier wajib diisi.');
    }
    if (draft.items.isEmpty) {
      throw const ValidationException(
        'Grup modifier minimal memiliki 1 pilihan tambahan.',
      );
    }
    if (draft.maxSelection < 1 || draft.minSelection < 0) {
      throw const ValidationException('Batas pilihan modifier tidak valid.');
    }
    if (draft.minSelection > draft.maxSelection) {
      throw const ValidationException(
        'Minimum pilihan tidak boleh melebihi maksimum pilihan.',
      );
    }
    for (final item in draft.items) {
      if (item.name.trim().isEmpty) {
        throw const ValidationException('Nama pilihan modifier wajib diisi.');
      }
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final groupId = draft.id ?? IdGenerator.newId();
    final groupCompanion = ModifierGroupsCompanion.insert(
      id: groupId,
      name: trimmedName,
      isRequired: Value(draft.isRequired),
      minSelection: Value(draft.minSelection),
      maxSelection: Value(draft.maxSelection),
      isActive: Value(draft.isActive),
      createdAt: now,
      updatedAt: now,
    );

    final itemCompanions = <ModifierGroupItemsCompanion>[];
    for (var i = 0; i < draft.items.length; i++) {
      final item = draft.items[i];
      itemCompanions.add(
        ModifierGroupItemsCompanion.insert(
          id: item.id ?? IdGenerator.newId(),
          modifierGroupId: groupId,
          name: item.name.trim(),
          priceDelta: Value(item.priceDelta),
          costDelta: Value(item.costDelta),
          sortOrder: Value(i),
          isActive: Value(item.isActive),
          createdAt: now,
          updatedAt: now,
        ),
      );
    }

    await _db.catalogDao.saveModifierGroupWithItems(
      group: groupCompanion,
      items: itemCompanions,
    );
    return groupId;
  }

  Future<void> deleteModifierGroup(String groupId) async {
    await (_db.delete(_db.modifierGroups)
          ..where((t) => t.id.equals(groupId)))
        .go();
  }
}
