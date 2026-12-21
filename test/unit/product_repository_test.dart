import 'dart:io';

import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/core/services/file_storage_service.dart';
import 'package:catat_laris/core/utils/id_generator.dart';
import 'package:catat_laris/features/products/data/product_repository.dart';
import 'package:catat_laris/features/products/domain/product_models.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late AppDatabase db;
  late ProductRepository repo;

  setUp(() {
    db = AppDatabase.forTesting();
    repo = ProductRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('Phase 5 ProductRepository (PRD §4.3 & §15.2)', () {
    test('saves product with ONLY name and sellingPrice (costPrice stays NULL)', () async {
      final id = await repo.saveProduct(
        const ProductDraft(
          name: 'Teh Manis Dingin',
          sellingPrice: 6000,
        ),
      );

      final details = await repo.getProductDetails(id);
      expect(details, isNotNull);
      expect(details!.product.name, 'Teh Manis Dingin');
      expect(details.product.sellingPrice, 6000);
      expect(details.product.costPrice, isNull);
      expect(details.product.trackStock, isFalse);
      expect(details.product.isActive, isTrue);
    });

    test('saves product with category, variants, modifier groups, and initial stock movement', () async {
      final catId = await repo.saveCategory(name: 'Kopi Signature');
      final modGroupId = await repo.saveModifierGroup(
        const ModifierGroupDraft(
          name: 'Topping',
          maxSelection: 2,
          items: [
            ModifierItemDraft(name: 'Extra Shot', priceDelta: 5000, costDelta: 2000),
            ModifierItemDraft(name: 'Oat Milk', priceDelta: 7000),
          ],
        ),
      );

      final productId = await repo.saveProduct(
        ProductDraft(
          name: 'Kopi Susu Gula Aren',
          categoryId: catId,
          sku: 'KOP-01',
          sellingPrice: 18000,
          costPrice: 8500,
          trackStock: true,
          initialStock: 25,
          minStock: 5,
          unit: 'cup',
          variants: const [
            VariantDraft(name: 'Reguler', sellingPrice: 18000, costPrice: 8500),
            VariantDraft(name: 'Large', sellingPrice: 23000), // costPrice NULL
          ],
          modifierGroupIds: [modGroupId],
        ),
      );

      final details = await repo.getProductDetails(productId);
      expect(details!.product.categoryId, catId);
      expect(details.product.currentStock, 25);
      expect(details.variants, hasLength(2));
      expect(details.variants[1].costPrice, isNull);
      expect(details.modifierGroupIds, [modGroupId]);

      final movements = await db.operationsDao
          .watchStockMovements(productId: productId)
          .first;
      expect(movements, hasLength(1));
      expect(movements.first.movementType, 'initial');
      expect(movements.first.quantityChange, 25);
      expect(movements.first.newStock, 25);
    });

    test('soft-deleting or updating a product preserves historical sale snapshots', () async {
      final productId = await repo.saveProduct(
        const ProductDraft(
          name: 'Ayam Bakar Madu',
          sellingPrice: 25000,
          costPrice: 13000,
        ),
      );

      final now = DateTime.now().millisecondsSinceEpoch;
      final saleId = IdGenerator.newId();
      await db.salesDao.insertSaleAtomically(
        sale: SalesCompanion.insert(
          id: saleId,
          invoiceNumber: 'CL-20261221-0100',
          saleDate: now,
          orderType: 'dine_in',
          subtotal: 25000,
          totalAmount: 25000,
          paidAmount: const Value(25000),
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
            productNameSnapshot: 'Ayam Bakar Madu',
            unitPrice: 25000,
            unitCost: const Value(13000),
            quantity: 1,
            subtotal: 25000,
            createdAt: now,
          ),
        ],
        itemModifiers: const [],
      );

      // Update harga produk, lalu soft-delete produk
      await repo.saveProduct(
        ProductDraft(
          id: productId,
          name: 'Ayam Bakar Jumbo',
          sellingPrice: 32000,
          costPrice: 16000,
        ),
      );
      await repo.deleteProduct(productId);

      // Produk tidak muncul di daftar aktif, tapi snapshot transaksi tetap utuh
      final visibleProducts = await repo.watchProducts().first;
      expect(visibleProducts, isEmpty);

      final saleItems = await db.salesDao.getSaleItems(saleId);
      expect(saleItems.single.productNameSnapshot, 'Ayam Bakar Madu');
      expect(saleItems.single.unitPrice, 25000);
      expect(saleItems.single.unitCost, 13000);
    });

    test('validates product and modifier inputs strictly', () async {
      await expectLater(
        () => repo.saveProduct(
          const ProductDraft(name: '   ', sellingPrice: 10000),
        ),
        throwsA(isA<ValidationException>()),
      );
      await expectLater(
        () => repo.saveModifierGroup(
          const ModifierGroupDraft(name: 'Kosong', items: []),
        ),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  group('FileStorageService', () {
    test('copies product photo to relative photos/ path and resolves it back', () async {
      final tempRoot = await Directory.systemTemp.createTemp('cl_storage_');
      addTearDown(() async {
        if (tempRoot.existsSync()) {
          await tempRoot.delete(recursive: true);
        }
      });

      final sourceFile = File(p.join(tempRoot.path, 'sample.png'));
      await sourceFile.writeAsBytes([1, 2, 3, 4]);

      final storage = FileStorageService(
        rootDirectoryResolver: () async => tempRoot,
      );
      final relPath = await storage.saveImageToLocalPhotos(sourceFile);
      expect(relPath, startsWith('photos/'));
      expect(relPath, endsWith('.png'));

      final absPath = await storage.resolveRelativePath(relPath);
      expect(absPath, isNotNull);
      expect(File(absPath!).existsSync(), isTrue);
    });
  });
}
