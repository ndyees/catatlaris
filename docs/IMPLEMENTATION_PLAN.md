# Implementation Plan & Roadmap — Catat Laris

**Acuan:** [PRD Catat Laris v1.1](../prd.md) & Master Prompt Development  
**Strategi:** Pengembangan bertahap (Phase 0 – Phase 14) dengan gerbang kualitas (*Definition of Done*) di setiap fase.

---

## 1. Status Progres Fase

| Fase | Nama Fase | Status | Output Utama |
|---|---|---|---|
| **Phase 0** | Project Audit & Planning | **Done** | Audit proyek, `PROJECT_ANALYSIS.md`, `IMPLEMENTATION_PLAN.md`, `ARCHITECTURE.md`, `DATABASE_DESIGN.md`, `ERD.md`, `BUSINESS_RULES.md` |
| **Phase 1** | Foundation & Architecture | **Done** | Scaffold Flutter 3.50.3, struktur Feature-First Clean Architecture (15 modul), Riverpod 3.5, GoRouter 18.2, Theme Light/Dark resmi Catat Laris, Drift 2.36 + SQLite WAL/PRAGMA & migration harness, Logger ter-redaksi, Errors, Utils, Adaptive Shell, `flutter analyze` 0 issues, 14 tests lulus |
| **Phase 2** | UI/UX & Design System | **Done** | 10 modul komponen reusable (`PrimaryButton`, `SecondaryButton`, `AppInputField`, `AppCurrencyInputField`, `AppSearchField`, `ProductCard`, `StatisticCard`, `StatusBadge`, `AppDataTable` adaptif desktop/mobile, `AppModal`, `AppConfirmationDialog`, `AppBottomSheet`, `AppEmptyState`, `AppLoadingState`, `AppErrorState`, `AppInfoBanner`, `AppSnackbar`), App Launcher Icons Windows/Android/iOS dari `icon.png` |
| **Phase 3** | Database & Data Model | **Done** | 20 tabel wajib PRD + 3 tabel pendukung (`payment_methods`, `other_incomes`, `feedback_drafts`) di Drift, foreign keys (`ON DELETE RESTRICT` untuk histori), `CHECK` constraints, indeks performa, 4 DAO modular (`CatalogDao`, `SalesDao`, `FinanceDao`, `OperationsDao`), seed default PRD, persistensi file & `VACUUM INTO` snapshot teruji |
| **Phase 4** | Authentication & Security | **Done** | `CryptoService` (PBKDF2-HMAC-SHA256 + salt acak, AES-256-GCM, SHA-256), `SecureStorageService`, `PinRepositoryImpl` (lockout progresif 5/8/10x, verifikasi PIN lama, Kode Pemulihan offline 16 karakter), `AuthController` + timer auto-lock + lifecycle background observer, `LockScreen` (keypad + keyboard + countdown + recovery flow), `SettingsPage` lengkap (Profil Toko, Keamanan PIN, Metode Pembayaran, Tema) |
| **Phase 5** | Product Management | **Done** | `FileStorageService` (foto lokal path relatif `photos/`), `ProductRepository` (CRUD Produk, Kategori, Varian, Modifier Group & Items, harga modal opsional `NULL`, soft-delete, audit `stock_movements` stok awal), `ProductsPage` 3-tab adaptif dengan pencarian, filter kategori/status/modal kosong, dan modal form lengkap |
| **Phase 6** | Point of Sale (Kasir) | **Done** | `pos_models.dart` (`SaleBalanceCalculator`, `CartState`), `CartController`, `PosRepository` (checkout atomik + snapshot harga/modal `NULL` + pengurangan stok produk terlacak + pembayaran lanjutan tanpa transaksi baru), `ReceiptPdfService` (cetak/pratinjau/share PDF 80mm), `PosPage` split-view desktop & mobile cart sheet, `PosVariantModifierDialog`, `PosCheckoutDialog`, `FollowUpPaymentDialog`, `TransactionsPage` |
| **Phase 7** | Refund Management | **Done** | `RefundCalculator` & `RefundRepository` (refund penuh & parsial berulang, validasi batas transaksi & batas pembayaran diterima, update sisa tagihan otomatis, kebijakan restock barang layak jual ke `stock_movements`, proteksi transaksi asal tidak dihapus), `RefundDialog`, dan `TransactionDetailDialog` dengan riwayat pembayaran & refund lengkap |
| **Phase 8** | Financial Management | **Done** | `FinanceCalculator` & `FinanceRepository` (Omzet kotor/bersih, pembayaran diterima terpisah dari omzet, piutang, HPP snapshot + indikator kelengkapan modal, Laba Kotor, Pengeluaran, Pemasukan Lain, Estimasi Laba Bersih, Margin), `FinanceExportService` (PDF A4 & Excel `.xlsx` 3 sheet), `FinancePage` (filter Hari Ini/Minggu/Bulan/Khusus + ledger kronologis), dan `ExpensesPage` (CRUD Pengeluaran + filter) |
| **Phase 9** | Inventory Management | **Done** | `InventoryRepository` (toggle `track_stock`, `stock_in`, `stock_out`, `adjustment` opname, stok minimum, `inventory_settings`) & `InventoryPage` 3-tab (`Stok Produk`, `Riwayat Pergerakan`, `Pengaturan Stok`) terintegrasi penuh dengan transaksi POS & Refund |
| **Phase 10** | Profit Calculator | **Done** | `ProfitCalculatorEngine` (laba produk, margin, markup, harga jual dari target margin, estimasi harian/bulanan, BEP unit & omzet, simulasi skenario harga/biaya), `ProfitCalculatorRepository` (`profit_calculations` terpisah total dari laporan aktual), `ProfitCalculatorPage` 4-tab dengan banner disclaimer simulasi & prefill katalog |
| **Phase 11** | Backup & Restore | **Done** | `BackupService` (snapshot SQLite `VACUUM INTO` + `photos/` + `config/preferences.json` bebas PIN/recovery + `manifest.json` checksum SHA-256 + arsip ZIP + opsi enkripsi AES-256-GCM + verifikasi ulang file di disk sebelum sukses + validasi versi skema + restore atomik dengan `.rollback` + active auto-backup & retensi), hook auto-backup di `CatatLarisApp`, `BackupPage` dengan saran backup pengaman pra-restore & riwayat `backup_history` |
| **Phase 12** | Feedback System | **Done** | `FeedbackCategory`, `DeviceConnectivityChecker` (`connectivity_plus`), `SupabaseFeedbackRemoteClient` (lazy online-only via `--dart-define=SUPABASE_URL` & `SUPABASE_ANON_KEY`), `FeedbackRepository` (validasi ketat, simpan/edit/hapus draf offline SQLite `feedback_drafts`, kirim ulang draf gagal/offline), `FeedbackPage` adaptif dengan status koneksi, lampiran screenshot opsional, dan metadata versi/platform |
| **Phase 13** | Dashboard & Reporting | **Done** | `DashboardRepository` & `DashboardSnapshot` (agregasi data riil SQLite memakai `FinanceRepository` sebagai single source of truth), `HideFinancialAmountsController` (toggle privasi nominal persisten di `app_settings`), `DashboardPage` lengkap dengan 6 KPI riil hari ini, banner kelengkapan modal parsial, grafik tren 7 hari `fl_chart`, produk terlaris (net setelah refund), peringatan stok menipis, dan akses cepat operasional |
| **Phase 14** | Testing & Quality Assurance | **Done** | Pengujian integrasi end-to-end lengkap (`end_to_end_business_flow_test.dart` mencakup PIN -> Produk/Modal `NULL` -> POS Lunas/Sebagian + PDF -> Pembayaran Lanjutan -> Refund Parsial + Restock -> Finance + PDF/Excel -> Dashboard -> Backup AES-256-GCM & Restore), QA navigasi 11 modul Desktop & Mobile (`full_app_navigation_qa_test.dart`), pembersihan kode placeholder, `flutter analyze` **0 issues**, `flutter test` **68 / 68 passed**, dan finalisasi seluruh dokumentasi |

---

## 2. Urutan Implementasi & Ketergantungan Antar Modul

```text
Phase 0 (Audit & Specs)
   └── Phase 1 (Foundation: Flutter + Riverpod + GoRouter + Drift Core + Shell)
          └── Phase 2 (Design System & Reusable Components)
                 └── Phase 3 (Full Drift Schema: 23 Tables + DAOs + Seeds)
                        ├── Phase 4 (PIN Security & Store/App Settings)
                        ├── Phase 5 (Categories, Products, Variants, Modifiers)
                        │      └── Phase 9 (Inventory Core & Stock Movements)
                        │             └── Phase 6 (POS & Payments)
                        │                    └── Phase 7 (Refund Management)
                        │                           └── Phase 8 (Finance, Expenses, PDF/Excel)
                        │                                  └── Phase 13 (Dashboard Integration)
                        ├── Phase 10 (Profit Calculator)
                        ├── Phase 11 (Backup & Restore)
                        └── Phase 12 (Feedback System via Supabase)
                               └── Phase 14 (Comprehensive QA, Tests & Polish)
```

> **Catatan Urutan Cerdas:** Meskipun inventori terdaftar pada Phase 9, kontrak domain `StockService` dan tabel `stock_movements` sudah hadir sejak Phase 3 sehingga integrasi atomik pada POS (Phase 6) dan Refund (Phase 7) berjalan mulus, lalu UI manajemen inventori lengkap dibangun di Phase 9.

---

## 3. Checklist Definition of Done (Per Fitur / Fase)

Setiap fase hanya boleh ditandai **Done** apabila seluruh kriteria terpenuhi:
- [ ] Antarmuka adaptif desktop (Windows) & mobile (Android/iOS) selesai dibuat.
- [ ] Business logic mengikuti [BUSINESS_RULES.md](./BUSINESS_RULES.md) dan PRD v1.1 tanpa pelanggaran.
- [ ] Database SQLite/Drift terintegrasi dengan transaksi atomik untuk operasi terkait.
- [ ] Validasi input aktif (nominal >= 0, qty > 0, batas refund, integritas referensi).
- [ ] Tersedia loading state, empty state, error state, dan feedback aksi yang jelas.
- [ ] Pengujian unit/widget terkait lulus (`flutter test`) dan `flutter analyze` bebas error.
- [ ] Dokumentasi (`IMPLEMENTATION_PLAN.md`, `CHANGELOG.md`, `TESTING.md`) diperbarui.
