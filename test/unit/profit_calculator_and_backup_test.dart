import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:catat_laris/core/constants/app_constants.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/core/security/crypto_service.dart';
import 'package:catat_laris/core/security/secure_storage_service.dart';
import 'package:catat_laris/core/services/file_storage_service.dart';
import 'package:catat_laris/features/authentication/data/pin_repository_impl.dart';
import 'package:catat_laris/features/backup/data/backup_service.dart';
import 'package:catat_laris/features/backup/domain/backup_models.dart';
import 'package:catat_laris/features/products/data/product_repository.dart';
import 'package:catat_laris/features/products/domain/product_models.dart';
import 'package:catat_laris/features/products/presentation/product_providers.dart';
import 'package:catat_laris/features/profit_calculator/data/profit_calculator_repository.dart';
import 'package:catat_laris/features/profit_calculator/domain/profit_calculator_models.dart';
import 'package:drift/drift.dart' show LazyDatabase, Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  group('Phase 10 — ProfitCalculatorEngine & Repository', () {
    test('calculates product profit, margin, and markup accurately', () {
      final result = ProfitCalculatorEngine.calculateProductProfit(
        sellingPrice: 25000,
        costPrice: 15000,
      );

      expect(result.profitPerUnit, 10000);
      expect(result.marginPercent, closeTo(40.0, 0.001));
      expect(result.markupPercent, closeTo(66.666, 0.01));

      final zeroSell = ProfitCalculatorEngine.calculateProductProfit(
        sellingPrice: 0,
        costPrice: 10000,
      );
      expect(zeroSell.marginPercent, isNull);

      expect(
        () => ProfitCalculatorEngine.calculateProductProfit(
          sellingPrice: -1000,
          costPrice: 5000,
        ),
        throwsA(isA<ValidationException>()),
      );
    });

    test('calculates recommended selling price from target margin and validates bounds', () {
      final res = ProfitCalculatorEngine.calculateSellingPriceFromMargin(
        costPrice: 12000,
        targetMarginPercent: 40,
      );
      expect(res.recommendedSellingPrice, 20000);
      expect(res.profitPerUnit, 8000);

      expect(
        () => ProfitCalculatorEngine.calculateSellingPriceFromMargin(
          costPrice: 12000,
          targetMarginPercent: 100,
        ),
        throwsA(isA<ValidationException>()),
      );
      expect(
        () => ProfitCalculatorEngine.calculateSellingPriceFromMargin(
          costPrice: 12000,
          targetMarginPercent: -5,
        ),
        throwsA(isA<ValidationException>()),
      );
    });

    test('calculates daily/monthly estimates and BEP (achievable & unachievable)', () {
      final res = ProfitCalculatorEngine.calculateDailyAndBep(
        sellingPrice: 25000,
        variableCostPerUnit: 15000,
        fixedCost: 1500000,
        estimatedDailyQty: 30,
        dailyOperatingCost: 50000,
      );

      expect(res.contributionMarginPerUnit, 10000);
      expect(res.dailyRevenue, 750000);
      expect(res.dailyGrossProfit, 300000);
      expect(res.dailyNetProfit, 250000);
      expect(res.monthlyNetProfit, 7500000);
      expect(res.isBepAchievable, isTrue);
      expect(res.bepUnitsRoundedUp, 150);
      expect(res.bepRevenue, 3750000);

      final unachievable = ProfitCalculatorEngine.calculateDailyAndBep(
        sellingPrice: 15000,
        variableCostPerUnit: 15000,
        fixedCost: 1000000,
      );
      expect(unachievable.isBepAchievable, isFalse);
      expect(unachievable.bepUnitsRoundedUp, isNull);
      expect(unachievable.bepRevenue, isNull);
    });

    test('simulates price & cost scenario deltas accurately', () {
      final sim = ProfitCalculatorEngine.simulateScenario(
        currentSellingPrice: 20000,
        currentCostPrice: 12000,
        newSellingPrice: 22000,
        newCostPrice: 11500,
        dailyQty: 40,
      );

      expect(sim.current.profitPerUnit, 8000);
      expect(sim.simulated.profitPerUnit, 10500);
      expect(sim.profitDeltaPerUnit, 2500);
      expect(sim.dailyProfitDelta, 100000);
      expect(sim.monthlyProfitDelta, 3000000);
    });

    test('saves and deletes simulations in profit_calculations without affecting sales/expenses', () async {
      final db = AppDatabase.forTesting();
      addTearDown(db.close);
      final repo = ProfitCalculatorRepository(db);

      final id = await repo.saveSimulation(
        calculationType: 'bep',
        title: 'BEP Ayam Geprek',
        input: {'sellingPrice': 20000, 'fixedCost': 1000000},
        result: {'bepUnits': 100},
        notes: 'Target bulan depan',
      );

      final saved = await db.financeDao.watchProfitCalculations().first;
      expect(saved.length, 1);
      expect(saved.first.id, id);
      expect(saved.first.title, 'BEP Ayam Geprek');

      // Pastikan laporan keuangan aktual tetap bersih (tidak tercemar simulasi)
      final sales = await db.select(db.sales).get();
      final expenses = await db.select(db.expenses).get();
      expect(sales, isEmpty);
      expect(expenses, isEmpty);

      await repo.deleteSimulation(id);
      final afterDelete = await db.financeDao.watchProfitCalculations().first;
      expect(afterDelete, isEmpty);
    });
  });

  group('Phase 11 — BackupService (ZIP, SHA-256, AES-256-GCM, Restore & Auto-Backup)', () {
    late Directory sandboxDir;
    late File dbFile;
    late AppDatabase db;
    late FileStorageService storage;
    late CryptoService crypto;
    late BackupService backupService;

    setUp(() async {
      sandboxDir =
          await Directory.systemTemp.createTemp('catat_laris_backup_test_');
      dbFile = File(p.join(sandboxDir.path, AppConstants.databaseFileName));
      db = AppDatabase.forFile(dbFile);
      storage = FileStorageService(rootDirectoryResolver: () async => sandboxDir);
      // Iterasi rendah khusus unit test agar cepat namun identik secara algoritma
      crypto = CryptoService(pinIterations: 1000, backupIterations: 1000);
      backupService = BackupService(
        dbGetter: () => db,
        fileStorage: storage,
        crypto: crypto,
        databaseFileResolver: () async => dbFile,
        closeCurrentDatabase: () async => db.close(),
        reloadDatabaseProviders: () {
          db = AppDatabase.forFile(dbFile);
        },
      );
    });

    tearDown(() async {
      try {
        await db.close();
      } catch (_) {}
      if (sandboxDir.existsSync()) {
        await sandboxDir.delete(recursive: true);
      }
    });

    test('creates verified ZIP backup, excludes PIN/recovery secrets, and restores DB + photos intact', () async {
      // 1. Setup PIN di SecureStorage (tidak boleh masuk backup!)
      final secureStorage = InMemorySecureStorageService();
      final pinRepo = PinRepositoryImpl(
        secureStorage: secureStorage,
        cryptoService: crypto,
        database: db,
      );
      final recoveryKey = await pinRepo.setupPin('246810');

      // 2. Seed data produk + foto nyata + profil toko
      await db.updateStoreProfile(
        const StoreProfilesCompanion(name: Value('Warung Bakso Maju')),
      );
      final srcPhoto = File(p.join(sandboxDir.path, 'sample.jpg'));
      await srcPhoto.writeAsBytes([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4]);
      final savedPhotoRel = await storage.saveImageToLocalPhotos(srcPhoto);

      final prodRepo = ProductRepository(db);
      final productId = await prodRepo.saveProduct(
        ProductDraft(
          name: 'Bakso Urat Spesial',
          sellingPrice: 28000,
          costPrice: 14000,
          imagePath: savedPhotoRel,
          trackStock: true,
          initialStock: 25,
        ),
      );

      // 3. Buat backup manual plain ZIP
      final result = await backupService.createBackup(backupType: 'manual');
      expect(result.verified, isTrue);
      expect(result.isEncrypted, isFalse);
      expect(result.photoCount, 1);
      final backupFile = File(result.filePath);
      expect(backupFile.existsSync(), isTrue);

      // 4. Pastikan PIN & Recovery Key TIDAK ADA di dalam file backup (PRD §5.1 & §8)
      final zipArchive = ZipDecoder().decodeBytes(await backupFile.readAsBytes());
      for (final entry in zipArchive.files) {
        if (!entry.isFile) continue;
        final text = utf8.decode(
          entry.content as List<int>,
          allowMalformed: true,
        );
        expect(text.contains('246810'), isFalse);
        expect(text.contains(recoveryKey), isFalse);
      }

      // 5. Mutasi/rusak kondisi live (ubah profil, nonaktifkan produk, hapus foto)
      await db.updateStoreProfile(
        const StoreProfilesCompanion(name: Value('Data Sementara Terhapus')),
      );
      await prodRepo.deleteProduct(productId);
      await storage.deleteRelativeFile(savedPhotoRel);
      expect(
        File((await storage.resolveRelativePath(savedPhotoRel))!).existsSync(),
        isFalse,
      );

      // 6. Restore dari backup terverifikasi
      final restored = await backupService.restoreFromBackup(
        backupFile: backupFile,
      );
      expect(restored.isSchemaCompatible, isTrue);
      expect(restored.manifest.photoCount, 1);

      // 7. Pastikan seluruh data & foto kembali utuh!
      final profile = await db.getStoreProfile();
      expect(profile?.name, 'Warung Bakso Maju');

      final products = await db.catalogDao.watchProducts().first;
      expect(products.length, 1);
      expect(products.first.name, 'Bakso Urat Spesial');
      expect(products.first.currentStock, 25);

      final restoredPhotoPath =
          await storage.resolveRelativePath(savedPhotoRel);
      expect(File(restoredPhotoPath!).existsSync(), isTrue);

      final history = await db.operationsDao.watchBackupHistory().first;
      expect(history.any((h) => h.action == 'restore' && h.status == 'verified'), isTrue);
    });

    test('supports AES-256-GCM encrypted backup, rejects missing/wrong passphrase & tampering', () async {
      await db.updateStoreProfile(
        const StoreProfilesCompanion(name: Value('Kopi Nusantara')),
      );

      final encResult = await backupService.createBackup(
        backupType: 'manual',
        encrypt: true,
        passphrase: 'rahasia-umkm-2026',
      );
      expect(encResult.isEncrypted, isTrue);
      expect(encResult.fileName.endsWith(AppConstants.encryptedBackupExtension), isTrue);

      final encFile = File(encResult.filePath);
      expect(await backupService.isEncryptedFile(encFile), isTrue);

      // Tanpa passphrase -> wajib lempar BackupAppException dengan kode khusus
      await expectLater(
        () => backupService.inspectBackupFile(file: encFile),
        throwsA(
          isA<BackupAppException>().having(
            (e) => e.code,
            'code',
            backupPassphraseRequiredCode,
          ),
        ),
      );

      // Passphrase salah -> wajib ditolak
      await expectLater(
        () => backupService.inspectBackupFile(
          file: encFile,
          passphrase: 'kata-sandi-keliru',
        ),
        throwsA(isA<ValidationException>()),
      );

      // Passphrase benar -> lolos verifikasi
      final ok = await backupService.inspectBackupFile(
        file: encFile,
        passphrase: 'rahasia-umkm-2026',
      );
      expect(ok.isEncrypted, isTrue);
      expect(ok.isSchemaCompatible, isTrue);

      // Tamper 1 byte di tengah ciphertext -> GCM MAC wajib menolak!
      final tamperedFile = File(p.join(sandboxDir.path, 'tampered.clbackup.enc'));
      final raw = Uint8List.fromList(await encFile.readAsBytes());
      raw[raw.length - 25] ^= 0xFF;
      await tamperedFile.writeAsBytes(raw);

      await expectLater(
        () => backupService.inspectBackupFile(
          file: tamperedFile,
          passphrase: 'rahasia-umkm-2026',
        ),
        throwsA(isA<ValidationException>()),
      );
    });

    test('rejects corrupted SHA-256 checksum and incompatible future schemaVersion', () async {
      // Buat arsip ZIP dengan checksum yang tidak cocok
      final badArchive = Archive();
      final dbBytes = utf8.encode('not-matching-checksum');
      badArchive.addFile(
        ArchiveFile('database/${AppConstants.databaseFileName}', dbBytes.length, dbBytes),
      );
      final badManifest = BackupManifest(
        formatVersion: 1,
        appName: AppConstants.appName,
        appVersion: AppConstants.appVersion,
        schemaVersion: AppConstants.databaseSchemaVersion,
        createdAtIso: DateTime.now().toIso8601String(),
        platform: 'windows',
        databaseEntry: 'database/${AppConstants.databaseFileName}',
        databaseSizeBytes: dbBytes.length,
        photoCount: 0,
        fileChecksums: {
          'database/${AppConstants.databaseFileName}': '0000deadbeef',
        },
      );
      final manifestBytes = utf8.encode(jsonEncode(badManifest.toJson()));
      badArchive.addFile(
        ArchiveFile('manifest.json', manifestBytes.length, manifestBytes),
      );
      final badZip = File(p.join(sandboxDir.path, 'corrupt.clbackup'));
      await badZip.writeAsBytes(ZipEncoder().encode(badArchive)!);

      await expectLater(
        () => backupService.inspectBackupFile(file: badZip),
        throwsA(isA<ValidationException>()),
      );

      // Buat arsip ZIP dengan checksum valid tapi schemaVersion masa depan (v99)
      final futureArchive = Archive();
      futureArchive.addFile(
        ArchiveFile('database/${AppConstants.databaseFileName}', dbBytes.length, dbBytes),
      );
      final futureManifest = BackupManifest(
        formatVersion: 1,
        appName: AppConstants.appName,
        appVersion: '9.9.9',
        schemaVersion: 99,
        createdAtIso: DateTime.now().toIso8601String(),
        platform: 'windows',
        databaseEntry: 'database/${AppConstants.databaseFileName}',
        databaseSizeBytes: dbBytes.length,
        photoCount: 0,
        fileChecksums: {
          'database/${AppConstants.databaseFileName}': crypto.sha256Hex(dbBytes),
        },
      );
      final fManifestBytes = utf8.encode(jsonEncode(futureManifest.toJson()));
      futureArchive.addFile(
        ArchiveFile('manifest.json', fManifestBytes.length, fManifestBytes),
      );
      final futureZip = File(p.join(sandboxDir.path, 'future.clbackup'));
      await futureZip.writeAsBytes(ZipEncoder().encode(futureArchive)!);

      final verified = await backupService.inspectBackupFile(file: futureZip);
      expect(verified.isSchemaCompatible, isFalse);

      await expectLater(
        () => backupService.restoreFromBackup(backupFile: futureZip),
        throwsA(isA<ValidationException>()),
      );
    });

    test('runs active auto-backup when due and prunes old auto-backup files by retention', () async {
      // Default nonaktif -> tidak berjalan
      expect(await backupService.runAutoBackupIfDue(), isNull);

      await backupService.updateAutoBackupSettings(enabled: true, intervalDays: 1);
      final t0 = DateTime(2026, 5, 1, 10);
      final first = await backupService.runAutoBackupIfDue(now: t0, retentionCount: 2);
      expect(first, isNotNull);
      expect(first!.fileName.startsWith('catat_laris_auto_'), isTrue);

      // Belum jatuh tempo (baru lewat 2 jam) -> skip
      final skipped = await backupService.runAutoBackupIfDue(
        now: t0.add(const Duration(hours: 2)),
        retentionCount: 2,
      );
      expect(skipped, isNull);

      // Buat 2 file auto-backup dummy tambahan agar total > retentionCount (2)
      final bDir = await storage.getBackupsDirectory();
      await File(p.join(bDir.path, 'catat_laris_auto_20250101_000001.clbackup'))
          .writeAsBytes([1, 2, 3]);
      await File(p.join(bDir.path, 'catat_laris_auto_20250102_000001.clbackup'))
          .writeAsBytes([1, 2, 3]);

      final pruned = await backupService.pruneOldAutoBackups(keepCount: 2);
      expect(pruned, 1);

      final remaining = bDir
          .listSync()
          .whereType<File>()
          .where((f) => p.basename(f.path).startsWith('catat_laris_auto_'))
          .toList();
      expect(remaining.length, 2);
    });

    test('restores cross-device backup into live Riverpod providers immediately', () async {
      // Perangkat A (mis. Windows): buat data toko, produk + foto, lalu backup
      await db.updateStoreProfile(
        const StoreProfilesCompanion(name: Value('Warung Kopi Windows')),
      );
      final srcPhoto = File(p.join(sandboxDir.path, 'win_photo.jpg'));
      await srcPhoto.writeAsBytes([10, 20, 30, 40]);
      final relPhoto = await storage.saveImageToLocalPhotos(srcPhoto);
      final prodRepoA = ProductRepository(db);
      await prodRepoA.saveProduct(
        ProductDraft(
          name: 'Kopi Tubruk Windows',
          sellingPrice: 12000,
          costPrice: 5000,
          imagePath: relPhoto,
        ),
      );
      final winBackup = await backupService.createBackup(backupType: 'manual');

      // Perangkat B (mis. Android): direktori & DB terpisah dengan nama toko berbeda
      final deviceBDir =
          await Directory.systemTemp.createTemp('catat_laris_device_b_');
      final dbFileB = File(p.join(deviceBDir.path, AppConstants.databaseFileName));
      final storageB = FileStorageService(
        rootDirectoryResolver: () async => deviceBDir,
      );

      final containerB = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWith((ref) {
            final d = AppDatabase(
              executor: LazyDatabase(() async => NativeDatabase(dbFileB)),
            );
            ref.onDispose(d.close);
            return d;
          }),
          fileStorageServiceProvider.overrideWithValue(storageB),
          cryptoServiceProvider.overrideWithValue(crypto),
          backupServiceProvider.overrideWith((ref) {
            return BackupService(
              dbGetter: () => ref.read(appDatabaseProvider),
              fileStorage: ref.read(fileStorageServiceProvider),
              crypto: ref.read(cryptoServiceProvider),
              databaseFileResolver: () async => dbFileB,
              closeCurrentDatabase: () => ref.read(appDatabaseProvider).close(),
              reloadDatabaseProviders: () {
                ref.invalidate(appDatabaseProvider);
              },
            );
          }),
        ],
      );

      addTearDown(() async {
        containerB.dispose();
        if (deviceBDir.existsSync()) {
          try {
            await deviceBDir.delete(recursive: true);
          } catch (_) {}
        }
      });

      // Isi data awal Perangkat B dan aktifkan stream provider seperti di UI nyata
      await containerB.read(appDatabaseProvider).updateStoreProfile(
            const StoreProfilesCompanion(name: Value('Toko Android Lama')),
          );
      final storeSub = containerB.listen(storeProfileProvider, (_, _) {});
      final prodSub = containerB.listen(filteredProductsStreamProvider, (_, _) {});
      final histSub = containerB.listen(backupHistoryProvider, (_, _) {});

      final beforeStore = await containerB.read(storeProfileProvider.future);
      expect(beforeStore?.name, 'Toko Android Lama');
      final beforeProducts =
          await containerB.read(filteredProductsStreamProvider.future);
      expect(beforeProducts, isEmpty);

      // Jalankan Restore file backup Perangkat A ke Perangkat B
      await containerB.read(backupServiceProvider).restoreFromBackup(
            backupFile: File(winBackup.filePath),
          );
      containerB.invalidate(storeProfileProvider);
      containerB.invalidate(backupHistoryProvider);

      // Pastikan seluruh provider langsung memancarkan data Perangkat A!
      final afterStore = await containerB.read(storeProfileProvider.future);
      expect(afterStore?.name, 'Warung Kopi Windows');

      final afterProducts =
          await containerB.read(filteredProductsStreamProvider.future);
      expect(afterProducts, hasLength(1));
      expect(afterProducts.first.name, 'Kopi Tubruk Windows');

      final resolvedPhotoOnB =
          await storageB.resolveRelativePath(afterProducts.first.imagePath);
      expect(resolvedPhotoOnB, isNotNull);
      expect(File(resolvedPhotoOnB!).existsSync(), isTrue);

      final afterHistory = await containerB.read(backupHistoryProvider.future);
      expect(
        afterHistory.any((h) => h.action == 'restore' && h.status == 'verified'),
        isTrue,
      );

      storeSub.close();
      prodSub.close();
      histSub.close();
    });
  });
}
