# Testing & Quality Assurance Log — Catat Laris

Dokumen ini mencatat strategi pengujian, cakupan test, serta hasil aktual `flutter analyze` dan `flutter test` pada setiap fase pengembangan.

---

## 1. Piramida Pengujian

1. **Unit Tests (`test/unit/`):**
   - Formatter Rupiah & tanggal, validator input, ID/invoice generator.
   - Kriptografi PIN (PBKDF2-HMAC-SHA256) & AES-256-GCM Backup.
   - Kalkulasi POS, pembayaran lunas/belum lunas/sebagian, pembayaran lanjutan, kembalian.
   - Kalkulasi Refund penuh & parsial (termasuk batas pada transaksi belum lunas/sebagian).
   - Kalkulasi Pembukuan Sederhana (Omzet, HPP snapshot & kelengkapan modal, Laba Kotor, Estimasi Laba Bersih, Margin).
   - Kalkulator Laba & BEP.
   - Integrasi stok & `stock_movements`.
2. **Database Integration Tests (`test/database/`):**
   - Inisialisasi SQLite in-memory via Drift, `PRAGMA foreign_keys = ON`, migrasi, transaksi atomik, dan persistensi data.
3. **Widget Tests (`test/widget/`):**
   - Adaptive shell (desktop & mobile breakpoints), Design System components, Dashboard, Kasir, Form Produk, Riwayat Transaksi, Rekap Keuangan, PIN Lock Screen.
4. **End-to-End Flow Integration Tests (`test/integration/`):**
   - Checkout -> Pembayaran Lanjutan -> Refund -> Rekap Keuangan -> Backup & Restore.

---

## 2. Riwayat Eksekusi Pengujian

*(Akan diperbarui otomatis setelah Phase 1 dan setiap fase berikutnya selesai dijalankan.)*

| Fase | Tanggal | `flutter analyze` | `flutter test` | Catatan |
|---|---|---|---|---|
| Phase 0 | 2026-12-21 | Belum berlaku (pre-scaffold) | Belum berlaku | Audit lingkungan selesai; Visual Studio & Android SDK belum terpasang |
| Phase 1 | 2026-12-21 | **0 issues** (8.5s) | **14 / 14 passed** (6s) | 9 unit tests (`core_utils_test`), 3 SQLite/Drift DB tests (`app_database_test`), 2 adaptive shell widget tests (`widget_test`, desktop 1280px & mobile 390px) |
| Phase 2 & 3 | 2026-12-21 | **0 issues** (9.8s) | **24 / 24 passed** (2s) | 9 unit tests (`core_utils_test`), 7 full-schema/FK/CHECK/snapshot/atomic-rollback/file-persistence DB tests (`app_database_test`), 6 Design System widget tests (`design_system_test`), 2 adaptive shell widget tests (`widget_test`) |
| Phase 4 & 5 | 2026-12-21 | **0 issues** (3.0s) | **38 / 38 passed** (8s) | +7 crypto & PIN security tests (`auth_security_test`: PBKDF2, AES-256-GCM, lockout 5x, change/disable, recovery key rotation), +5 product/category/variant/modifier & file storage tests (`product_repository_test`), +2 widget tests (`phase4_phase5_widget_test`: LockScreen & ProductsPage tanpa harga modal) |
| Phase 6 & 7 | 2026-12-21 | **0 issues** (5.1s) | **44 / 44 passed** (9s) | +4 POS/Payment/Refund/PDF tests (`pos_and_refund_test`: Lunas + modifier + kembalian + stok + PDF 80mm, Belum Lunas + Sebagian + pembayaran lanjutan tanpa penjualan baru, refund parsial berulang + restock policy, validasi batas refund transaksi sebagian), +2 widget tests (`phase6_phase7_widget_test`: checkout POS end-to-end & detail Riwayat Transaksi) |
| Phase 8 & 9 | 2026-12-21 | **0 issues** (4.5s) | **49 / 49 passed** (12s) | +3 Finance/Export/Inventory tests (`finance_and_inventory_test`: pemisahan pelunasan piutang vs omzet baru, rumus HPP snapshot & kelengkapan modal `NULL`, refund, pengeluaran, margin, validasi PDF & Excel `.xlsx` 3 sheet, serta `stock_in`/`stock_out`/`adjustment`/low-stock/block-negative-stock), +2 widget tests (`phase8_phase9_widget_test`: `FinancePage` & `InventoryPage`) |
| Phase 10 & 11 | 2026-12-21 | **0 issues** (6.0s) | **60 / 60 passed** (33s) | +9 unit/integration tests (`profit_calculator_and_backup_test`: laba/margin/markup, target harga jual, estimasi harian/bulanan & BEP, simulasi skenario, isolasi `profit_calculations`, round-trip backup & restore file SQLite + foto + bukti zero-PIN dalam arsip, enkripsi AES-256-GCM & deteksi tamper/passphrase salah, penolakan checksum rusak & `schemaVersion` masa depan, auto-backup & retensi), +2 widget tests (`phase10_phase11_widget_test`: `ProfitCalculatorPage` & `BackupPage` termasuk dialog saran backup pra-restore) |
| Phase 12 & 13 | 2026-12-21 | **0 issues** (30.6s) | **65 / 65 passed** (19s) | +3 unit/DB tests (`feedback_and_dashboard_test`: validasi input, simpan draf offline saat tanpa internet, retry kirim ulang ke Supabase saat online/pulih, serta agregasi Dashboard riil: omzet bersih vs pembayaran diterima, piutang, pengeluaran, modal parsial `NULL`, tren 7 hari, produk terlaris net setelah refund, dan stok menipis), +2 widget tests (`phase12_phase13_widget_test`: `FeedbackPage` mode offline + draf lokal, `DashboardPage` KPI riil + `BarChart` + toggle privasi `Rp ••••••`) |
