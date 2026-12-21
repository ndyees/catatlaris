# Catat Laris

**Aplikasi Kasir (POS), Pembukuan Sederhana, dan Manajemen Usaha Offline-First untuk UMKM Kuliner**  
*Catat Penjualan, Pantau Keuntungan, Kembangkan Usaha.*

---

## Fitur Utama (Berdasarkan PRD v1.1)

1. **Dashboard:** Ringkasan omzet hari ini, jumlah transaksi, pembayaran diterima, sisa tagihan, pengeluaran, estimasi keuntungan, produk terlaris, peringatan stok minimum, dan toggle privasi nominal.
2. **Kasir (Point of Sale):** Katalog cepat dengan kategori, pencarian, varian & modifier, diskon item/transaksi, biaya tambahan, dine-in/takeaway/delivery, pembayaran **Lunas / Belum Lunas / Sebagian**, pembayaran lanjutan, cetak/bagikan struk, dan riwayat transaksi.
3. **Rekap Keuangan:** Pembukuan sederhana UMKM (Omzet kotor & bersih, HPP berbasis snapshot dengan indikator kelengkapan modal opsional, Laba Kotor, Pengeluaran, Estimasi Laba Bersih, Margin), filter periode, serta ekspor **PDF** dan **Excel (.xlsx)**.
4. **Kalkulator Laba:** Simulasi laba per produk, margin, harga jual target, estimasi laba harian, dan Break-Even Point (BEP) yang terpisah dari data aktual.
5. **Kritik & Saran:** Draf tersimpan lokal dan pengiriman online via Supabase (hanya modul ini yang membutuhkan koneksi internet).
6. **Modul Pendukung:** Manajemen Produk & Kategori, Refund Penuh & Parsial, Manajemen Inventori Opsional, Keamanan PIN + Auto-Lock + Recovery Key, serta Backup & Restore ZIP (dengan opsi enkripsi **AES-256-GCM**).

---

## Stack Teknologi

- **Framework:** Flutter `3.50.3` & Dart `3.14.3`
- **Platform:** Windows (Desktop), Android, iOS
- **Arsitektur:** Feature-First + Clean Architecture
- **State Management:** Riverpod (`flutter_riverpod`)
- **Routing:** GoRouter (`go_router`)
- **Database Lokal:** SQLite + Drift ORM (`drift`, `sqlite3`)
- **Keamanan:** `flutter_secure_storage`, `cryptography` (PBKDF2-HMAC-SHA256 & AES-256-GCM)
- **Ekspor & Arsip:** `pdf`, `printing`, `excel`, `archive`
- **Backend Kritik & Saran:** Supabase (`supabase_flutter`, via `--dart-define`)

---

## Dokumentasi Proyek

- [PRD Catat Laris v1.1](prd.md)
- [Analisis Proyek & Audit Lingkungan](docs/PROJECT_ANALYSIS.md)
- [Rencana Implementasi & Roadmap](docs/IMPLEMENTATION_PLAN.md)
- [Arsitektur Aplikasi](docs/ARCHITECTURE.md)
- [Rancangan Database](docs/DATABASE_DESIGN.md)
- [Entity Relationship Diagram (ERD)](docs/ERD.md)
- [Aturan Bisnis Inti](docs/BUSINESS_RULES.md)
- [Laporan Pengujian & QA](docs/TESTING.md)
- [Changelog](docs/CHANGELOG.md)

---

## Menjalankan Proyek Secara Lokal

### Prasyarat
- Flutter SDK `>= 3.50.0` (di mesin dev saat ini berada di `C:\Users\Sandi Riandi\develop\flutter_windows_3.50.3-stable\flutter\bin` — disarankan ditambahkan ke Environment Variable `PATH`).
- Untuk build **Windows Desktop**: Visual Studio dengan workload *Desktop development with C++*.
- Untuk build **Android**: Android Studio / Android SDK + JDK 17/21.
- Untuk build **iOS**: macOS + Xcode.

### Perintah Dasar (PowerShell)

```powershell
# Jika Flutter belum ada di PATH:
$env:PATH = "C:\Users\Sandi Riandi\develop\flutter_windows_3.50.3-stable\flutter\bin;$env:PATH"

flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
```

### Konfigurasi Opsional Supabase (Kritik & Saran)

Jangan pernah menuliskan kredensial Supabase di dalam source code. Gunakan `--dart-define` saat menjalankan atau build:

```powershell
flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY
```
