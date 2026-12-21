# Changelog — Catat Laris

Semua perubahan penting pada proyek **Catat Laris** dicatat di dokumen ini berdasarkan fase pengembangan.

---

## [0.1.0-phase0] - 2026-12-21

### Added
- Audit proyek & lingkungan Flutter `3.50.3` / Dart `3.14.3` pada [`docs/PROJECT_ANALYSIS.md`](PROJECT_ANALYSIS.md).
- Roadmap pengembangan Phase 0 – Phase 14 pada [`docs/IMPLEMENTATION_PLAN.md`](IMPLEMENTATION_PLAN.md).
- Spesifikasi arsitektur Feature-First + Clean Architecture pada [`docs/ARCHITECTURE.md`](ARCHITECTURE.md).
- Spesifikasi skema database 20 tabel PRD + 3 tabel pendukung pada [`docs/DATABASE_DESIGN.md`](DATABASE_DESIGN.md) dan [`docs/ERD.md`](ERD.md).
- Spesifikasi aturan bisnis keuangan, refund, modal opsional, stok, PIN, dan backup pada [`docs/BUSINESS_RULES.md`](BUSINESS_RULES.md).
- Kerangka dokumentasi pengujian pada [`docs/TESTING.md`](TESTING.md) dan [`README.md`](../README.md).

## [0.1.0-phase1] - 2026-12-21

### Added
- Scaffold proyek Flutter `3.50.3` (Dart `3.14.3`) lintas Windows, Android, dan iOS beserta konfigurasi platform (`Catat Laris`, Android `minSdk >= 23`, iOS camera/photo/file-sharing plist, Windows metadata).
- Dependensi terverifikasi dan bebas konflik (Riverpod `3.5`, GoRouter `18.2`, Drift `2.36`, SQLite `3.9.3`, Freezed `4.0`, PDF `3.12` + Printing `5.14` + Excel `4.0.6` + Archive `3.6.1`, Cryptography `2.9`, Lucide Icons, Supabase Flutter).
- Struktur Feature-First + Clean Architecture untuk seluruh 15 modul (`presentation/`, `domain/`, `data/`).
- Fondasi Design System Light & Dark berbasis identitas merek Catat Laris (`#542A18`, `#87451F`, `#C77A36`, `#FFF0D8`, `#E8D3B5`) dan Adaptive Navigation Shell (Desktop Sidebar, Tablet Rail, Mobile Bottom NavigationBar).
- Fondasi Database Drift + SQLite (`store_profile`, `app_settings`, `inventory_settings`) dengan `PRAGMA foreign_keys = ON`, WAL mode, strategi migrasi v1, seed default, dan `PRAGMA integrity_check`.
- Utilitas inti: `CurrencyFormatter`, `DateFormatter`, `IdGenerator`, `AppValidators`, `AppException`/`Failure`, dan `AppLogger` dengan redaksi otomatis data sensitif.
- Pengujian Phase 1: `flutter analyze` **0 issues**, `flutter test` **14/14 passed**.

## [0.2.0-phase2-3] - 2026-12-21

### Added — Phase 2 (UI/UX & Design System)
- Komponen Design System reusable lengkap di `lib/core/widgets/`: `PrimaryButton`, `SecondaryButton`, `AppIconActionButton`, `AppInputField`, `AppCurrencyInputField` (`RupiahInputFormatter`), `AppSearchField`, `StatusBadge`, `ProductCard`, `StatisticCard`, `AppDataTable` (adaptif tabel desktop / kartu mobile), `AppModal`, `AppConfirmationDialog`, `AppBottomSheet`, `AppEmptyState`, `AppLoadingState`, `AppErrorState`, `AppInfoBanner`, `AppSkeletonBox`, `AppSnackbar`, dan barrel `design_system.dart`.
- Generasi app launcher icon resmi dari `icon.png` untuk Android (termasuk adaptive icon Warm Cream `#FFF0D8`), iOS, dan Windows (`app_icon.ico`).
- Widget test komponen Design System pada `test/widget/design_system_test.dart`.

### Added — Phase 3 (Database & Data Model)
- Implementasi penuh 20 tabel wajib PRD v1.1 §10.1 + 3 tabel pendukung (`payment_methods`, `other_incomes`, `feedback_drafts`) pada `lib/core/database/tables/` dengan UUID PK, Rupiah integer, nullable `cost_price`/`unit_cost`, `FOREIGN KEY` (`ON DELETE RESTRICT` untuk histori keuangan), `CHECK` constraints, dan indeks performa.
- 4 DAO modular (`CatalogDao`, `SalesDao`, `FinanceDao`, `OperationsDao`) beserta Riverpod providers (`catalogDaoProvider`, `salesDaoProvider`, `financeDaoProvider`, `operationsDaoProvider`).
- Seed data referensi operasional bawaan PRD (3 metode pembayaran dasar, 7 kategori pengeluaran PRD, profil toko default, pengaturan inventori default).
- Dukungan snapshot bersih SQLite `VACUUM INTO` (`exportCleanSnapshot`) untuk fondasi Backup Phase 11.
- Pengujian menyeluruh Phase 2 & 3: `flutter analyze` **0 issues**, `flutter test` **24/24 passed** termasuk uji persistensi file close/reopen dan rollback transaksi atomik.

## [0.3.0-phase4-5] - 2026-12-21

### Added — Phase 4 (Authentication & Security)
- `CryptoService` (`lib/core/security/crypto_service.dart`): PBKDF2-HMAC-SHA256 (120.000 iterasi + salt acak 16 byte, constant-time verification), AES-256-GCM untuk persiapan Backup, SHA-256 checksum, dan generator Kode Pemulihan 16 karakter offline.
- `SecureStorageService` (`lib/core/security/secure_storage_service.dart`): abstraksi `FlutterSecureStorage` + `InMemorySecureStorageService` untuk pengujian; material sensitif PIN & Recovery Key tidak pernah disimpan ke SQLite maupun backup.
- `PinRepositoryImpl` & `AuthController`: aktivasi PIN, verifikasi PIN, lockout progresif (5x -> 30 dtk, 8x -> 2 mnt, 10x -> 5 mnt), ganti PIN dengan verifikasi PIN lama, nonaktifkan PIN, regenerasi & pemulihan lupa PIN offline, timer auto-lock, serta `WidgetsBindingObserver` + `Listener` di `CatatLarisApp`.
- `LockScreen` interaktif (keypad sentuh + dukungan keyboard fisik + countdown lockout + modal pemulihan), tombol cepat Kunci Aplikasi di AppBar saat PIN aktif, serta `SettingsPage` lengkap (Profil Toko `store_profile`, Keamanan PIN & Auto-Lock, Metode Pembayaran kustom `payment_methods`, dan Tema Light/Dark/System).

### Added — Phase 5 (Product Management)
- `FileStorageService` (`lib/core/services/file_storage_service.dart`): salin foto produk ke folder internal `photos/` dengan path relatif portabel lintas perangkat.
- `ProductRepository` & `product_providers.dart`: CRUD Produk (dengan harga modal opsional `NULL` dan soft-delete non-destruktif), Kategori, Varian produk, dan Grup Modifier + Items, beserta pencatatan `stock_movements` stok awal secara atomik.
- `ProductsPage` 3-tab (`Produk`, `Kategori`, `Modifier & Tambahan`) dengan pencarian real-time, filter kategori/status/modal belum diisi, tabel responsif desktop/kartu mobile, dan modal form lengkap (`product_form_dialog.dart`, `category_and_modifier_dialogs.dart`).
- Pengujian menyeluruh Phase 4 & 5: `flutter analyze` **0 issues**, `flutter test` **38/38 passed** tanpa regresi.

## [0.4.0-phase6-7] - 2026-12-21

### Added — Phase 6 (Point of Sale & Payments)
- Domain & Calculator (`lib/features/pos/domain/pos_models.dart`): `OrderType` (`dine_in`/`takeaway`/`delivery`), `CheckoutPaymentMode` (`paid`/`partial`/`unpaid`), `CartItem`, `CartState`, `SaleBalanceCalculator`, dan `SaleDetailBundle`.
- `PosRepository` (`lib/features/pos/data/pos_repository.dart`): checkout atomik (`sales` + `sale_items` snapshot + `sale_item_modifiers` + `payments` + pengurangan `stock_movements` khusus produk `trackStock == true`), pemisahan penjualan vs pembayaran, serta `recordFollowUpPayment` append-only tanpa membuat transaksi penjualan baru.
- `ReceiptPdfService` (`lib/features/pos/data/receipt_pdf_service.dart`): generator struk PDF 80mm offline dengan fitur cetak/pratinjau (`Printing.layoutPdf`) dan bagikan (`Printing.sharePdf`).
- UI Kasir adaptif (`pos_page.dart` split-view desktop / mobile cart bar, `pos_variant_modifier_dialog.dart`, `pos_checkout_dialog.dart`) serta `follow_up_payment_dialog.dart` dan `transactions_page.dart`.

### Added — Phase 7 (Refund Management)
- `RefundCalculator` (`lib/features/refunds/domain/refund_models.dart`) & `RefundRepository` (`lib/features/refunds/data/refund_repository.dart`): refund penuh dan parsial berulang secara atomik dengan validasi batas qty, batas nilai transaksi, batas pembayaran diterima (PRD §6.2 Aturan 8), pembaruan sisa tagihan otomatis (Aturan 9), proteksi transaksi asal tidak dihapus, serta restock opsional ke `stock_movements` bila barang layak jual.
- `RefundDialog` (`refund_dialog.dart`) & `TransactionDetailDialog` (`transaction_detail_dialog.dart`) terintegrasi penuh dengan Riwayat Transaksi.
- Pengujian Phase 6 & 7: `flutter analyze` **0 issues**, `flutter test` **44/44 passed** tanpa regresi.

## [0.5.0-phase8-9] - 2026-12-21

### Added — Phase 8 (Financial Management & Expenses)
- `FinanceCalculator` (`lib/features/finance/domain/finance_models.dart`) & `FinanceRepository` (`lib/features/finance/data/finance_repository.dart`): pembukuan sederhana UMKM dengan pemisahan Omzet vs Pembayaran Diterima, pengurangan Omzet berdasarkan tanggal refund, perhitungan HPP berbasis snapshot (harga modal `NULL` tidak dianggap 0) beserta indikator persentase kelengkapan data modal, Laba Kotor, Pengeluaran Operasional, Estimasi Laba Bersih, Margin (`null` / "Tidak tersedia" jika omzet `<= 0`), serta Pemasukan Lain.
- `FinanceExportService` (`lib/features/finance/data/finance_export_service.dart`): ekspor laporan keuangan ke PDF A4 (`pdf`/`printing`) dan Excel `.xlsx` 3 sheet (`Ringkasan`, `Pengeluaran`, `Riwayat Keuangan`).
- `FinancePage` (`lib/features/finance/presentation/finance_page.dart`) & `ExpensesPage` (`lib/features/expenses/presentation/expenses_page.dart`): filter Hari Ini / Minggu Ini / Bulan Ini / Periode Khusus, CRUD pengeluaran operasional, catat pemasukan lain, breakdown kategori, dan buku riwayat keuangan kronologis.

### Added — Phase 9 (Inventory Management)
- `InventoryRepository` (`lib/features/inventory/data/inventory_repository.dart`): toggle pelacakan stok opsional per produk, `stock_in`, `stock_out`, `adjustment` (stok opname), pengaturan stok minimum, dan `inventory_settings`.
- `InventoryPage` (`lib/features/inventory/presentation/inventory_page.dart`): 3 tab (`Stok Produk`, `Riwayat Pergerakan`, `Pengaturan Stok`) lengkap dengan peringatan stok menipis/habis dan audit trail `stock_movements`.
- Pengujian Phase 8 & 9: `flutter analyze` **0 issues**, `flutter test` **49/49 passed** tanpa regresi.

## [0.6.0-phase10-11] - 2026-12-21

### Added — Phase 10 (Profit Calculator)
- `ProfitCalculatorEngine` (`lib/features/profit_calculator/domain/profit_calculator_models.dart`): kalkulator murni untuk Laba Produk, Margin & Markup, Rekomendasi Harga Jual dari Target Margin (validasi batas `0% <= margin < 100%`), Estimasi Keuntungan Harian/Bulanan, Break-Even Point (unit & omzet, termasuk penanganan saat BEP tidak tercapai), serta Simulasi Skenario perubahan harga & biaya.
- `ProfitCalculatorRepository` (`lib/features/profit_calculator/data/profit_calculator_repository.dart`): simpan & hapus riwayat simulasi pada tabel `profit_calculations` yang terpisah total dari laporan keuangan aktual (`sales`/`expenses`).
- `ProfitCalculatorPage` (`lib/features/profit_calculator/presentation/profit_calculator_page.dart`): 4 tab (`Laba & Margin`, `Target Harga & BEP`, `Simulasi Skenario`, `Riwayat Simulasi`), banner tegas **Mode Simulasi — Bukan Laporan Aktual**, dan prefill cepat dari katalog produk.

### Added — Phase 11 (Backup & Restore)
- `BackupManifest`, `BackupVerificationResult`, `BackupExecutionResult`, dan `AutoBackupSettings` (`lib/features/backup/domain/backup_models.dart`).
- `BackupService` (`lib/features/backup/data/backup_service.dart`):
  - Membuat snapshot SQLite bersih (`VACUUM INTO`) yang lolos `PRAGMA integrity_check` read-only + bundling foto produk (`photos/*`) + preferensi non-sensitif (`config/preferences.json`, **strictly excluding PIN, salt, hash, dan recovery key**) + `manifest.json` berisi checksum SHA-256 setiap entri dalam arsip ZIP (`.clbackup`).
  - Opsi enkripsi AES-256-GCM (`.clbackup.enc`) dengan header `CLBK` + derivasi PBKDF2-HMAC-SHA256.
  - Verifikasi ulang wajib terhadap file hasil tulis di disk (dekripsi + ZIP + `manifest.json` + SHA-256 seluruh file) sebelum mengklaim backup berhasil dan mencatatnya ke `backup_history`.
  - Restore atomik dengan pengecekan `schemaVersion`, verifikasi SHA-256 & integritas SQLite, pembersihan `-wal`/`-shm`, salinan `.rollback` otomatis bila gagal, dan reload `appDatabaseProvider`.
  - Backup otomatis saat aplikasi aktif (`runAutoBackupIfDue`) + pemangkasan retensi (`pruneOldAutoBackups`) serta hook non-blocking di `CatatLarisApp`.
- `BackupPage` (`lib/features/backup/presentation/backup_page.dart`): backup manual (lokasi default atau pilih folder via `FilePicker.pickDirectory`), toggle enkripsi AES-256-GCM, pengaturan auto-backup (1/3/7 hari), alur restore dengan dialog saran backup pengaman pra-restore terlebih dahulu (PRD §8), modal passphrase untuk arsip terenkripsi, ringkasan manifest terverifikasi, dan riwayat `backup_history`.
- Pengujian Phase 10 & 11: `flutter analyze` **0 issues**, `flutter test` **60/60 passed** tanpa regresi.

## [0.7.0-phase12-13] - 2026-12-21

### Added — Phase 12 (Feedback System)
- `FeedbackCategory`, `ConnectivityChecker`/`DeviceConnectivityChecker` (`connectivity_plus`), dan `FeedbackRemoteClient`/`SupabaseFeedbackRemoteClient` (`lib/features/feedback/domain/feedback_models.dart`): integrasi Supabase online-only yang diinisialisasi secara *lazy* dari `--dart-define=SUPABASE_URL` & `--dart-define=SUPABASE_ANON_KEY` sehingga tidak pernah menghambat modul offline.
- `FeedbackRepository` (`lib/features/feedback/data/feedback_repository.dart`): validasi ketat judul (3–160 karakter) & deskripsi (10–4000 karakter), simpan/edit/hapus draf lokal di SQLite (`feedback_drafts`), deteksi offline dengan pesan jelas, lampiran screenshot opsional, metadata versi & platform otomatis, serta kirim ulang draf saat kembali online.
- `FeedbackPage` (`lib/features/feedback/presentation/feedback_page.dart`): banner status konektivitas/konfigurasi server, formulir 5 kategori PRD (`Kritik`, `Saran`, `Keluhan`, `Laporan Bug`, `Permintaan Fitur`), pemilih screenshot opsional, serta daftar draf & riwayat pengiriman lokal.

### Added — Phase 13 (Dashboard & Reporting)
- `DashboardSnapshot`, `DailyTrendPoint`, `TopSellingProduct` (`lib/features/dashboard/domain/dashboard_models.dart`) dan `DashboardRepository` (`lib/features/dashboard/data/dashboard_repository.dart`): agregasi data riil 100% dari SQLite menggunakan `FinanceRepository` sebagai single source of truth.
- `HideFinancialAmountsController`: toggle privasi sembunyikan/tampilkan nominal Rupiah (`Rp ••••••`) yang persisten pada `app_settings`.
- `DashboardPage` (`lib/features/dashboard/presentation/dashboard_page.dart`): 6 KPI hari ini (Omzet Bersih, Pembayaran Diterima terpisah dari omzet, Total Sisa Tagihan, Pengeluaran, Estimasi Laba Bersih + banner kelengkapan data modal parsial, Peringatan Stok), grafik tren 7 hari `fl_chart`, Top 5 Produk Terlaris (net setelah refund), daftar stok menipis, dan akses cepat operasional.
- Optimasi DAO: penambahan query langsung `.get()` (`getLowStockProducts` pada `OperationsDao` dan `getExpenseCategories` pada `FinanceDao`) untuk efisiensi dan stabilitas penuh di lingkungan pengujian.
- Pengujian Phase 12 & 13: `flutter analyze` **0 issues**, `flutter test` **65/65 passed** tanpa regresi.

## [1.0.0] - 2026-12-21 — Phase 14 (Testing, QA & Release Readiness)

### Added
- Pengujian integrasi bisnis end-to-end pada `test/integration/end_to_end_business_flow_test.dart` yang memverifikasi seluruh siklus UMKM secara berkesinambungan: PIN (bebas plaintext) -> Produk (dengan foto & harga modal `NULL`) -> POS Lunas & Sebagian + Struk PDF 80mm -> Ubah Harga Master tanpa merusak snapshot historis -> Pembayaran Lanjutan hari berikutnya (bukan omzet baru) -> Refund Parsial + Restock -> Rekap Keuangan + Ekspor PDF & Excel 3 sheet -> Konsistensi Dashboard -> Backup terenkripsi AES-256-GCM (bukti bebas PIN) -> Simulasi kehilangan data -> Restore penuh 100% utuh.
- Pengujian QA navigasi penuh 11 modul (`test/integration/full_app_navigation_qa_test.dart`) pada Desktop (`1280x800`) dan Mobile (`390x844`, BottomNav + Drawer) dengan nol exception.

### Changed & Cleaned
- Menghapus kelas placeholder lama `ModuleFoundationOverview` di `lib/core/widgets/module_scaffold.dart` setelah seluruh 11 layar bisnis aktif sepenuhnya.
- Audit kode & keamanan final: nol placeholder tersisa, nol `TODO`/`FIXME`, nol kredensial/secret hardcoded di source code.
- Pembaruan menyeluruh `README.md`, `docs/IMPLEMENTATION_PLAN.md`, `docs/TESTING.md`, dan `docs/CHANGELOG.md` menandai seluruh **Phase 0 – Phase 14 Selesai (100%)**.

### Verified
- `flutter analyze`: **0 issues**
- `flutter test -r expanded`: **68 / 68 passed**
