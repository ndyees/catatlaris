import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/daos/catalog_dao.dart';
import 'package:catat_laris/core/database/daos/finance_dao.dart';
import 'package:catat_laris/core/database/daos/operations_dao.dart';
import 'package:catat_laris/core/database/daos/sales_dao.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Provider database SQLite lokal utama (dapat di-override saat testing atau reload restore).
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final catalogDaoProvider = Provider<CatalogDao>((ref) {
  return ref.watch(appDatabaseProvider).catalogDao;
});

final salesDaoProvider = Provider<SalesDao>((ref) {
  return ref.watch(appDatabaseProvider).salesDao;
});

final financeDaoProvider = Provider<FinanceDao>((ref) {
  return ref.watch(appDatabaseProvider).financeDao;
});

final operationsDaoProvider = Provider<OperationsDao>((ref) {
  return ref.watch(appDatabaseProvider).operationsDao;
});

/// Stream reaktif profil toko dari SQLite.
final storeProfileProvider = StreamProvider<StoreProfileRecord?>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db.watchStoreProfile();
});
