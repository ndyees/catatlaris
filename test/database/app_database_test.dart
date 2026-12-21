import 'dart:io';

import 'package:catat_laris/core/constants/app_constants.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/core/utils/id_generator.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting();
  });

  tearDown(() async {
    await db.close();
  });

  group('Phase 3 Schema & Seed Integrity', () {
    test('creates all 20 PRD tables plus 3 supplementary tables and passes integrity_check', () async {
      expect(await db.checkIntegrity(), isTrue);

      final tables = await db.listUserTables();
      const expectedPrdTables = {
        'store_profile',
        'categories',
        'products',
        'product_variants',
        'modifier_groups',
        'product_modifiers',
        'modifier_group_items',
        'sales',
        'sale_items',
        'sale_item_modifiers',
        'payments',
        'refunds',
        'refund_items',
        'expenses',
        'expense_categories',
        'stock_movements',
        'inventory_settings',
        'profit_calculations',
        'app_settings',
        'backup_history',
      };
      const expectedSupplementaryTables = {
        'payment_methods',
        'other_incomes',
        'feedback_drafts',
      };

      expect(tables, containsAll(expectedPrdTables));
      expect(tables, containsAll(expectedSupplementaryTables));
      expect(tables.length, 23);
    });

    test('seeds default store profile, inventory settings, payment methods, and expense categories', () async {
      final store = await db.getStoreProfile();
      expect(store, isNotNull);
      expect(store!.name, 'Usaha Kuliner Saya');
      expect(store.currencySymbol, 'Rp');

      final invSettings = await db.operationsDao.getInventorySettings();
      expect(invSettings, isNotNull);
      expect(invSettings!.enableLowStockAlerts, isTrue);
      expect(invSettings.allowNegativeStock, isFalse);

      final methods = await db.salesDao.watchPaymentMethods().first;
      expect(methods.map((m) => m.name), containsAll(['Tunai', 'Transfer Bank', 'QRIS']));
      expect(methods.where((m) => m.isDefault), hasLength(1));

      final expenseCats = await db.financeDao.watchExpenseCategories().first;
      expect(expenseCats, hasLength(7));
      expect(
        expenseCats.map((c) => c.name),
        containsAll(['Bahan baku', 'Gaji karyawan', 'Sewa tempat']),
      );
    });

    test('upserts and reads non-sensitive app settings and streams store profile', () async {
      await db.upsertSetting(AppSettingKeys.themeMode, 'dark');
      expect(await db.getSetting(AppSettingKeys.themeMode), 'dark');

      await db.upsertSetting(AppSettingKeys.themeMode, 'light');
      expect(await db.getSetting(AppSettingKeys.themeMode), 'light');

      final first = await db.watchStoreProfile().first;
      expect(first?.name, 'Usaha Kuliner Saya');
    });
  });

  group('Phase 3 Relational Integrity, Optional Cost Snapshot & Atomicity', () {
    test('enforces foreign keys, CHECK constraints, and protects historical sales from deletion', () async {
      final now = DateTime.now().millisecondsSinceEpoch;

      // Reject invalid foreign key on sale_items
      await expectLater(
        () => db.into(db.saleItems).insert(
              SaleItemsCompanion.insert(
                id: IdGenerator.newId(),
                saleId: 'non-existent-sale-id',
                productNameSnapshot: 'Kopi Susu',
                unitPrice: 18000,
                quantity: 1,
                subtotal: 18000,
                createdAt: now,
              ),
            ),
        throwsA(anything),
      );

      // Reject negative selling price via CHECK constraint
      await expectLater(
        () => db.catalogDao.insertProduct(
              ProductsCompanion.insert(
                id: IdGenerator.newId(),
                name: 'Produk Negatif',
                sellingPrice: -5000,
                createdAt: now,
                updatedAt: now,
              ),
            ),
        throwsA(anything),
      );

      // Insert valid sale + sale_item, then verify deleting sale is blocked (ON DELETE RESTRICT)
      final saleId = IdGenerator.newId();
      await db.salesDao.insertSaleAtomically(
        sale: SalesCompanion.insert(
          id: saleId,
          invoiceNumber: 'CL-20261221-0001',
          saleDate: now,
          orderType: 'dine_in',
          subtotal: 18000,
          totalAmount: 18000,
          paidAmount: const Value(18000),
          remainingBalance: const Value(0),
          paymentStatus: 'paid',
          saleStatus: 'completed',
          createdAt: now,
          updatedAt: now,
        ),
        items: [
          SaleItemsCompanion.insert(
            id: IdGenerator.newId(),
            saleId: saleId,
            productNameSnapshot: 'Kopi Susu Gula Aren',
            unitPrice: 18000,
            quantity: 1,
            subtotal: 18000,
            createdAt: now,
          ),
        ],
        itemModifiers: const [],
      );

      await expectLater(
        () => (db.delete(db.sales)..where((t) => t.id.equals(saleId))).go(),
        throwsA(anything),
      );
    });

    test('preserves optional NULL cost snapshot when master product prices later change', () async {
      final now = DateTime.now().millisecondsSinceEpoch;
      final productId = IdGenerator.newId();

      // Create product WITHOUT costPrice (NULL per PRD §4.3.1)
      await db.catalogDao.insertProduct(
        ProductsCompanion.insert(
          id: productId,
          name: 'Nasi Goreng Kampung',
          sellingPrice: 20000,
          costPrice: const Value(null),
          createdAt: now,
          updatedAt: now,
        ),
      );

      final savedProduct = await db.catalogDao.getProductById(productId);
      expect(savedProduct!.costPrice, isNull);

      final saleId = IdGenerator.newId();
      final saleItemId = IdGenerator.newId();
      await db.salesDao.insertSaleAtomically(
        sale: SalesCompanion.insert(
          id: saleId,
          invoiceNumber: 'CL-20261221-0002',
          saleDate: now,
          orderType: 'takeaway',
          subtotal: 40000,
          totalAmount: 40000,
          paidAmount: const Value(40000),
          remainingBalance: const Value(0),
          paymentStatus: 'paid',
          saleStatus: 'completed',
          createdAt: now,
          updatedAt: now,
        ),
        items: [
          SaleItemsCompanion.insert(
            id: saleItemId,
            saleId: saleId,
            productId: Value(productId),
            productNameSnapshot: savedProduct.name,
            unitPrice: savedProduct.sellingPrice,
            unitCost: Value(savedProduct.costPrice), // explicitly NULL
            quantity: 2,
            subtotal: 40000,
            createdAt: now,
          ),
        ],
        itemModifiers: const [],
      );

      // Now mutate master product price & cost
      await db.catalogDao.updateProduct(
        productId,
        ProductsCompanion(
          name: const Value('Nasi Goreng Spesial'),
          sellingPrice: const Value(28000),
          costPrice: const Value(14000),
          updatedAt: Value(now + 1000),
        ),
      );

      // Historical sale item MUST retain exact snapshot (20000 selling, NULL cost)
      final historicalItems = await db.salesDao.getSaleItems(saleId);
      expect(historicalItems, hasLength(1));
      expect(historicalItems.first.productNameSnapshot, 'Nasi Goreng Kampung');
      expect(historicalItems.first.unitPrice, 20000);
      expect(historicalItems.first.unitCost, isNull);
    });

    test('rolls back entire atomic sale transaction when stock deduction fails', () async {
      final now = DateTime.now().millisecondsSinceEpoch;
      final productId = IdGenerator.newId();

      await db.catalogDao.insertProduct(
        ProductsCompanion.insert(
          id: productId,
          name: 'Croissant Butter',
          sellingPrice: 22000,
          trackStock: const Value(true),
          currentStock: const Value(1),
          createdAt: now,
          updatedAt: now,
        ),
      );

      final saleId = IdGenerator.newId();
      await expectLater(
        () => db.salesDao.insertSaleAtomically(
          sale: SalesCompanion.insert(
            id: saleId,
            invoiceNumber: 'CL-20261221-0003',
            saleDate: now,
            orderType: 'dine_in',
            subtotal: 66000,
            totalAmount: 66000,
            paidAmount: const Value(66000),
            remainingBalance: const Value(0),
            paymentStatus: 'paid',
            saleStatus: 'completed',
            createdAt: now,
            updatedAt: now,
          ),
          items: [
            SaleItemsCompanion.insert(
              id: IdGenerator.newId(),
              saleId: saleId,
              productId: Value(productId),
              productNameSnapshot: 'Croissant Butter',
              unitPrice: 22000,
              quantity: 3,
              subtotal: 66000,
              createdAt: now,
            ),
          ],
          itemModifiers: const [],
          onInsideTransaction: () async {
            await db.operationsDao.adjustProductStockAtomically(
              productId: productId,
              quantityChange: -3,
              movementType: 'sale_out',
              referenceType: 'sale',
              referenceId: saleId,
            );
          },
        ),
        throwsA(isA<ValidationException>()),
      );

      // Entire sale must be rolled back (no partial records!)
      expect(await db.salesDao.getSaleById(saleId), isNull);
      expect((await db.catalogDao.getProductById(productId))!.currentStock, 1);
      expect(await db.operationsDao.watchStockMovements().first, isEmpty);
    });
  });

  group('Phase 3 Real File Persistence & Clean Backup Snapshot', () {
    test('persists data across close/reopen and creates clean VACUUM INTO snapshot', () async {
      final tempDir = await Directory.systemTemp.createTemp('catat_laris_db_');
      addTearDown(() async {
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
      });

      final dbFile = File(p.join(tempDir.path, 'catat_laris.sqlite'));
      final snapshotFile = File(p.join(tempDir.path, 'backup_snapshot.sqlite'));

      final fileDb1 = AppDatabase.forFile(dbFile);
      final now = DateTime.now().millisecondsSinceEpoch;
      final catId = IdGenerator.newId();
      await fileDb1.catalogDao.insertCategory(
        CategoriesCompanion.insert(
          id: catId,
          name: 'Minuman Kopi',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await fileDb1.updateStoreProfile(
        const StoreProfilesCompanion(name: Value('Kedai Kopi Nusantara')),
      );
      await fileDb1.exportCleanSnapshot(snapshotFile.path);
      await fileDb1.close();

      // Reopen primary DB file and confirm persistence
      final fileDb2 = AppDatabase.forFile(dbFile);
      addTearDown(fileDb2.close);
      expect(await fileDb2.checkIntegrity(), isTrue);
      expect((await fileDb2.getStoreProfile())!.name, 'Kedai Kopi Nusantara');
      final cats = await fileDb2.catalogDao.watchCategories().first;
      expect(cats.map((c) => c.name), contains('Minuman Kopi'));

      // Verify VACUUM INTO backup snapshot is also a valid standalone SQLite DB
      expect(snapshotFile.existsSync(), isTrue);
      final snapshotDb = AppDatabase.forFile(snapshotFile);
      addTearDown(snapshotDb.close);
      expect(await snapshotDb.checkIntegrity(), isTrue);
      expect((await snapshotDb.getStoreProfile())!.name, 'Kedai Kopi Nusantara');
    });
  });
}
