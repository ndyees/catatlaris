# Software Architecture — Catat Laris

**Pola Utama:** Feature-First + Clean Architecture  
**Pendekatan:** Offline-First / Local-First  
**Target Platform:** Windows (Desktop), Android (Mobile), iOS (Mobile)

---

## 1. Gambaran Arsitektur Berlapis

```mermaid
flowchart TD
    subgraph Presentation["Presentation Layer (Flutter UI + Riverpod Controllers)"]
        UI["Adaptive Screens & Reusable Widgets"]
        CTRL["AsyncNotifier / Notifier Controllers"]
    end

    subgraph Domain["Domain Layer (Pure Dart Business Logic)"]
        ENT["Freezed Entities & Value Objects"]
        CALC["Financial / Refund / BEP Calculators"]
        REPO_IF["Repository Interfaces"]
    end

    subgraph Data["Data Layer (Persistence & External Services)"]
        REPO_IMPL["Repository Implementations"]
        DRIFT["Drift ORM (SQLite WAL + Transactions)"]
        SEC["Flutter Secure Storage (PIN / Recovery Hash)"]
        FS["Local File System (Photos, PDF/XLSX, ZIP Backups)"]
        SUPA["Supabase Client (Feedback Online Only)"]
    end

    UI --> CTRL
    CTRL --> ENT
    CTRL --> CALC
    CTRL --> REPO_IF
    REPO_IMPL -. implements .-> REPO_IF
    REPO_IMPL --> DRIFT
    REPO_IMPL --> SEC
    REPO_IMPL --> FS
    REPO_IMPL --> SUPA
```

---

## 2. Prinsip Desain Arsitektur

1. **Feature-First Modularity:** Setiap domain bisnis hidup di bawah `lib/features/<feature>/` dengan pemisahan sub-folder `presentation/`, `domain/`, dan `data/`.
2. **Single Source of Truth Lokal:** Seluruh angka pada Dashboard, Kasir, Riwayat Transaksi, Inventori, dan Rekap Keuangan bersumber dari database SQLite lokal melalui stream/query Drift yang reaktif.
3. **Transaksi Atomik untuk Operasi Kritis:**
   - Checkout POS (`sales` + `sale_items` + `sale_item_modifiers` + `payments` + `stock_movements` + update `products.current_stock`) berjalan dalam **satu `db.transaction(...)`**.
   - Refund (`refunds` + `refund_items` + update `sales` + optional `stock_movements` + update stok) berjalan dalam **satu `db.transaction(...)`**.
   - Pembayaran Lanjutan (`payments` + update `sales.paid_amount`, `remaining_balance`, `payment_status`) berjalan dalam **satu `db.transaction(...)`**.
4. **Database Lifecycle Aman untuk Restore:** Instance `AppDatabase` dikelola oleh Riverpod provider (`appDatabaseProvider`) dengan kemampuan `closeAndReload()` agar proses Restore di Windows/Android/iOS dapat menutup file SQLite dengan aman, mengganti file, menjalankan migrasi, dan memuat ulang seluruh state UI.
5. **Decoupled Online Module:** Integrasi Supabase untuk modul Kritik & Saran diisolasi di `features/feedback/data/` dan tidak pernah dipanggil pada startup wajib atau modul offline.

---

## 3. Struktur Direktori Proyek

```text
lib/
├── main.dart                          # Bootstrap aplikasi, error zone, ProviderScope
├── app/
│   ├── app.dart                       # Root MaterialApp.router + lifecycle auto-lock observer
│   ├── router/
│   │   ├── app_router.dart            # GoRouter + PIN redirect guard + StatefulShellRoute
│   │   └── app_routes.dart            # Konstanta path & route names
│   ├── shell/
│   │   └── app_shell.dart             # Adaptive shell (Desktop Sidebar / Tablet Rail / Mobile BottomNav)
│   └── theme/
│       ├── app_colors.dart            # Palet resmi Catat Laris + semantic tokens (Light & Dark)
│       ├── app_spacing.dart           # Grid spacing 4/8dp, radius, breakpoints
│       ├── app_typography.dart        # Skala tipografi + tabular figures untuk Rupiah
│       └── app_theme.dart             # ThemeData Light & Dark lengkap
│
├── core/
│   ├── constants/
│   │   └── app_constants.dart         # Versi app, schema version, kunci settings, batas PIN
│   ├── database/
│   │   ├── app_database.dart          # Drift @DriftDatabase + migrasi + PRAGMA foreign_keys/WAL
│   │   ├── database_connection.dart   # NativeDatabase factory lintas Windows/Android/iOS
│   │   ├── tables/                    # Definisi tabel Drift (modular per domain)
│   │   └── daos/                      # Data Access Objects per modul
│   ├── errors/
│   │   ├── app_exception.dart         # Typed exceptions (Validation, Database, Auth, Backup, Network)
│   │   └── failure.dart               # Sealed Failure class untuk UI error state
│   ├── logging/
│   │   └── app_logger.dart            # Structured logger dengan redaksi otomatis data sensitif
│   ├── security/
│   │   ├── crypto_service.dart        # PBKDF2-HMAC-SHA256, AES-256-GCM, SHA-256, Secure Random
│   │   └── secure_storage_service.dart# Wrapper FlutterSecureStorage
│   ├── services/
│   │   ├── file_storage_service.dart  # Manajemen folder foto produk, ekspor, dan backup
│   │   └── connectivity_service.dart  # Deteksi status internet untuk Kritik & Saran
│   ├── utils/
│   │   ├── currency_formatter.dart    # Format & parse Rupiah integer (id_ID)
│   │   ├── date_formatter.dart        # Format tanggal & periode zona waktu lokal
│   │   ├── id_generator.dart          # Generator UUID v4 & nomor invoice transaksi
│   │   └── validators.dart            # Validator input nominal, qty, PIN, nama produk
│   └── widgets/                       # Reusable Design System components (Phase 2)
│
└── features/
    ├── dashboard/                     # Menu 1: Ringkasan performa usaha
    ├── pos/                           # Menu 2: Kasir, keranjang, checkout, struk
    ├── finance/                       # Menu 3: Pembukuan sederhana, laporan, ekspor PDF/Excel
    ├── profit_calculator/             # Menu 4: Kalkulator laba, margin, harga jual, BEP
    ├── feedback/                      # Menu 5: Kritik & Saran (draft lokal + Supabase)
    ├── products/                      # Manajemen produk, varian, modifier
    ├── categories/                    # Manajemen kategori produk
    ├── transactions/                  # Riwayat & detail transaksi
    ├── payments/                      # Riwayat & pembayaran lanjutan
    ├── refunds/                       # Refund penuh & parsial
    ├── expenses/                      # Pengeluaran & kategori pengeluaran
    ├── inventory/                     # Stok opsional & stock movements
    ├── backup/                        # Backup/Restore ZIP + AES-256 + auto-backup
    ├── authentication/                # PIN setup, lock screen, auto-lock, recovery
    └── settings/                      # Profil toko, metode pembayaran, tema, keamanan
```

---

## 4. Arsitektur Navigasi & Adaptive Layout

### Breakpoints Responsif
| Kelas Layar | Lebar | Pola Navigasi | Layout POS (Kasir) |
|---|---|---|---|
| **Mobile** | `< 600 dp` | `NavigationBar` bawah (5 menu utama) + Drawer/Sheet untuk modul pendukung | Katalog grid 2 kolom + Floating Cart Bar + Bottom Sheet Keranjang |
| **Tablet** | `600 – 1023 dp` | `NavigationRail` kiri + drawer modul pendukung | Split view katalog (60%) + keranjang (40%) |
| **Desktop (Windows)** | `>= 1024 dp` | Persistent Sidebar kiri (collapsible) dengan grup **Menu Utama (5)** & **Kelola Usaha** | Split view katalog grid 3–4 kolom (65%) + panel keranjang tetap kanan (35%) + shortcut keyboard |

### 5 Menu Utama (Sesuai PRD §4)
1. **Dashboard** (`/dashboard`)
2. **Kasir** (`/pos`)
3. **Rekap Keuangan** (`/finance`)
4. **Kalkulator Laba** (`/profit-calculator`)
5. **Kritik & Saran** (`/feedback`)

### Rute Modul Pendukung
- `/products`, `/categories`, `/transactions`, `/transactions/:id`, `/expenses`, `/inventory`, `/backup`, `/settings`, `/lock` (PIN Guard)

---

## 5. Arsitektur Keamanan & Lifecycle

1. **App Launch & PIN Guard:**
   - Saat aplikasi dimulai, `AuthSessionController` memeriksa status `pin_enabled` di `app_settings` & keberadaan hash di `flutter_secure_storage`.
   - Jika PIN aktif, `GoRouter.redirect` mengarahkan seluruh rute ke `/lock` hingga verifikasi berhasil.
2. **Auto-Lock Timer:**
   - `WidgetsBindingObserver` pada `CatatLarisApp` mencatat waktu aplikasi masuk background / kehilangan fokus atau tidak ada interaksi (`Listener` global).
   - Jika durasi melebihi `auto_lock_minutes` (misal 1, 5, 15, 30 menit), sesi otomatis terkunci kembali.
3. **Logging Hygiene:**
   - `AppLogger` memblokir/menyensor kunci seperti `pin`, `password`, `passphrase`, `recovery`, `hash`, `salt`, `token`, dan `key` agar data sensitif tidak pernah tertulis di log.
