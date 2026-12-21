import 'package:catat_laris/core/database/tables/catalog_tables.dart';
import 'package:drift/drift.dart';

/// Tabel `stock_movements` — jejak audit lengkap perubahan stok (PRD §7).
@DataClassName('StockMovementRecord')
@TableIndex(
  name: 'idx_stock_movements_product_date',
  columns: {#productId, #createdAt},
)
class StockMovements extends Table {
  @override
  String get tableName => 'stock_movements';

  TextColumn get id => text()();
  TextColumn get productId =>
      text().references(Products, #id, onDelete: KeyAction.restrict)();
  TextColumn get variantId => text()
      .nullable()
      .references(ProductVariants, #id, onDelete: KeyAction.setNull)();
  TextColumn get movementType =>
      text()(); // initial, stock_in, stock_out, adjustment, sale_out, refund_restock
  IntColumn get quantityChange => integer()();
  IntColumn get previousStock => integer()();
  IntColumn get newStock => integer()();
  TextColumn get referenceType => text().nullable()(); // sale, refund, manual
  TextColumn get referenceId => text().nullable()();
  TextColumn get notes => text().nullable()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Tabel `backup_history` — catatan riwayat backup & restore lokal (PRD §8).
@DataClassName('BackupHistoryRecord')
@TableIndex(name: 'idx_backup_history_created', columns: {#createdAt})
class BackupHistory extends Table {
  @override
  String get tableName => 'backup_history';

  TextColumn get id => text()();
  TextColumn get backupType => text()(); // manual, auto, pre_restore
  TextColumn get action => text()(); // backup, restore
  TextColumn get fileName => text()();
  TextColumn get filePath => text()();
  IntColumn get fileSizeBytes => integer().withDefault(const Constant(0))();
  BoolColumn get isEncrypted => boolean().withDefault(const Constant(false))();
  TextColumn get checksumSha256 => text().nullable()();
  IntColumn get schemaVersion => integer()();
  TextColumn get status => text()(); // success, failed, verified
  TextColumn get errorMessage => text().nullable()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Tabel `feedback_drafts` — draf lokal & status pengiriman Kritik & Saran (PRD §4.6).
@DataClassName('FeedbackDraftRecord')
@TableIndex(name: 'idx_feedback_drafts_status', columns: {#status, #updatedAt})
class FeedbackDrafts extends Table {
  @override
  String get tableName => 'feedback_drafts';

  TextColumn get id => text()();
  TextColumn get category =>
      text()(); // criticism, suggestion, complaint, bug_report, feature_request
  TextColumn get subject => text()();
  TextColumn get description => text()();
  TextColumn get screenshotPath => text().nullable()();
  TextColumn get appVersion => text()();
  TextColumn get platform => text()(); // windows, android, ios
  TextColumn get status =>
      text().withDefault(const Constant('draft'))(); // draft, sending, sent, failed
  TextColumn get remoteId => text().nullable()();
  TextColumn get errorMessage => text().nullable()();
  IntColumn get sentAt => integer().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
