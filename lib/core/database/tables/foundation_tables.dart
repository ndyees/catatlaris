import 'package:drift/drift.dart';

/// Tabel `store_profile` — identitas usaha UMKM kuliner (singleton untuk MVP).
@DataClassName('StoreProfileRecord')
class StoreProfiles extends Table {
  @override
  String get tableName => 'store_profile';

  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get businessType => text().nullable()();
  TextColumn get address => text().nullable()();
  TextColumn get phone => text().nullable()();
  TextColumn get logoPath => text().nullable()();
  TextColumn get receiptFooter => text().nullable()();
  TextColumn get currencySymbol => text().withDefault(const Constant('Rp'))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Tabel `app_settings` — pengaturan aplikasi non-sensitif (bukan PIN/salt).
@DataClassName('AppSettingRecord')
class AppSettings extends Table {
  @override
  String get tableName => 'app_settings';

  TextColumn get id => text()();
  TextColumn get settingKey => text().unique()();
  TextColumn get settingValue => text()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Tabel `inventory_settings` — kebijakan pelacakan & peringatan stok opsional.
@DataClassName('InventorySettingRecord')
class InventorySettings extends Table {
  @override
  String get tableName => 'inventory_settings';

  TextColumn get id => text()();
  BoolColumn get enableLowStockAlerts =>
      boolean().withDefault(const Constant(true))();
  IntColumn get defaultMinStock => integer().withDefault(const Constant(5))();
  BoolColumn get allowNegativeStock =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get defaultRestockOnRefund =>
      boolean().withDefault(const Constant(false))();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
