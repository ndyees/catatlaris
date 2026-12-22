<p align="center">
  <img src="assets/images/logo.png" alt="Logo Catat Laris" width="128" />
</p>

<h1 align="center">Catat Laris</h1>

<p align="center">
  <strong>Aplikasi Kasir, Pembukuan Sederhana, dan Manajemen Usaha Offline-First untuk UMKM</strong><br />
  <em>Catat Penjualan, Pantau Keuntungan, Kembangkan Usaha.</em>
</p>

- **Versi:** `1.0.0`
- **Platform:** Windows (x64), Android (ARM64 / ARM32), dan iOS
- **Teknologi:** Flutter • Dart • Riverpod • GoRouter • SQLite (Drift) • Supabase (Khusus Masukan)
- **Buku Petunjuk Pengguna:** [Buku Petunjuk Penggunaan Catat Laris](docs/BUKU_PETUNJUK.md)

---

## 1. Deskripsi Produk

**Catat Laris** adalah aplikasi manajemen usaha lintas platform yang dirancang khusus untuk **pelaku UMKM** (warung makan, kedai kopi, bakery, katering, dan usaha makanan/minuman lainnya) agar dapat mencatat penjualan harian, memantau arus kas, dan menghitung keuntungan usaha dengan cepat tanpa bergantung pada koneksi internet.

### Fitur Utama
1. **Dashboard** - Ringkasan omzet bersih hari ini, jumlah transaksi, kas diterima, sisa tagihan, pengeluaran, estimasi laba bersih, grafik tren 7 hari terakhir, produk terlaris, peringatan stok menipis, tombol sembunyikan nominal, serta akses cepat.
2. **Kasir** - Pencatatan pesanan cepat (Dine-in, Takeaway, Delivery), pencarian & filter kategori, keranjang belanja, diskon & biaya tambahan, pembayaran **Lunas / Sebagian / Belum Lunas**, pembayaran susulan, serta cetak/bagikan struk PDF 80mm.
3. **Keuangan** - Pembukuan sederhana UMKM (Omzet kotor & bersih, kas masuk, piutang, HPP berbasis snapshot dengan harga modal opsional, laba kotor, pengeluaran, estimasi laba bersih, margin keuntungan), filter periode, serta ekspor langsung ke **PDF** dan **Excel (`.xlsx`)**.
4. **Kalkulator** - Simulasi laba produk & margin, rekomendasi harga jual target, estimasi laba harian/bulanan, Break-Even Point (BEP), dan simulasi perubahan harga/modal (terpisah dari laporan keuangan aktual).
5. **Masukan** - Pengiriman kritik, saran, keluhan, laporan bug, dan permintaan fitur ke pengembang (khusus modul ini memerlukan koneksi internet).
6. **Kelola Usaha (Modul Pendukung)** - Produk & Kategori, Riwayat Transaksi (termasuk pelunasan susulan & refund penuh/parsial), Pengeluaran, Inventori & Stok (pelacakan stok opsional per produk), Backup & Restore arsip ZIP lintas platform (dengan checksum SHA-256 & opsi enkripsi **AES-256-GCM**), serta Pengaturan (Profil Toko, Metode Pembayaran, Tema Terang/Gelap, dan Keamanan PIN 6 digit + Kode Pemulihan offline).

---

## 2. Identitas Pembuat

| Informasi | Detail |
| :--- | :--- |
| **Nama Pembuat** | Sandi Riandi |
| **GitHub** | [@ndyees](https://github.com/ndyees) |
| **Repositori** | [https://github.com/ndyees/catatlaris](https://github.com/ndyees/catatlaris) |
| **Email** | sandi03riandi@gmail.com |

---

## 3. Alur Program

Secara garis besar, seluruh data operasional Catat Laris disimpan secara lokal di database SQLite pada perangkat (**Offline-First**). Koneksi internet hanya digunakan pada menu **Masukan**.

```mermaid
flowchart TD
    A["Buka Aplikasi Catat Laris"] --> B{"PIN Aktif?"}
    B -- "Ya" --> C["Layar Kunci PIN (6 Digit / Kode Pemulihan)"]
    C --> D{"Nama Toko Sudah Diisi?"}
    B -- "Tidak" --> D
    D -- "Belum (Pengguna Baru)" --> E["Setup Awal: Isi Nama Toko"]
    E --> F["Dashboard Utama"]
    D -- "Sudah" --> F

    F --> G["Menu Utama"]
    F --> H["Kelola Usaha"]

    G --> G1["Kasir (POS) -> Keranjang -> Bayar Lunas/Sebagian/Belum Lunas -> Struk PDF"]
    G --> G2["Keuangan -> Ringkasan Laba/Kas/Piutang -> Ekspor PDF & Excel"]
    G --> G3["Kalkulator -> Laba, Margin, Harga Target, BEP & Simulasi"]
    G --> G4["Masukan (Online) -> Kirim Kritik/Saran ke Server"]

    H --> H1["Produk & Kategori -> Tambah/Edit Menu, Harga, Modal Opsional, Foto"]
    H --> H2["Riwayat Transaksi -> Lihat Struk, Bayar Sisa Tagihan, Refund Penuh/Parsial"]
    H --> H3["Pengeluaran -> Catat Biaya Operasional per Kategori"]
    H --> H4["Inventori & Stok -> Tambah/Kurangi/Opname & Riwayat Pergerakan"]
    H --> H5["Backup & Restore -> Arsip ZIP + SHA-256 + AES-256 (Lintas Platform)"]
    H --> H6["Pengaturan -> Profil Toko, Metode Bayar, PIN & Auto-Lock, Tema"]
```

### Ringkasan Alur Operasional Harian
1. **Persiapan Awal:** Pengguna baru mengisi **Nama Toko**, lalu menambahkan **Kategori** dan **Produk** pada menu **Produk & Kategori**.
2. **Transaksi Kasir:** Saat ada pembeli, pilih menu di **Kasir**, atur jumlah/diskon/catatan, pilih tipe pesanan dan metode pembayaran, lalu selesaikan transaksi (Lunas, Sebagian, atau Belum Lunas). Stok otomatis berkurang untuk produk yang melacak stok.
3. **Pelunasan & Refund:** Transaksi yang belum lunas dapat dilunasi sebagian/penuh dari **Riwayat Transaksi** tanpa membuat penjualan baru. Pengembalian barang/dana (refund penuh atau parsial) otomatis menyesuaikan laporan penjualan dan stok.
4. **Pemantauan & Laporan:** Catat biaya harian di **Pengeluaran**, pantau performa di **Dashboard**, lalu cek ringkasan laba & ekspor laporan PDF/Excel di **Keuangan**.
5. **Keamanan & Cadangan Data:** Aktifkan **PIN** di **Pengaturan** dan lakukan **Backup** berkala di **Backup & Restore**. File `.clbackup` / `.clbackup.enc` dapat di-restore lintas perangkat (Windows ↔ Android ↔ iOS).

---

## 4. Cara Instalasi

### A. Untuk Pengguna Umum (File Rilis Siap Pakai)

Unduh file instalasi terbaru dari halaman **GitHub Releases**:  
 `https://github.com/ndyees/catatlaris/releases`

#### 1. Windows (64-bit)
1. Unduh file **`CatatLaris-Setup-1.0.0-windows-x64.exe`**.
2. Klik dua kali file installer tersebut.
   - Jika muncul peringatan *Windows protected your PC (SmartScreen)*, klik **More info** → **Run anyway**.
3. Ikuti langkah instalasi hingga selesai (opsi shortcut Desktop tersedia).
4. Buka **Catat Laris** dari Start Menu atau Desktop.
5. Untuk menghapus aplikasi di kemudian hari: buka **Settings → Apps → Installed apps → Catat Laris → Uninstall**.

#### 2. Android
1. Unduh file **`CatatLaris-1.0.0-android-arm64.apk`** (disarankan untuk hampir semua HP Android modern; gunakan `android-arm32.apk` hanya untuk HP 32-bit lama).
2. Buka file `.apk` dari File Manager di HP Anda.
3. Jika diminta izin *Install unknown apps / Sumber tidak dikenal*, aktifkan izin untuk File Manager/Browser Anda.
4. Ketuk **Install**, lalu buka aplikasi **Catat Laris**.

#### 3. iOS (iPhone / iPad)
1. File `.ipa` iOS dapat dihasilkan melalui **GitHub Actions** (`Build iOS (Catat Laris)` pada tab **Actions** repositori ini) yang berjalan di server macOS.
2. Untuk pengujian/instalasi pribadi: tanda tangani file `CatatLaris-1.0.0-ios-unsigned.ipa` menggunakan **Xcode**, **AltStore**, atau **Sideloadly**.
3. Untuk distribusi publik: arsipkan dan unggah melalui **Xcode / App Store Connect** menggunakan akun Apple Developer.

---

### B. Untuk Pengembang (Menjalankan & Build dari Source Code)

#### Prasyarat
- **Flutter SDK** `3.50.3` (Dart `3.14.3`)
- **Windows:** Visual Studio (workload *Desktop development with C++*) + *Windows Developer Mode* + Inno Setup 6 (untuk installer `.exe`)
- **Android:** Android Studio / Android SDK + JDK 17/21
- **iOS:** macOS + Xcode + CocoaPods

#### Langkah Setup Lokal
```powershell
# 1. Clone repositori
git clone https://github.com/ndyees/catatlaris.git
cd catatlaris

# 2. Pasang dependensi
flutter pub get

# 3. (Opsional) Siapkan konfigurasi Supabase untuk modul Masukan
Copy-Item env.example.json env.local.json
# Isi SUPABASE_URL dan SUPABASE_ANON_KEY di dalam env.local.json

# 4. Jalankan analisis & seluruh pengujian otomatis (70 test)
flutter analyze
flutter test

# 5. Jalankan aplikasi di Windows atau Android
flutter run -d windows --dart-define-from-file=env.local.json
flutter run -d android --dart-define-from-file=env.local.json
```

#### Perintah Build Rilis
```powershell
# Android APK ringkas per arsitektur (arm64 ~26 MB, arm32 ~25 MB)
flutter build apk --release --split-per-abi --dart-define-from-file=env.local.json

# Windows Desktop Release
flutter build windows --release --dart-define-from-file=env.local.json

# Installer Windows (.exe) via Inno Setup 6
ISCC.exe installer\windows\catat_laris_setup.iss

# iOS Release (dijalankan di macOS dengan Xcode)
flutter build ios --release --dart-define-from-file=env.local.json
```

---

## 5. Panduan & Dokumentasi Lengkap

- 📘 **[Buku Petunjuk Penggunaan Aplikasi (User Manual)](docs/BUKU_PETUNJUK.md)** - Panduan lengkap langkah demi langkah untuk pengguna UMKM.
- 📋 [PRD Catat Laris v1.1](prd.md)
- 🏗️ [Arsitektur Aplikasi](docs/ARCHITECTURE.md)
- 🗄️ [Rancangan Database](docs/DATABASE_DESIGN.md) & [ERD](docs/ERD.md)
- 📐 [Aturan Bisnis Inti](docs/BUSINESS_RULES.md)
- ✅ [Laporan Pengujian & QA](docs/TESTING.md)
- 📝 [Changelog](docs/CHANGELOG.md)
