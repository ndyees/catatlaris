import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/core/utils/id_generator.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final inventoryRepositoryProvider = Provider<InventoryRepository>((ref) {
  return InventoryRepository(ref.watch(appDatabaseProvider));
});

/// Repository Manajemen Inventori Opsional & Audit Trail `stock_movements` (PRD §7).
class InventoryRepository {
  InventoryRepository(this._db);

  final AppDatabase _db;

  /// Mengaktifkan atau menonaktifkan pelacakan stok per produk.
  Future<void> setTrackStock({
    required String productId,
    required bool trackStock,
    int? initialStock,
    int? minStock,
  }) async {
    if (initialStock != null && initialStock < 0) {
      throw const ValidationException('Stok awal tidak boleh negatif.');
    }
    if (minStock != null && minStock < 0) {
      throw const ValidationException('Stok minimum tidak boleh negatif.');
    }

    await _db.transaction(() async {
      final product = await _db.catalogDao.getProductById(productId);
      if (product == null) {
        throw const NotFoundException('Produk tidak ditemukan.');
      }

      final now = DateTime.now().millisecondsSinceEpoch;
      final nextStock = initialStock ?? product.currentStock;
      final nextMin = minStock ?? product.minStock;

      await _db.catalogDao.updateProduct(
        productId,
        ProductsCompanion(
          trackStock: Value(trackStock),
          currentStock: Value(nextStock),
          minStock: Value(nextMin),
          updatedAt: Value(now),
        ),
      );

      if (trackStock && !product.trackStock && initialStock != null) {
        await _db.into(_db.stockMovements).insert(
              StockMovementsCompanion.insert(
                id: IdGenerator.newId(),
                productId: productId,
                movementType: 'initial',
                quantityChange: initialStock - product.currentStock,
                previousStock: product.currentStock,
                newStock: initialStock,
                referenceType: const Value('manual'),
                notes: const Value('Aktivasi pelacakan stok'),
                createdAt: now,
              ),
            );
      }
    });
  }

  /// Penambahan stok (`stock_in`).
  Future<int> stockIn({
    required String productId,
    required int quantity,
    String? notes,
  }) {
    if (quantity <= 0) {
      throw const ValidationException('Jumlah penambahan stok harus > 0.');
    }
    return _db.operationsDao.adjustProductStockAtomically(
      productId: productId,
      quantityChange: quantity,
      movementType: 'stock_in',
      referenceType: 'manual',
      notes: notes == null || notes.trim().isEmpty
          ? 'Penambahan stok manual'
          : notes.trim(),
    );
  }

  /// Pengurangan stok manual (`stock_out`, misal rusak/kedaluwarsa/konsumsi internal).
  Future<int> stockOut({
    required String productId,
    required int quantity,
    String? notes,
  }) async {
    if (quantity <= 0) {
      throw const ValidationException('Jumlah pengurangan stok harus > 0.');
    }
    final settings = await _db.operationsDao.getInventorySettings();
    return _db.operationsDao.adjustProductStockAtomically(
      productId: productId,
      quantityChange: -quantity,
      movementType: 'stock_out',
      referenceType: 'manual',
      notes: notes == null || notes.trim().isEmpty
          ? 'Pengurangan stok manual'
          : notes.trim(),
      allowNegativeStock: settings?.allowNegativeStock ?? false,
    );
  }

  /// Penyesuaian stok langsung ke angka hasil stok opname (`adjustment`).
  Future<int> adjustStockToExact({
    required String productId,
    required int targetStock,
    String? notes,
  }) async {
    if (targetStock < 0) {
      throw const ValidationException('Target stok opname tidak boleh negatif.');
    }
    final product = await _db.catalogDao.getProductById(productId);
    if (product == null) {
      throw const NotFoundException('Produk tidak ditemukan.');
    }
    final delta = targetStock - product.currentStock;
    if (delta == 0) return product.currentStock;

    return _db.operationsDao.adjustProductStockAtomically(
      productId: productId,
      quantityChange: delta,
      movementType: 'adjustment',
      referenceType: 'manual',
      notes: notes == null || notes.trim().isEmpty
          ? 'Penyesuaian stok opname'
          : notes.trim(),
      allowNegativeStock: false,
    );
  }

  Future<void> updateMinStock({
    required String productId,
    required int minStock,
  }) async {
    if (minStock < 0) {
      throw const ValidationException('Stok minimum tidak boleh negatif.');
    }
    await _db.catalogDao.updateProduct(
      productId,
      ProductsCompanion(
        minStock: Value(minStock),
        updatedAt: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
  }

  Future<void> updateSettings({
    bool? enableLowStockAlerts,
    int? defaultMinStock,
    bool? allowNegativeStock,
    bool? defaultRestockOnRefund,
  }) async {
    final current = await _db.operationsDao.getInventorySettings();
    if (current == null) return;
    await _db.operationsDao.updateInventorySettings(
      InventorySettingsCompanion(
        id: Value(current.id),
        enableLowStockAlerts: enableLowStockAlerts != null
            ? Value(enableLowStockAlerts)
            : const Value.absent(),
        defaultMinStock: defaultMinStock != null
            ? Value(defaultMinStock)
            : const Value.absent(),
        allowNegativeStock: allowNegativeStock != null
            ? Value(allowNegativeStock)
            : const Value.absent(),
        defaultRestockOnRefund: defaultRestockOnRefund != null
            ? Value(defaultRestockOnRefund)
            : const Value.absent(),
        updatedAt: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
  }
}
