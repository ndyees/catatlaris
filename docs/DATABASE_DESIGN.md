# Database Design — Catat Laris

**Engine:** SQLite 3 (WAL mode, `PRAGMA foreign_keys = ON`)  
**ORM:** Drift (`^2.36.0`)  
**Schema Version Awal:** `1`

---

## 1. Prinsip Desain Database (PRD §10.3)

1. **Primary Key UUID v4:** Seluruh tabel menggunakan `id TEXT PRIMARY KEY` (UUID v4).
2. **Rupiah Integer:** Seluruh nominal uang disimpan sebagai `INTEGER` (64-bit signed int di SQLite/Dart), tidak pernah `REAL`/`DOUBLE`.
3. **Harga Modal Nullable (`NULL`):** `cost_price` dan snapshot `unit_cost` bernilai `NULL` bila belum diketahui — **tidak pernah diisi `0` secara otomatis**.
4. **Snapshot Transaksi Historis:** `sale_items` dan `sale_item_modifiers` menyimpan snapshot nama, harga jual, dan harga modal pada saat transaksi dibuat.
5. **Non-Destructive Financial Records:** Transaksi (`sales`), pembayaran (`payments`), dan refund (`refunds`) tidak dihapus permanen melalui alur operasional biasa (`ON DELETE RESTRICT` pada relasi historis, atau `ON DELETE SET NULL` untuk referensi opsional produk/varian setelah snapshot tersimpan).
6. **Waktu Konsisten:** Timestamp disimpan sebagai integer Unix epoch milliseconds (`DateTime` Drift / ISO UTC konsisten) dan dikonversi ke zona waktu lokal perangkat pada filter harian/bulanan (PRD §4.1).
7. **Tidak Menyimpan PIN:** Hash PIN, salt, dan recovery key disimpan eksklusif di `flutter_secure_storage`, bukan di SQLite.

---

## 2. Daftar Tabel Lengkap

### A. 20 Tabel Utama (Sesuai PRD §10.1)

#### 1. `store_profile`
Menyimpan identitas usaha tunggal (MVP single-store).
| Kolom | Tipe | Constraint | Keterangan |
|---|---|---|---|
| `id` | TEXT | PK | UUID (singleton record) |
| `name` | TEXT | NOT NULL | Nama usaha/toko |
| `business_type` | TEXT | NULL | Jenis kuliner (Warung, Kopi, Bakery, dll.) |
| `address` | TEXT | NULL | Alamat usaha untuk struk |
| `phone` | TEXT | NULL | Nomor telepon / WhatsApp toko |
| `logo_path` | TEXT | NULL | Path relatif logo di folder `photos/` |
| `receipt_footer` | TEXT | NULL | Catatan footer struk ("Terima kasih...") |
| `currency_symbol` | TEXT | NOT NULL DEFAULT `'Rp'` | Simbol mata uang |
| `created_at` | INTEGER | NOT NULL | Epoch ms |
| `updated_at` | INTEGER | NOT NULL | Epoch ms |

#### 2. `categories`
| Kolom | Tipe | Constraint | Keterangan |
|---|---|---|---|
| `id` | TEXT | PK | UUID |
| `name` | TEXT | NOT NULL | Nama kategori |
| `description` | TEXT | NULL | Deskripsi opsional |
| `color_hex` | TEXT | NULL | Aksen warna kategori opsional |
| `sort_order` | INTEGER | NOT NULL DEFAULT `0` | Urutan tampilan di kasir |
| `is_active` | INTEGER (BOOL) | NOT NULL DEFAULT `1` | Soft disable |
| `created_at` | INTEGER | NOT NULL | Epoch ms |
| `updated_at` | INTEGER | NOT NULL | Epoch ms |

#### 3. `products`
| Kolom | Tipe | Constraint | Keterangan |
|---|---|---|---|
| `id` | TEXT | PK | UUID |
| `category_id` | TEXT | NULL, FK -> `categories(id)` ON DELETE SET NULL | Kategori opsional |
| `sku` | TEXT | NULL | Kode produk opsional |
| `name` | TEXT | NOT NULL | Nama produk |
| `description` | TEXT | NULL | Deskripsi opsional |
| `image_path` | TEXT | NULL | Path relatif di folder `photos/` |
| `selling_price` | INTEGER | NOT NULL CHECK (`>= 0`) | Harga jual (Rp) |
| `cost_price` | INTEGER | NULL CHECK (`cost_price IS NULL OR cost_price >= 0`) | **Harga modal opsional (`NULL` = belum diketahui)** |
| `is_active` | INTEGER (BOOL) | NOT NULL DEFAULT `1` | Aktif/nonaktif tampil di kasir |
| `track_stock` | INTEGER (BOOL) | NOT NULL DEFAULT `0` | Pelacakan stok opsional |
| `current_stock` | INTEGER | NOT NULL DEFAULT `0` | Stok aktif saat ini (berlaku jika `track_stock = 1`) |
| `min_stock` | INTEGER | NOT NULL DEFAULT `0` | Ambang peringatan stok menipis |
| `unit` | TEXT | NOT NULL DEFAULT `'pcs'` | Satuan (porsi, cup, pcs, box) |
| `created_at` | INTEGER | NOT NULL | Epoch ms |
| `updated_at` | INTEGER | NOT NULL | Epoch ms |
| `deleted_at` | INTEGER | NULL | Soft delete agar riwayat tetap utuh |

#### 4. `product_variants`
| Kolom | Tipe | Constraint | Keterangan |
|---|---|---|---|
| `id` | TEXT | PK | UUID |
| `product_id` | TEXT | NOT NULL, FK -> `products(id)` ON DELETE CASCADE | Produk induk |
| `name` | TEXT | NOT NULL | Nama varian (misal: Reguler, Large, Pedas) |
| `sku` | TEXT | NULL | Kode varian opsional |
| `selling_price` | INTEGER | NOT NULL CHECK (`>= 0`) | Harga jual varian |
| `cost_price` | INTEGER | NULL CHECK (`cost_price IS NULL OR cost_price >= 0`) | Harga modal varian opsional (`NULL`) |
| `stock_qty` | INTEGER | NULL | Stok khusus varian (opsional) |
| `sort_order` | INTEGER | NOT NULL DEFAULT `0` | Urutan |
| `is_active` | INTEGER (BOOL) | NOT NULL DEFAULT `1` | Status aktif |
| `created_at` | INTEGER | NOT NULL | Epoch ms |
| `updated_at` | INTEGER | NOT NULL | Epoch ms |

#### 5. `modifier_groups`
| Kolom | Tipe | Constraint | Keterangan |
|---|---|---|---|
| `id` | TEXT | PK | UUID |
| `name` | TEXT | NOT NULL | Nama grup (misal: Topping, Level Gula) |
| `is_required` | INTEGER (BOOL) | NOT NULL DEFAULT `0` | Wajib dipilih atau opsional |
| `min_selection` | INTEGER | NOT NULL DEFAULT `0` | Minimum pilihan |
| `max_selection` | INTEGER | NOT NULL DEFAULT `1` | Maksimum pilihan (`> 1` = multi-select) |
| `is_active` | INTEGER (BOOL) | NOT NULL DEFAULT `1` | Status aktif |
| `created_at` | INTEGER | NOT NULL | Epoch ms |
| `updated_at` | INTEGER | NOT NULL | Epoch ms |

#### 6. `modifier_group_items`
| Kolom | Tipe | Constraint | Keterangan |
|---|---|---|---|
| `id` | TEXT | PK | UUID |
| `modifier_group_id` | TEXT | NOT NULL, FK -> `modifier_groups(id)` ON DELETE CASCADE | Grup modifier |
| `name` | TEXT | NOT NULL | Nama tambahan (misal: Extra Shot, Keju) |
| `price_delta` | INTEGER | NOT NULL DEFAULT `0` | Tambahan harga jual (Rp) |
| `cost_delta` | INTEGER | NULL | Tambahan harga modal opsional (`NULL`) |
| `sort_order` | INTEGER | NOT NULL DEFAULT `0` | Urutan |
| `is_active` | INTEGER (BOOL) | NOT NULL DEFAULT `1` | Status aktif |
| `created_at` | INTEGER | NOT NULL | Epoch ms |
| `updated_at` | INTEGER | NOT NULL | Epoch ms |

#### 7. `product_modifiers`
Tabel relasi *many-to-many* antara `products` dan `modifier_groups`.
| Kolom | Tipe | Constraint | Keterangan |
|---|---|---|---|
| `id` | TEXT | PK | UUID |
| `product_id` | TEXT | NOT NULL, FK -> `products(id)` ON DELETE CASCADE | Produk |
| `modifier_group_id` | TEXT | NOT NULL, FK -> `modifier_groups(id)` ON DELETE CASCADE | Grup modifier |
| `sort_order` | INTEGER | NOT NULL DEFAULT `0` | Urutan tampilan di modal POS |
| `created_at` | INTEGER | NOT NULL | Epoch ms |
| *Unique Index* | `(product_id, modifier_group_id)` | UNIQUE | Mencegah duplikasi relasi |

#### 8. `sales`
Header transaksi penjualan POS.
| Kolom | Tipe | Constraint | Keterangan |
|---|---|---|---|
| `id` | TEXT | PK | UUID |
| `invoice_number` | TEXT | NOT NULL UNIQUE | Nomor struk unik (misal: `CL-20261221-0001`) |
| `sale_date` | INTEGER | NOT NULL | Waktu transaksi (epoch ms) |
| `order_type` | TEXT | NOT NULL | `dine_in`, `takeaway`, `delivery` |
| `customer_name` | TEXT | NULL | Nama pelanggan (penting untuk piutang/belum lunas) |
| `customer_phone` | TEXT | NULL | Nomor kontak pelanggan opsional |
| `notes` | TEXT | NULL | Catatan pesanan |
| `subtotal` | INTEGER | NOT NULL CHECK (`>= 0`) | Total subtotal seluruh item |
| `discount_amount` | INTEGER | NOT NULL DEFAULT `0` CHECK (`>= 0`) | Diskon level transaksi |
| `additional_fee` | INTEGER | NOT NULL DEFAULT `0` CHECK (`>= 0`) | Biaya tambahan (kemasan, antar, dll.) |
| `total_amount` | INTEGER | NOT NULL CHECK (`>= 0`) | `subtotal - discount_amount + additional_fee` |
| `paid_amount` | INTEGER | NOT NULL DEFAULT `0` CHECK (`>= 0`) | Akumulasi total pembayaran diterima |
| `refunded_sales_amount` | INTEGER | NOT NULL DEFAULT `0` CHECK (`>= 0`) | Akumulasi pengurangan nilai penjualan dari refund |
| `refunded_cash_amount` | INTEGER | NOT NULL DEFAULT `0` CHECK (`>= 0`) | Akumulasi uang yang telah dikembalikan ke pelanggan |
| `remaining_balance` | INTEGER | NOT NULL DEFAULT `0` CHECK (`>= 0`) | `max(0, (total_amount - refunded_sales_amount) - (paid_amount - refunded_cash_amount))` |
| `payment_status` | TEXT | NOT NULL | `paid`, `partial`, `unpaid`, `refunded` |
| `sale_status` | TEXT | NOT NULL | `completed`, `partially_refunded`, `refunded`, `cancelled` |
| `created_at` | INTEGER | NOT NULL | Epoch ms |
| `updated_at` | INTEGER | NOT NULL | Epoch ms |

#### 9. `sale_items`
Detail snapshot item transaksi (immutable setelah dibuat).
| Kolom | Tipe | Constraint | Keterangan |
|---|---|---|---|
| `id` | TEXT | PK | UUID |
| `sale_id` | TEXT | NOT NULL, FK -> `sales(id)` ON DELETE RESTRICT | Header penjualan |
| `product_id` | TEXT | NULL, FK -> `products(id)` ON DELETE SET NULL | Referensi produk (tetap aman jika produk dihapus) |
| `variant_id` | TEXT | NULL, FK -> `product_variants(id)` ON DELETE SET NULL | Referensi varian opsional |
| `product_name_snapshot` | TEXT | NOT NULL | Snapshot nama produk saat transaksi |
| `variant_name_snapshot` | TEXT | NULL | Snapshot nama varian saat transaksi |
| `unit_price` | INTEGER | NOT NULL CHECK (`>= 0`) | Snapshot harga jual satuan |
| `modifier_total_per_unit` | INTEGER | NOT NULL DEFAULT `0` | Total harga modifier per 1 unit item |
| `unit_cost` | INTEGER | NULL | **Snapshot harga modal satuan (`NULL` jika tidak tersedia)** |
| `modifier_cost_per_unit` | INTEGER | NULL | Snapshot tambahan modal modifier jika tersedia |
| `quantity` | INTEGER | NOT NULL CHECK (`> 0`) | Jumlah dibeli |
| `refunded_quantity` | INTEGER | NOT NULL DEFAULT `0` CHECK (`>= 0`) | Akumulasi qty yang sudah direfund |
| `discount_amount` | INTEGER | NOT NULL DEFAULT `0` CHECK (`>= 0`) | Diskon khusus baris item |
| `subtotal` | INTEGER | NOT NULL CHECK (`>= 0`) | `((unit_price + modifier_total_per_unit) * quantity) - discount_amount` |
| `notes` | TEXT | NULL | Catatan item (misal: "tanpa sambal") |
| `created_at` | INTEGER | NOT NULL | Epoch ms |

#### 10. `sale_item_modifiers`
Detail snapshot modifier per item transaksi.
| Kolom | Tipe | Constraint | Keterangan |
|---|---|---|---|
| `id` | TEXT | PK | UUID |
| `sale_item_id` | TEXT | NOT NULL, FK -> `sale_items(id)` ON DELETE RESTRICT | Item penjualan |
| `modifier_item_id` | TEXT | NULL, FK -> `modifier_group_items(id)` ON DELETE SET NULL | Referensi opsional |
| `modifier_name_snapshot` | TEXT | NOT NULL | Snapshot nama tambahan |
| `price_delta` | INTEGER | NOT NULL DEFAULT `0` | Snapshot harga tambahan |
| `cost_delta` | INTEGER | NULL | Snapshot modal tambahan (nullable) |
| `quantity` | INTEGER | NOT NULL DEFAULT `1` CHECK (`> 0`) | Jumlah modifier per unit |

#### 11. `payments`
Riwayat pembayaran (append-only, mendukung pembayaran lanjutan).
| Kolom | Tipe | Constraint | Keterangan |
|---|---|---|---|
| `id` | TEXT | PK | UUID |
| `sale_id` | TEXT | NOT NULL, FK -> `sales(id)` ON DELETE RESTRICT | Transaksi terkait |
| `payment_method_id` | TEXT | NULL, FK -> `payment_methods(id)` ON DELETE SET NULL | Referensi metode |
| `payment_method_name` | TEXT | NOT NULL | Snapshot nama metode (Tunai, QRIS, Transfer, dll.) |
| `amount` | INTEGER | NOT NULL CHECK (`> 0`) | Nominal pembayaran yang diterapkan ke tagihan |
| `tendered_amount` | INTEGER | NOT NULL CHECK (`>= 0`) | Uang diserahkan pelanggan (untuk hitung kembalian) |
| `change_amount` | INTEGER | NOT NULL DEFAULT `0` CHECK (`>= 0`) | Kembalian (`tendered_amount - amount`) |
| `payment_date` | INTEGER | NOT NULL | Tanggal & jam pembayaran diterima |
| `reference_number` | TEXT | NULL | No. referensi transfer/QRIS opsional |
| `notes` | TEXT | NULL | Catatan pembayaran |
| `is_initial_payment` | INTEGER (BOOL) | NOT NULL DEFAULT `1` | `1` saat checkout, `0` untuk pembayaran lanjutan |
| `created_at` | INTEGER | NOT NULL | Epoch ms |

#### 12. `refunds`
Header refund penuh maupun parsial.
| Kolom | Tipe | Constraint | Keterangan |
|---|---|---|---|
| `id` | TEXT | PK | UUID |
| `sale_id` | TEXT | NOT NULL, FK -> `sales(id)` ON DELETE RESTRICT | Referensi transaksi awal |
| `refund_number` | TEXT | NOT NULL UNIQUE | Nomor dokumen refund (`RF-20261221-0001`) |
| `refund_type` | TEXT | NOT NULL | `full`, `partial` |
| `sales_adjustment_amount` | INTEGER | NOT NULL CHECK (`>= 0`) | Nilai pengurangan penjualan (omzet) |
| `cash_refund_amount` | INTEGER | NOT NULL CHECK (`>= 0`) | Uang nyata yang dikembalikan ke pelanggan (`<= paid`) |
| `refund_method` | TEXT | NOT NULL | Metode pengembalian dana (Tunai, Transfer, dll.) |
| `reason` | TEXT | NOT NULL | Alasan refund |
| `status` | TEXT | NOT NULL DEFAULT `'completed'` | `completed` |
| `refund_date` | INTEGER | NOT NULL | Tanggal refund (menentukan periode laporan) |
| `notes` | TEXT | NULL | Catatan tambahan |
| `created_at` | INTEGER | NOT NULL | Epoch ms |

#### 13. `refund_items`
Detail item yang direfund.
| Kolom | Tipe | Constraint | Keterangan |
|---|---|---|---|
| `id` | TEXT | PK | UUID |
| `refund_id` | TEXT | NOT NULL, FK -> `refunds(id)` ON DELETE RESTRICT | Header refund |
| `sale_item_id` | TEXT | NOT NULL, FK -> `sale_items(id)` ON DELETE RESTRICT | Baris item asal |
| `quantity` | INTEGER | NOT NULL CHECK (`> 0`) | Jumlah unit direfund |
| `amount` | INTEGER | NOT NULL CHECK (`>= 0`) | Nominal nilai penjualan item direfund |
| `unit_cost_snapshot` | INTEGER | NULL | Salinan `sale_items.unit_cost` untuk penyesuaian HPP |
| `restock_item` | INTEGER (BOOL) | NOT NULL DEFAULT `0` | Apakah dikembalikan ke stok |
| `item_condition` | TEXT | NOT NULL DEFAULT `'damaged'` | `good`, `damaged` |
| `created_at` | INTEGER | NOT NULL | Epoch ms |

#### 14. `expense_categories`
| Kolom | Tipe | Constraint | Keterangan |
|---|---|---|---|
| `id` | TEXT | PK | UUID |
| `name` | TEXT | NOT NULL | Bahan baku, Gaji karyawan, Sewa tempat, Listrik & air, Transportasi, Peralatan, Operasional lainnya |
| `icon_name` | TEXT | NULL | Nama ikon Lucide |
| `is_system` | INTEGER (BOOL) | NOT NULL DEFAULT `0` | Kategori bawaan PRD |
| `is_active` | INTEGER (BOOL) | NOT NULL DEFAULT `1` | Status aktif |
| `sort_order` | INTEGER | NOT NULL DEFAULT `0` | Urutan |
| `created_at` | INTEGER | NOT NULL | Epoch ms |

#### 15. `expenses`
| Kolom | Tipe | Constraint | Keterangan |
|---|---|---|---|
| `id` | TEXT | PK | UUID |
| `expense_category_id` | TEXT | NOT NULL, FK -> `expense_categories(id)` ON DELETE RESTRICT | Kategori pengeluaran |
| `title` | TEXT | NOT NULL | Judul/deskripsi singkat pengeluaran |
| `amount` | INTEGER | NOT NULL CHECK (`> 0`) | Nominal pengeluaran (Rp) |
| `expense_date` | INTEGER | NOT NULL | Tanggal pengeluaran |
| `payment_method` | TEXT | NOT NULL DEFAULT `'Tunai'` | Sumber pembayaran |
| `notes` | TEXT | NULL | Catatan tambahan |
| `created_at` | INTEGER | NOT NULL | Epoch ms |
| `updated_at` | INTEGER | NOT NULL | Epoch ms |

#### 16. `stock_movements`
Audit trail penuh untuk seluruh pergerakan stok produk.
| Kolom | Tipe | Constraint | Keterangan |
|---|---|---|---|
| `id` | TEXT | PK | UUID |
| `product_id` | TEXT | NOT NULL, FK -> `products(id)` ON DELETE RESTRICT | Produk |
| `variant_id` | TEXT | NULL, FK -> `product_variants(id)` ON DELETE SET NULL | Varian opsional |
| `movement_type` | TEXT | NOT NULL | `initial`, `stock_in`, `stock_out`, `adjustment`, `sale_out`, `refund_restock` |
| `quantity_change` | INTEGER | NOT NULL | Positif (masuk) atau negatif (keluar) |
| `previous_stock` | INTEGER | NOT NULL | Stok sebelum perubahan |
| `new_stock` | INTEGER | NOT NULL | Stok sesudah perubahan |
| `reference_type` | TEXT | NULL | `sale`, `refund`, `manual` |
| `reference_id` | TEXT | NULL | UUID `sale_id` / `refund_id` bila terkait transaksi |
| `notes` | TEXT | NULL | Alasan penyesuaian/catatan |
| `created_at` | INTEGER | NOT NULL | Epoch ms |

#### 17. `inventory_settings`
| Kolom | Tipe | Constraint | Keterangan |
|---|---|---|---|
| `id` | TEXT | PK | UUID (singleton) |
| `enable_low_stock_alerts` | INTEGER (BOOL) | NOT NULL DEFAULT `1` | Tampilkan peringatan stok menipis |
| `default_min_stock` | INTEGER | NOT NULL DEFAULT `5` | Nilai default stok minimum produk baru |
| `allow_negative_stock` | INTEGER (BOOL) | NOT NULL DEFAULT `0` | Kebijakan penjualan saat stok < qty |
| `default_restock_on_refund` | INTEGER (BOOL) | NOT NULL DEFAULT `0` | Default opsi restock pada form refund |
| `updated_at` | INTEGER | NOT NULL | Epoch ms |

#### 18. `profit_calculations`
Riwayat simulasi Kalkulator Laba (terpisah total dari laporan keuangan aktual).
| Kolom | Tipe | Constraint | Keterangan |
|---|---|---|---|
| `id` | TEXT | PK | UUID |
| `calculation_type` | TEXT | NOT NULL | `product_profit`, `margin`, `selling_price`, `daily_estimate`, `bep`, `simulation` |
| `title` | TEXT | NOT NULL | Nama skenario/produk simulasi |
| `input_json` | TEXT | NOT NULL | JSON parameter input simulasi |
| `result_json` | TEXT | NOT NULL | JSON hasil perhitungan simulasi |
| `notes` | TEXT | NULL | Catatan pengguna |
| `created_at` | INTEGER | NOT NULL | Epoch ms |

#### 19. `app_settings`
Key-value konfigurasi non-sensitif (tema, auto-lock duration, backup schedule, sembunyikan nominal). **TIDAK menyimpan PIN/salt/key.**
| Kolom | Tipe | Constraint | Keterangan |
|---|---|---|---|
| `id` | TEXT | PK | UUID |
| `setting_key` | TEXT | NOT NULL UNIQUE | Kunci pengaturan (misal: `theme_mode`, `pin_enabled`, `auto_lock_minutes`, `hide_amounts`, `auto_backup_enabled`, `auto_backup_interval_days`) |
| `setting_value` | TEXT | NOT NULL | Nilai ter-serialisasi |
| `updated_at` | INTEGER | NOT NULL | Epoch ms |

#### 20. `backup_history`
| Kolom | Tipe | Constraint | Keterangan |
|---|---|---|---|
| `id` | TEXT | PK | UUID |
| `backup_type` | TEXT | NOT NULL | `manual`, `auto`, `pre_restore` |
| `action` | TEXT | NOT NULL | `backup`, `restore` |
| `file_name` | TEXT | NOT NULL | Nama file arsip |
| `file_path` | TEXT | NOT NULL | Lokasi penyimpanan |
| `file_size_bytes` | INTEGER | NOT NULL DEFAULT `0` | Ukuran file |
| `is_encrypted` | INTEGER (BOOL) | NOT NULL DEFAULT `0` | Apakah terenkripsi AES-256-GCM |
| `checksum_sha256` | TEXT | NULL | SHA-256 file arsip |
| `schema_version` | INTEGER | NOT NULL | Versi skema DB saat backup |
| `status` | TEXT | NOT NULL | `success`, `failed`, `verified` |
| `error_message` | TEXT | NULL | Detail error bila gagal |
| `created_at` | INTEGER | NOT NULL | Epoch ms |

---

### B. 3 Tabel Tambahan Pendukung Kebutuhan PRD

#### 21. `payment_methods` *(PRD §4.2)*
| Kolom | Tipe | Constraint | Keterangan |
|---|---|---|---|
| `id` | TEXT | PK | UUID |
| `name` | TEXT | NOT NULL | Tunai, Transfer Bank, QRIS, dll. |
| `type` | TEXT | NOT NULL | `cash`, `bank_transfer`, `qris`, `other` |
| `is_default` | INTEGER (BOOL) | NOT NULL DEFAULT `0` | Metode bawaan |
| `is_active` | INTEGER (BOOL) | NOT NULL DEFAULT `1` | Aktif di kasir |
| `sort_order` | INTEGER | NOT NULL DEFAULT `0` | Urutan |
| `created_at` | INTEGER | NOT NULL | Epoch ms |

#### 22. `other_incomes` *(PRD §4.4.1 — Pemasukan Lain)*
| Kolom | Tipe | Constraint | Keterangan |
|---|---|---|---|
| `id` | TEXT | PK | UUID |
| `title` | TEXT | NOT NULL | Deskripsi pemasukan lain (non-penjualan POS) |
| `amount` | INTEGER | NOT NULL CHECK (`> 0`) | Nominal (Rp) |
| `income_date` | INTEGER | NOT NULL | Tanggal pemasukan |
| `payment_method` | TEXT | NOT NULL DEFAULT `'Tunai'` | Metode terima |
| `notes` | TEXT | NULL | Catatan |
| `created_at` | INTEGER | NOT NULL | Epoch ms |
| `updated_at` | INTEGER | NOT NULL | Epoch ms |

#### 23. `feedback_drafts` *(PRD §4.6 — Draf Lokal & Status Pengiriman)*
| Kolom | Tipe | Constraint | Keterangan |
|---|---|---|---|
| `id` | TEXT | PK | UUID |
| `category` | TEXT | NOT NULL | `criticism`, `suggestion`, `complaint`, `bug_report`, `feature_request` |
| `subject` | TEXT | NOT NULL | Ringkasan masukan |
| `description` | TEXT | NOT NULL | Isi lengkap masukan |
| `screenshot_path` | TEXT | NULL | Path lampiran lokal opsional |
| `app_version` | TEXT | NOT NULL | Versi aplikasi |
| `platform` | TEXT | NOT NULL | `windows`, `android`, `ios` |
| `status` | TEXT | NOT NULL DEFAULT `'draft'` | `draft`, `sending`, `sent`, `failed` |
| `remote_id` | TEXT | NULL | ID record Supabase jika sudah terkirim |
| `error_message` | TEXT | NULL | Alasan gagal terakhir |
| `sent_at` | INTEGER | NULL | Waktu terkirim |
| `created_at` | INTEGER | NOT NULL | Epoch ms |
| `updated_at` | INTEGER | NOT NULL | Epoch ms |

---

## 3. Indeks Performa Kritis

- `idx_products_category_active` pada `products(category_id, is_active)`
- `idx_products_name` pada `products(name)`
- `idx_sales_sale_date` pada `sales(sale_date DESC)`
- `idx_sales_payment_status` pada `sales(payment_status)`
- `idx_sale_items_sale_id` pada `sale_items(sale_id)`
- `idx_payments_sale_id` pada `payments(sale_id)`
- `idx_payments_payment_date` pada `payments(payment_date DESC)`
- `idx_refunds_sale_id` pada `refunds(sale_id)`
- `idx_refunds_refund_date` pada `refunds(refund_date DESC)`
- `idx_expenses_expense_date` pada `expenses(expense_date DESC)`
- `idx_stock_movements_product_date` pada `stock_movements(product_id, created_at DESC)`

---

## 4. Strategi Migrasi Database

- Drift mengelola `schemaVersion` melalui `MigrationStrategy(onCreate, onUpgrade, beforeOpen)`.
- Pada `beforeOpen`:
  - Jalankan `PRAGMA foreign_keys = ON;`
  - Jalankan `PRAGMA journal_mode = WAL;` (kecuali in-memory test DB)
  - Jalankan `PRAGMA busy_timeout = 5000;`
- Setiap perubahan skema masa depan wajib menaikkan `schemaVersion` dan menyediakan blok `onUpgrade` deterministik serta unit test migrasi.
