# Testing & Quality Assurance Log — Catat Laris

Dokumen ini mencatat strategi pengujian, matriks cakupan test terhadap seluruh persyaratan PRD v1.1, hasil aktual `flutter analyze` dan `flutter test`, serta kesiapan build lintas platform.

---

## 1. Piramida & Matriks Cakupan Pengujian (68 Automated Tests)

| Lapisan | File Pengujian | Cakupan Utama |
|---|---|---|
| **Database & Persistence** | `test/database/app_database_test.dart` | 20 tabel wajib PRD + 3 tabel pendukung, `PRAGMA foreign_keys = ON`, `CHECK` constraints, proteksi transaksi historis, snapshot `unitCost = NULL`, rollback atomik, persistensi close/reopen file SQLite, snapshot `VACUUM INTO` |
| **Unit — Core Utils** | `test/unit/core_utils_test.dart` | `CurrencyFormatter` (termasuk mode privasi `Rp ••••••`), `AppValidators` (modal opsional), `IdGenerator`, `DateFormatter`, `AppLogger` (redaksi otomatis secret/PIN), `Failure` mapping |
| **Unit — Auth & Security** | `test/unit/auth_security_test.dart` | PBKDF2-HMAC-SHA256 + salt acak, AES-256-GCM, Recovery Key 16 karakter, lockout progresif 5/8/10x, verifikasi PIN lama saat ganti/nonaktifkan, rotasi recovery key offline, bukti zero plaintext PIN di SQLite/SecureStorage |
| **Unit — Catalog & Files** | `test/unit/product_repository_test.dart` | CRUD Produk (harga modal opsional `NULL`), Kategori, Varian, Modifier Group & Items, soft-delete, audit `stock_movements` stok awal, path foto relatif `photos/` |
| **Unit — POS & Refund** | `test/unit/pos_and_refund_test.dart` | Checkout Lunas/Sebagian/Belum Lunas, modifier, diskon, kembalian, PDF struk 80mm, pembayaran lanjutan tanpa transaksi baru, refund penuh & parsial berulang, batas refund pada transaksi sebagian (PRD §6.2 Aturan 8 & 9), kebijakan restock |
| **Unit — Finance & Inventory** | `test/unit/finance_and_inventory_test.dart` | Pemisahan pelunasan piutang vs omzet baru, omzet bersih, HPP snapshot & kelengkapan modal `NULL`, pengeluaran, estimasi laba bersih, margin (`null` saat omzet `<= 0`), ekspor PDF A4 & Excel `.xlsx` 3 sheet, `stock_in`/`stock_out`/`adjustment`, low stock, proteksi stok negatif |
| **Unit — Calculator & Backup** | `test/unit/profit_calculator_and_backup_test.dart` | Laba produk, margin/markup, target harga jual, estimasi harian/bulanan & BEP, simulasi skenario, isolasi `profit_calculations`, round-trip Backup/Restore ZIP SQLite + foto + bukti zero PIN dalam arsip, enkripsi AES-256-GCM & deteksi tamper/passphrase salah, penolakan checksum korup & `schemaVersion` masa depan, active auto-backup & retensi |
| **Unit — Feedback & Dashboard** | `test/unit/feedback_and_dashboard_test.dart` | Validasi input Kritik & Saran, simpan draf offline lokal, retry kirim ulang ke Supabase, agregasi riil Dashboard (KPI, tren 7 hari, produk terlaris net setelah refund, stok menipis) |
| **Widget — Design System & Shell** | `test/widget/design_system_test.dart`, `test/widget_test.dart` | Komponen reusable (buttons, inputs, Rupiah formatter, cards, adaptive table, modal, states), Desktop Sidebar & Mobile BottomNav |
| **Widget — Modul Bisnis** | `test/widget/phase4_phase5_widget_test.dart`, `phase6_phase7_widget_test.dart`, `phase8_phase9_widget_test.dart`, `phase10_phase11_widget_test.dart`, `phase12_phase13_widget_test.dart` | PIN `LockScreen`, `ProductsPage` (tanpa modal), `PosPage` checkout, `TransactionsPage` + detail, `FinancePage`, `InventoryPage`, `ProfitCalculatorPage`, `BackupPage` (AES-256 & dialog saran pra-restore), `FeedbackPage` (banner offline + draf lokal), `DashboardPage` (KPI riil + `BarChart` + toggle privasi) |
| **Integration — End-to-End** | `test/integration/end_to_end_business_flow_test.dart`, `test/integration/full_app_navigation_qa_test.dart` | Alur penuh UMKM dari PIN -> Produk/Foto/Modal `NULL` -> POS Lunas & Sebagian + PDF -> Ubah Harga Master -> Pembayaran Lanjutan Hari-2 -> Refund Parsial + Restock -> Finance + PDF/Excel -> Dashboard -> Backup AES-256-GCM -> Simulasi Bencana -> Restore utuh; serta QA navigasi 11 modul Desktop (`1280x800`) & Mobile (`390x844`) bebas exception |

---

## 2. Riwayat Eksekusi Pengujian

| Fase | Tanggal | `flutter analyze` | `flutter test` | Catatan |
|---|---|---|---|---|
| Phase 0 | 2026-12-21 | Belum berlaku (pre-scaffold) | Belum berlaku | Audit lingkungan selesai; Visual Studio & Android SDK belum terpasang |
| Phase 1 | 2026-12-21 | **0 issues** (8.5s) | **14 / 14 passed** (6s) | Fondasi arsitektur, DB v1, Adaptive Shell |
| Phase 2 & 3 | 2026-12-21 | **0 issues** (9.8s) | **24 / 24 passed** (2s) | Design System reusable & 23 tabel SQLite/Drift + 4 DAO |
| Phase 4 & 5 | 2026-12-21 | **0 issues** (3.0s) | **38 / 38 passed** (8s) | Keamanan PIN + Recovery Key & Manajemen Produk/Kategori/Varian/Modifier |
| Phase 6 & 7 | 2026-12-21 | **0 issues** (5.1s) | **44 / 44 passed** (9s) | POS Kasir + Pembayaran Lanjutan + Struk PDF & Refund Penuh/Parsial |
| Phase 8 & 9 | 2026-12-21 | **0 issues** (4.5s) | **49 / 49 passed** (12s) | Pembukuan Sederhana + PDF/Excel & Manajemen Inventori |
| Phase 10 & 11 | 2026-12-21 | **0 issues** (6.0s) | **60 / 60 passed** (33s) | Kalkulator Laba/BEP & Backup/Restore ZIP + SHA-256 + AES-256-GCM |
| Phase 12 & 13 | 2026-12-21 | **0 issues** (30.6s) | **65 / 65 passed** (19s) | Kritik & Saran (Offline Draft + Supabase) & Dashboard Riil + `fl_chart` |
| **Phase 14 (Final QA)** | **2026-12-21** | **0 issues** (4.8s) | **68 / 68 passed** (24s) | +3 integration QA tests (alur bisnis end-to-end + navigasi 11 modul Desktop & Mobile), audit nol placeholder/secret, siap rilis v1.0.0 |

---

## 3. Audit Kesiapan Build Lintas Platform (`flutter doctor`)

Status toolchain pada mesin pengembangan saat ini:
- **Flutter & Dart:** `[OK]` Flutter `3.50.3` / Dart `3.14.3` — `flutter analyze` (0 issues) dan `flutter test` (68/68 passed dengan native `sqlite3` Windows).
- **Windows Desktop (`flutter build windows --release`):** Memerlukan **Visual Studio** dengan workload *Desktop development with C++* serta *Windows Developer Mode* aktif (belum terpasang pada mesin host ini).
- **Android (`flutter build apk --release` / `flutter build appbundle --release`):** Memerlukan **Android SDK** & JDK 17/21 (belum terpasang pada mesin host ini); konfigurasi `minSdk >= 23` dan launcher icon adaptif sudah siap.
- **iOS (`flutter build ios --release`):** Memerlukan **macOS + Xcode**; konfigurasi `Info.plist` (kamera, galeri, file sharing) dan ikon iOS sudah siap.
