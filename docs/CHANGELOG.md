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
