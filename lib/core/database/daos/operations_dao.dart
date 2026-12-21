import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/tables/catalog_tables.dart';
import 'package:catat_laris/core/database/tables/foundation_tables.dart';
import 'package:catat_laris/core/database/tables/operations_tables.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/core/utils/id_generator.dart';
import 'package:drift/drift.dart';

part 'operations_dao.g.dart';

/// Data Access Object untuk Inventori/Stok, Backup History, dan Draf Kritik & Saran.
@DriftAccessor(
  tables: [
    Products,
    InventorySettings,
    StockMovements,
    BackupHistory,
    FeedbackDrafts,
  ],
)
class OperationsDao extends DatabaseAccessor<AppDatabase>
    with _$OperationsDaoMixin {
  OperationsDao(super.db);

  // ---- Inventory Settings ----

  Stream<InventorySettingRecord?> watchInventorySettings() {
    return (select(inventorySettings)..limit(1)).watchSingleOrNull();
  }

  Future<InventorySettingRecord?> getInventorySettings() {
    return (select(inventorySettings)..limit(1)).getSingleOrNull();
  }

  Future<void> updateInventorySettings(InventorySettingsCompanion companion) {
    return (update(inventorySettings)
          ..where((t) => t.id.equals(companion.id.value)))
        .write(companion);
  }

  // ---- Stock Movements & Low Stock ----

  Stream<List<ProductRecord>> watchLowStockProducts() {
    return (select(products)
          ..where(
            (t) =>
                t.deletedAt.isNull() &
                t.isActive.equals(true) &
                t.trackStock.equals(true) &
                t.currentStock.isSmallerOrEqual(t.minStock),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.currentStock)]))
        .watch();
  }

  Future<List<ProductRecord>> getLowStockProducts() {
    return (select(products)
          ..where(
            (t) =>
                t.deletedAt.isNull() &
                t.isActive.equals(true) &
                t.trackStock.equals(true) &
                t.currentStock.isSmallerOrEqual(t.minStock),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.currentStock)]))
        .get();
  }

  Stream<List<StockMovementRecord>> watchStockMovements({String? productId}) {
    final query = select(stockMovements)
      ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]);
    if (productId != null && productId.isNotEmpty) {
      query.where((t) => t.productId.equals(productId));
    }
    return query.watch();
  }

  /// Memperbarui stok produk dan mencatat audit trail `stock_movements` secara atomik (PRD §7).
  Future<int> adjustProductStockAtomically({
    required String productId,
    required int quantityChange,
    required String movementType,
    String? variantId,
    String? referenceType,
    String? referenceId,
    String? notes,
    bool allowNegativeStock = false,
  }) {
    return transaction(() async {
      final product = await (select(products)
            ..where((t) => t.id.equals(productId)))
          .getSingleOrNull();
      if (product == null) {
        throw const NotFoundException('Produk tidak ditemukan.');
      }

      final previousStock = product.currentStock;
      final newStock = previousStock + quantityChange;
      if (!allowNegativeStock && newStock < 0) {
        throw ValidationException(
          'Stok "${product.name}" tidak mencukupi (tersedia: $previousStock ${product.unit}).',
        );
      }

      final now = DateTime.now().millisecondsSinceEpoch;
      await (update(products)..where((t) => t.id.equals(productId))).write(
        ProductsCompanion(
          currentStock: Value(newStock),
          updatedAt: Value(now),
        ),
      );

      await into(stockMovements).insert(
        StockMovementsCompanion.insert(
          id: IdGenerator.newId(),
          productId: productId,
          variantId: Value(variantId),
          movementType: movementType,
          quantityChange: quantityChange,
          previousStock: previousStock,
          newStock: newStock,
          referenceType: Value(referenceType),
          referenceId: Value(referenceId),
          notes: Value(notes),
          createdAt: now,
        ),
      );

      return newStock;
    });
  }

  // ---- Backup History ----

  Stream<List<BackupHistoryRecord>> watchBackupHistory() {
    return (select(backupHistory)
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch();
  }

  Future<void> insertBackupHistory(BackupHistoryCompanion companion) {
    return into(backupHistory).insert(companion);
  }

  // ---- Feedback Drafts ----

  Stream<List<FeedbackDraftRecord>> watchFeedbackDrafts() {
    return (select(feedbackDrafts)
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .watch();
  }

  Future<void> upsertFeedbackDraft(FeedbackDraftsCompanion companion) {
    return into(feedbackDrafts).insertOnConflictUpdate(companion);
  }

  Future<int> deleteFeedbackDraft(String id) {
    return (delete(feedbackDrafts)..where((t) => t.id.equals(id))).go();
  }
}
