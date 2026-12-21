import 'dart:io';

import 'package:drift/drift.dart';

import 'package:catat_laris/core/constants/app_constants.dart';
import 'package:catat_laris/core/database/daos/catalog_dao.dart';
import 'package:catat_laris/core/database/daos/finance_dao.dart';
import 'package:catat_laris/core/database/daos/operations_dao.dart';
import 'package:catat_laris/core/database/daos/sales_dao.dart';
import 'package:catat_laris/core/database/database_connection.dart';
import 'package:catat_laris/core/database/tables/catalog_tables.dart';
import 'package:catat_laris/core/database/tables/finance_tables.dart';
import 'package:catat_laris/core/database/tables/foundation_tables.dart';
import 'package:catat_laris/core/database/tables/operations_tables.dart';
import 'package:catat_laris/core/database/tables/sales_tables.dart';
import 'package:catat_laris/core/logging/app_logger.dart';
import 'package:catat_laris/core/utils/id_generator.dart';

part 'app_database.g.dart';

/// Database SQLite utama Catat Laris berbasis Drift ORM.
///
/// Mencakup seluruh 20 tabel wajib PRD v1.1 §10.1 ditambah 3 tabel pendukung
/// (`payment_methods`, `other_incomes`, `feedback_drafts`) dengan foreign keys,
/// CHECK constraints, indeks performa, WAL mode, dan transaksi atomik.
@DriftDatabase(
  tables: [
    // Foundation & settings (3)
    StoreProfiles,
    AppSettings,
    InventorySettings,
    // Catalog (6)
    Categories,
    Products,
    ProductVariants,
    ModifierGroups,
    ModifierGroupItems,
    ProductModifiers,
    // Sales, payments & refunds (7)
    PaymentMethods,
    Sales,
    SaleItems,
    SaleItemModifiers,
    Payments,
    Refunds,
    RefundItems,
    // Finance & calculator (4)
    ExpenseCategories,
    Expenses,
    OtherIncomes,
    ProfitCalculations,
    // Inventory, backup & feedback (3)
    StockMovements,
    BackupHistory,
    FeedbackDrafts,
  ],
  daos: [
    CatalogDao,
    SalesDao,
    FinanceDao,
    OperationsDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase({QueryExecutor? executor, this.isInMemory = false})
      : super(executor ?? openPersistentDatabase());

  factory AppDatabase.forTesting() {
    return AppDatabase(
      executor: openInMemoryDatabase(),
      isInMemory: true,
    );
  }

  factory AppDatabase.forFile(File file) {
    return AppDatabase(
      executor: openDatabaseAtFile(file),
    );
  }

  final bool isInMemory;

  @override
  int get schemaVersion => AppConstants.databaseSchemaVersion;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          AppLogger.info(
            'Membuat skema database lengkap (23 tabel) v$schemaVersion',
            tag: 'Database',
          );
          await m.createAll();
          await _seedInitialDefaults();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          AppLogger.info(
            'Menjalankan migrasi database',
            tag: 'Database',
            data: {'from': from, 'to': to},
          );
          // Migrasi inkremental akan ditambahkan untuk schemaVersion > 1.
        },
        beforeOpen: (OpeningDetails details) async {
          await customStatement('PRAGMA foreign_keys = ON;');
          await customStatement('PRAGMA busy_timeout = 5000;');
          if (!isInMemory) {
            await customStatement('PRAGMA journal_mode = WAL;');
          }
          AppLogger.debug(
            'Database dibuka dan PRAGMA integritas aktif',
            tag: 'Database',
            data: {
              'wasCreated': details.wasCreated,
              'hadUpgrade': details.hadUpgrade,
              'versionNow': details.versionNow,
            },
          );
        },
      );

  /// Seed data referensi operasional bawaan PRD (BUKAN produk atau transaksi dummy).
  Future<void> _seedInitialDefaults() async {
    final now = DateTime.now().millisecondsSinceEpoch;

    if ((await select(storeProfiles).get()).isEmpty) {
      await into(storeProfiles).insert(
        StoreProfilesCompanion.insert(
          id: IdGenerator.newId(),
          name: 'Usaha Kuliner Saya',
          businessType: const Value('UMKM Kuliner'),
          receiptFooter: const Value('Terima kasih telah berbelanja!'),
          createdAt: now,
          updatedAt: now,
        ),
      );
    }

    if ((await select(inventorySettings).get()).isEmpty) {
      await into(inventorySettings).insert(
        InventorySettingsCompanion.insert(
          id: IdGenerator.newId(),
          updatedAt: now,
        ),
      );
    }

    // Metode pembayaran bawaan sesuai PRD §4.2
    if ((await select(paymentMethods).get()).isEmpty) {
      final defaults = [
        (name: 'Tunai', type: 'cash', isDefault: true, order: 0),
        (name: 'Transfer Bank', type: 'bank_transfer', isDefault: false, order: 1),
        (name: 'QRIS', type: 'qris', isDefault: false, order: 2),
      ];
      for (final method in defaults) {
        await into(paymentMethods).insert(
          PaymentMethodsCompanion.insert(
            id: IdGenerator.newId(),
            name: method.name,
            type: method.type,
            isDefault: Value(method.isDefault),
            sortOrder: Value(method.order),
            createdAt: now,
          ),
        );
      }
    }

    // Kategori pengeluaran bawaan sesuai PRD §4.4.1
    if ((await select(expenseCategories).get()).isEmpty) {
      final defaults = [
        (name: 'Bahan baku', icon: 'shopping-basket'),
        (name: 'Gaji karyawan', icon: 'users'),
        (name: 'Sewa tempat', icon: 'building-2'),
        (name: 'Listrik dan air', icon: 'zap'),
        (name: 'Transportasi', icon: 'truck'),
        (name: 'Peralatan', icon: 'wrench'),
        (name: 'Biaya operasional lainnya', icon: 'receipt'),
      ];
      for (var i = 0; i < defaults.length; i++) {
        await into(expenseCategories).insert(
          ExpenseCategoriesCompanion.insert(
            id: IdGenerator.newId(),
            name: defaults[i].name,
            iconName: Value(defaults[i].icon),
            isSystem: const Value(true),
            sortOrder: Value(i),
            createdAt: now,
          ),
        );
      }
    }
  }

  /// Memeriksa integritas file database menggunakan `PRAGMA integrity_check`.
  Future<bool> checkIntegrity() async {
    final row = await customSelect('PRAGMA integrity_check;').getSingle();
    final result = row.data.values.first?.toString().toLowerCase();
    return result == 'ok';
  }

  /// Mengembalikan daftar seluruh nama tabel pengguna pada SQLite (untuk audit & pengujian).
  Future<Set<String>> listUserTables() async {
    final rows = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%';",
    ).get();
    return rows.map((r) => r.read<String>('name')).toSet();
  }

  /// Membuat snapshot bersih database (mengonsolidasikan WAL) untuk fitur Backup.
  Future<void> exportCleanSnapshot(String destinationPath) async {
    final escapedPath = destinationPath.replaceAll("'", "''");
    await customStatement("VACUUM INTO '$escapedPath';");
  }

  /// Memantau profil toko secara reaktif.
  Stream<StoreProfileRecord?> watchStoreProfile() {
    return (select(storeProfiles)..limit(1)).watchSingleOrNull();
  }

  /// Mengambil profil toko aktif.
  Future<StoreProfileRecord?> getStoreProfile() {
    return (select(storeProfiles)..limit(1)).getSingleOrNull();
  }

  /// Memperbarui profil toko aktif.
  Future<void> updateStoreProfile(StoreProfilesCompanion companion) async {
    final existing = await getStoreProfile();
    final now = DateTime.now().millisecondsSinceEpoch;
    if (existing == null) {
      await into(storeProfiles).insert(
        companion.copyWith(
          id: Value(IdGenerator.newId()),
          createdAt: Value(now),
          updatedAt: Value(now),
        ),
      );
    } else {
      await (update(storeProfiles)..where((t) => t.id.equals(existing.id)))
          .write(companion.copyWith(updatedAt: Value(now)));
    }
  }

  /// Menyimpan atau memperbarui pengaturan non-sensitif pada `app_settings`.
  Future<void> upsertSetting(String key, String value) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final existing = await (select(appSettings)
          ..where((tbl) => tbl.settingKey.equals(key)))
        .getSingleOrNull();

    if (existing == null) {
      await into(appSettings).insert(
        AppSettingsCompanion.insert(
          id: IdGenerator.newId(),
          settingKey: key,
          settingValue: value,
          updatedAt: now,
        ),
      );
    } else {
      await (update(appSettings)..where((tbl) => tbl.id.equals(existing.id)))
          .write(
        AppSettingsCompanion(
          settingValue: Value(value),
          updatedAt: Value(now),
        ),
      );
    }
  }

  /// Membaca nilai pengaturan non-sensitif berdasarkan key.
  Future<String?> getSetting(String key) async {
    final row = await (select(appSettings)
          ..where((tbl) => tbl.settingKey.equals(key)))
        .getSingleOrNull();
    return row?.settingValue;
  }
}
