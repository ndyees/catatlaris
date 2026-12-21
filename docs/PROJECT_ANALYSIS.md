# Project Analysis — Catat Laris

**Tanggal Audit:** 21 Desember 2026  
**Acuan Utama:** [PRD Catat Laris v1.1](../prd.md)  
**Lokasi Workspace:** `c:\Users\Sandi Riandi\Documents\CatatLaris`

---

## 1. Kondisi Awal Proyek

Hasil pemeriksaan direktori workspace menunjukkan bahwa proyek **masih berupa greenfield (belum memiliki scaffold Flutter maupun kode sumber)**:

| Item | Status | Keterangan |
|---|---|---|
| `prd.md` | Ada (24.7 KB) | Dokumen PRD Catat Laris versi 1.1 (810 baris) |
| `icon.png` | Ada (1.18 MB) | Logo resmi Catat Laris (cash register + grafik batang naik, warna Warm Cream `#FFF0D8`, Dark Brown `#542A18`, Coffee Brown `#87451F`, Caramel `#C77A36`) |
| `pubspec.yaml` | Belum ada | Perlu inisialisasi proyek Flutter baru |
| `lib/`, `test/` | Belum ada | Akan dibangun menggunakan Feature-First + Clean Architecture |
| Konfigurasi Platform (`windows/`, `android/`, `ios/`) | Belum ada | Akan dibuat melalui `flutter create --platforms=windows,android,ios` |
| Repositori Git lokal | Belum ada di folder proyek | **Catatan penting:** Terdeteksi repositori `.git` di direktori induk (`C:\Users\Sandi Riandi\`). Jangan memodifikasi git induk; disarankan membuat `.git` tersendiri di dalam folder `CatatLaris` bila version control proyek diinginkan. |

---

## 2. Audit Lingkungan Flutter & Dart

| Komponen | Hasil Audit | Status |
|---|---|---|
| **Flutter SDK** | `3.50.3` (channel `stable`, rev `493b58a7f9`, rilis 2026-12-10) | Terpasang |
| **Lokasi Flutter SDK** | `C:\Users\Sandi Riandi\develop\flutter_windows_3.50.3-stable\flutter\bin` | **Tidak terdaftar di `PATH` sistem/user** |
| **Dart SDK** | `3.14.3` | Terpasang |
| **DevTools** | `2.61.0` | Terpasang |
| **OS Host** | Windows 11 (Version 10.0.26300.9974, locale `en-ID`) | Siap |
| **Visual Studio (C++ Desktop Workload)** | **Tidak terpasang** | **Menghambat build native Windows lokal** |
| **Windows Developer Mode (Symlinks)** | **Belum aktif** (terdeteksi saat `flutter pub get`) | Diperlukan oleh Flutter plugin symlinks pada build Windows (`start ms-settings:developers`) |
| **Android SDK / Android Studio** | **Tidak terpasang** (`ANDROID_HOME` kosong) | **Menghambat build APK/AAB Android lokal** |
| **Java Runtime** | Oracle Java 8 di PATH lebih awal + Eclipse Adoptium JRE 21 terpasang | Perlu JDK 17/21 di depan PATH saat build Android |
| **iOS Toolchain (Xcode)** | Tidak tersedia di Windows | Memerlukan macOS/Xcode atau CI macOS untuk build iOS |
| **MinGW GCC & CMake** | GCC 15.2.0 + CMake 4.1.0 (`winlibs`) | Tersedia |
| **Konektivitas `pub.dev`** | Aktif dan dapat diakses | Siap |
| **Native Assets Flag** | `enable-native-assets` aktif secara default di Flutter 3.50.3 | Mendukung paket `sqlite3` v3.x modern |

### Dampak Audit Lingkungan
1. **Pengembangan & Pengujian Inti Tidak Terhambat:** `flutter pub get`, `dart run build_runner build`, `flutter analyze`, dan `flutter test` (unit test, widget test, serta integration test database SQLite in-memory/file lokal) dapat dijalankan sepenuhnya di mesin ini dengan menambahkan path Flutter SDK pada sesi terminal.
2. **Build Biner Native Platform Memerlukan Toolchain Tambahan:**
   - Untuk `flutter build windows` / `flutter run -d windows`: perlu memasang **Visual Studio** dengan workload *Desktop development with C++*.
   - Untuk `flutter build apk` / emulator Android: perlu memasang **Android Studio / Android SDK** dan mengatur `JAVA_HOME` ke JDK 17/21.
   - Untuk `flutter build ios`: perlu mesin macOS dengan **Xcode** (namun seluruh konfigurasi `ios/Runner/Info.plist`, permission, dan kode Dart tetap dijaga 100% kompatibel).

---

## 3. Audit Dependensi & Kompatibilitas (Terverifikasi `pub.dev`)

Seluruh paket di bawah telah diverifikasi versi terbaru, dukungan SDK Dart `3.14.3`, serta kompatibilitas lintas dependensi:

### Dependencies (Runtime)
| Paket | Versi Target | Fungsi | Catatan Kompatibilitas |
|---|---|---|---|
| `flutter_riverpod` | `^3.5.0` | State management | Kompatibel Dart 3.14 |
| `riverpod_annotation` | `^4.0.8` | Anotasi provider Riverpod | Sinkron dengan `riverpod_generator ^4.0.10` |
| `go_router` | `^18.2.1` | Declarative routing & auth guard | Mendukung `StatefulShellRoute` |
| `drift` | `^2.36.0` | ORM & query builder SQLite type-safe | Mendukung migration, transaksi atomik, WAL |
| `sqlite3` | `^3.9.3` | Binding SQLite native via Dart hooks | Menggantikan `sqlite3_flutter_libs` yang sudah berstatus `0.6.0+eol` |
| `freezed_annotation` | `^3.1.0` | Immutable data models & unions | Kompatibel `freezed ^4.0.3` |
| `json_annotation` | `^4.12.0` | Serialisasi JSON (manifest backup, feedback) | Sinkron dengan `json_serializable ^6.15.2` |
| `shared_preferences` | `^2.5.6` | Konfigurasi non-sensitif ringan | Lintas Windows, Android, iOS |
| `flutter_secure_storage` | `^11.2.0` | Penyimpanan aman hash PIN, salt, & recovery key | Menggunakan Windows Credential/DPAPI, Android Keystore, iOS Keychain |
| `path_provider` | `^2.1.7` | Direktori aplikasi, database, foto, backup | Lintas Windows, Android, iOS |
| `path` | `^1.9.1` | Manipulasi path lintas OS | Stabil |
| `file_picker` | `^13.6.3` | Pilih lokasi simpan/buka file backup | Lintas Windows, Android, iOS |
| `image_picker` | `^1.2.4` | Ambil/pilih foto produk & screenshot feedback | Lintas Windows, Android, iOS |
| `pdf` | `^3.12.0` | Pembuatan dokumen struk & laporan PDF | Dikunci `^3.12.0` (`xml ^6.x`) agar kompatibel dengan `excel ^4.0.6` tanpa override |
| `printing` | `^5.14.3` | Preview, print, & share PDF | Sinkron dengan `pdf ^3.12.0`, lintas Windows, Android, iOS |
| `excel` | `^4.0.6` | Ekspor laporan keuangan ke `.xlsx` | **Mengunci `archive: ^3.6.1`** |
| `archive` | `^3.6.1` | Arsip ZIP untuk backup & restore | **Dipilih `^3.6.1` agar tidak konflik dengan `excel ^4.0.6`** |
| `fl_chart` | `^1.3.2` | Grafik dashboard & laporan keuangan | Performa tinggi |
| `uuid` | `^4.7.0` | Primary key UUID v4 untuk seluruh tabel | Sesuai PRD §10.3 |
| `intl` | `^0.20.3` | Format Rupiah (`id_ID`) dan tanggal lokal | Sesuai PRD §4.1 |
| `supabase_flutter` | `^2.18.5` | Pengiriman modul Kritik & Saran (online-only) | Diinisialisasi kondisional via `--dart-define`, tidak menghalangi offline boot |
| `connectivity_plus` | `^7.3.2` | Deteksi status koneksi untuk Kritik & Saran | Offline-first friendly |
| `share_plus` | `^13.3.1` | Berbagi struk & ekspor file | Mendukung mobile & desktop |
| `cryptography` | `^2.9.0` | PBKDF2-HMAC-SHA256 (PIN) & AES-256-GCM (Backup) | Implementasi kriptografi teraudit lintas platform |
| `crypto` | `^3.0.8` | SHA-256 checksum manifest backup | Pure Dart |
| `lucide_icons_flutter` | `^4.0.5` | Ikon vektor konsisten (stroke uniform) | Offline-safe, tanpa emoji sebagai ikon |

### Dev Dependencies
| Paket | Versi Target | Fungsi |
|---|---|---|
| `build_runner` | `^2.17.2` | Runner code generation |
| `drift_dev` | `^2.36.0` | Code generator tabel & DAO Drift |
| `freezed` | `^4.0.3` | Code generator model immutable |
| `json_serializable` | `^6.15.2` | Code generator JSON |
| `riverpod_generator` | `^4.0.10` | Code generator Riverpod |
| `flutter_lints` | `^6.0.0` | Aturan lint standar Flutter |
| `mocktail` | `^1.0.5` | Mocking unit & widget test |
| `flutter_launcher_icons` | `^0.14.4` | Generasi app icon Windows, Android, iOS dari `icon.png` |

---

## 4. Analisis Potensi Masalah Lintas Platform

| Area | Windows | Android | iOS | Strategi Mitigasi |
|---|---|---|---|---|
| **SQLite Native Library** | Membutuhkan `sqlite3.dll` / native assets hook | Bundled via `sqlite3` native assets | Bundled via `sqlite3` / system libsqlite3 | Gunakan `drift` + `sqlite3 ^3.9.3` (native assets) tanpa `sqlite3_flutter_libs` yang EOL; uji pada `flutter test` sejak Phase 1 |
| **Secure Storage** | Windows Credential Manager / DPAPI (terkadang perlu Visual Studio runtime saat build) | Android EncryptedSharedPreferences / Keystore (`minSdk >= 23`) | Keychain (`KeychainAccessibility.first_unlock`) | Abstraksi melalui `SecureStorageService` dengan fallback test in-memory untuk unit/widget test |
| **File Picker & Path** | Path backslash `\`, izin folder user bebas | Scoped Storage (Android 11+), URI content | App Sandbox + Files app (`UIDocumentPicker`) | Selalu gunakan `package:path` (`p.join`), salin foto ke direktori internal `app_photos/`, dan simpan path relatif di DB agar portable saat Restore lintas perangkat |
| **Image Picker** | Mendukung galeri file; kamera terbatas | Membutuhkan permission kamera/galeri | Membutuhkan `NSCameraUsageDescription` & `NSPhotoLibraryUsageDescription` di `Info.plist` | Konfigurasi permission manifest sejak awal + fallback `file_picker` jika kamera tidak tersedia di desktop |
| **Offline Font Rendering** | Tanpa akses internet, `google_fonts` runtime fetch akan gagal | Sama | Sama | Gunakan font lokal terbundel atau tipografi sistem + `FontFeature.tabularFigures()` agar 100% offline-ready |
| **Backup & Restore DB Lock** | Windows mengunci file `.sqlite` yang sedang terbuka (tidak bisa overwrite saat open) | Lock lebih longgar namun rentan korup jika WAL belum di-checkpoint | Sama | Gunakan `VACUUM INTO` untuk backup aman, dan **tutup `AppDatabase` sepenuhnya** sebelum mengganti file DB saat restore, lalu buka ulang melalui Riverpod provider refresh |

---

## 5. Klarifikasi & Keputusan Teknis dari Analisis PRD v1.1

Berdasarkan analisis mendalam terhadap PRD v1.1, beberapa area membutuhkan keputusan teknis eksplisit agar tidak terjadi ambiguitas saat implementasi:

1. **Tabel Tambahan Pendukung PRD (di luar 20 tabel eksplisit §10.1):**
   - `payment_methods`: mendukung PRD §4.2 ("Metode pembayaran lainnya yang dapat dikonfigurasi") secara terstruktur.
   - `other_incomes`: mendukung PRD §4.4.1 ("Kategori pemasukan: Penjualan, Penerimaan pembayaran tagihan, Pemasukan lain") tanpa mencemari tabel `sales` (omzet penjualan).
   - `feedback_drafts`: mendukung PRD §4.6 ("Draf masukan dapat disimpan secara lokal sebelum dikirim" & "Status pengiriman").
   - Seluruh 20 tabel wajib pada PRD §10.1 tetap diimplementasikan dengan nama tabel persis sesuai PRD.
2. **Penyesuaian Refund pada Transaksi Belum Lunas / Sebagian (PRD §6.2 Aturan 8 & 9):**
   - Memisahkan `sales_adjustment_amount` (nilai barang/transaksi yang direfund/dibatalkan, mengurangi omzet & tagihan) dan `cash_refund_amount` (uang yang benar-benar dikembalikan ke pelanggan, wajib `<= paid_amount - previous_cash_refunded`).
   - Sisa tagihan dihitung secara deterministik: `remaining_balance = max(0, (total_amount - total_sales_adjustment) - (paid_amount - total_cash_refund))`.
3. **Pemulihan Lupa PIN Offline (PRD §5.1 Aturan 6):**
   - Saat aktivasi PIN, sistem membuat **Kode Pemulihan 16 karakter** (`XXXX-XXXX-XXXX-XXXX`) berbasis `Random.secure()`. Kode ini ditampilkan sekali agar dicatat pemilik usaha dan disimpan dalam bentuk hash PBKDF2 terpisah di `flutter_secure_storage` (tidak masuk backup).
4. **Konfigurasi Supabase Tanpa Hardcoded Secret:**
   - Kredensial `SUPABASE_URL` dan `SUPABASE_ANON_KEY` dibaca melalui `String.fromEnvironment(...)` (`--dart-define`). Jika belum dikonfigurasi, modul Kritik & Saran tetap berfungsi untuk menyimpan draf lokal dan menampilkan pesan konfigurasi yang jelas tanpa mengganggu modul offline.

---

## 6. Identifikasi Risiko Teknis & Mitigasi

| No | Risiko | Dampak | Mitigasi |
|---|---|---|---|
| R1 | Visual Studio & Android SDK belum terpasang di mesin dev | Tidak bisa menjalankan `flutter build windows` / `flutter build apk` secara lokal saat ini | Pastikan seluruh kode bersih di `flutter analyze`, uji menyeluruh via `flutter test` (unit, widget, integration DB), dan dokumentasikan panduan setup toolchain |
| R2 | Konflik `excel` vs `archive` v4 | Kegagalan `flutter pub get` | Kunci `archive: ^3.6.1` yang kompatibel penuh dengan `excel: ^4.0.6` |
| R3 | File lock SQLite di Windows saat proses Restore | Gagal menimpa database atau korup WAL | Tutup koneksi DB melalui controller Riverpod, gunakan staging temp folder + rollback otomatis bila verifikasi pasca-restore gagal |
| R4 | Kesalahan pembulatan / floating point pada nominal Rupiah | Selisih laporan keuangan & kembalian | Seluruh nominal Rupiah disimpan dan dihitung sebagai **`int`** (integer); `double` hanya dipakai untuk persentase margin dan unit BEP |
| R5 | Harga modal kosong dianggap `0` | Laba kotor/bersih tampak terlalu tinggi (menyesatkan UMKM) | Snapshot `unit_cost` bertipe nullable `int?`; laporan menampilkan indikator persentase kelengkapan data modal secara eksplisit |
| R6 | Foto produk putus setelah Restore di perangkat berbeda | Gambar produk rusak setelah pindah HP/PC | Simpan foto ke folder internal `photos/` dan catat **path relatif** di SQLite; backup menyertakan seluruh folder `photos/` |
| R7 | Kebocoran PIN pada file backup atau log | Risiko keamanan aplikasi | Hash PIN disimpan eksklusif di `flutter_secure_storage`, dikecualikan dari backup, dan `AppLogger` menyaring kata kunci sensitif |
| R8 | Path Flutter tidak ada di environment `PATH` | Developer harus mengetik path penuh | Dokumentasikan instruksi penambahan PATH Windows di `README.md` |
