# Business Rules Specification — Catat Laris

**Single Source of Truth:** [PRD Catat Laris v1.1](../prd.md)  
Dokumen ini menetapkan aturan bisnis yang **wajib** ditegakkan pada lapisan Domain dan Database, terlepas dari tampilan UI.

---

## 1. Aturan Keuangan & Mata Uang

1. **Nominal Rupiah Integer:** Seluruh nilai uang (`unit_price`, `unit_cost`, `subtotal`, `discount_amount`, `additional_fee`, `total_amount`, `paid_amount`, `amount`, dll.) disimpan dan dihitung sebagai bilangan bulat (`int`, satuan Rupiah penuh).
2. **Pemisahan Penjualan vs Pembayaran (PRD §4.4.1 & §11.1):**
   - **Omzet (Penjualan)** dicatat pada tanggal transaksi (`sales.sale_date`).
   - **Pembayaran Diterima (Kas Masuk)** dicatat pada tanggal pembayaran (`payments.payment_date`).
   - Pembayaran lanjutan untuk transaksi lama **TIDAK BOLEH** membuat record baru di tabel `sales` dan **TIDAK BOLEH** menambah omzet periode berjalan; ia hanya menambah record baru pada tabel `payments` dan memperbarui `paid_amount` serta `payment_status` transaksi terkait.
3. **Immutability Pembayaran:** Record di `payments` bersifat append-only (audit trail). Pembayaran lanjutan tidak mengubah atau menimpa catatan pembayaran sebelumnya.

---

## 2. Aturan Perhitungan Transaksi Penjualan (POS)

Untuk setiap baris item transaksi (`sale_items`):
- `modifier_unit_price = SUM(sale_item_modifiers.price_delta * sale_item_modifiers.quantity)`
- `gross_subtotal = (unit_price + modifier_unit_price) * quantity`
- `item_discount_amount`: `0 <= item_discount_amount <= gross_subtotal`
- `subtotal = gross_subtotal - item_discount_amount`

Untuk header transaksi (`sales`):
- `subtotal = SUM(sale_items.subtotal)`
- `discount_amount`: `0 <= discount_amount <= subtotal`
- `additional_fee >= 0`
- `total_amount = subtotal - discount_amount + additional_fee`
- `effective_total = total_amount - refunded_sales_amount`
- `net_paid = paid_amount - refunded_cash_amount`
- `remaining_balance = max(0, effective_total - net_paid)`

### Status Pembayaran (`payment_status`)
| Kondisi | Status |
|---|---|
| `effective_total == 0` dan `sales_status == cancelled/refunded` | `refunded` (atau `cancelled`) |
| `net_paid >= effective_total` (dengan `effective_total > 0`) | `paid` (**Lunas**) |
| `net_paid == 0` (dengan `effective_total > 0`) | `unpaid` (**Belum Lunas**) |
| `0 < net_paid < effective_total` | `partial` (**Sebagian**) |

### Kembalian (Tunai)
- Jika pelanggan membayar tunai `tendered_amount >= amount_due`, nilai yang dicatat pada `payments.amount` adalah **`amount_due`** (tidak boleh melebihi sisa tagihan yang dibayarkan), sedangkan `tendered_amount` dan `change_amount = tendered_amount - amount_due` dicatat sebagai metadata pembayaran untuk struk!

---

## 3. Aturan Harga Modal Opsional & Snapshot (PRD §4.3.1 & §10.4)

1. Produk dapat disimpan hanya dengan **Nama** dan **Harga Jual** (`cost_price = NULL`).
2. Produk dengan `cost_price = NULL` **tetap dapat dijual** tanpa hambatan.
3. Saat transaksi disimpan, `sale_items` menyimpan **snapshot**:
   - `product_name_snapshot`
   - `variant_name_snapshot` (nullable)
   - `unit_price`
   - `unit_cost` (**`NULL`** jika produk/varian belum memiliki harga modal — **DILARANG** mengubah `NULL` menjadi `0`).
4. Perubahan harga jual atau harga modal pada master `products` / `product_variants` **TIDAK BOLEH** mengubah nilai transaksi historis.
5. **Indikator Kelengkapan Data Modal:**
   - Pada laporan keuangan periode `P`, sistem menghitung:
     - `total_sold_qty`: total kuantitas item bersih (terjual dikurangi qty direfund).
     - `known_cost_qty`: total kuantitas item bersih yang memiliki `unit_cost != NULL`.
     - `missing_cost_item_count`: jumlah baris/item transaksi tanpa harga modal.
     - `cost_completeness_ratio`: `known_cost_qty / total_sold_qty` (dalam persen `0%–100%`).
   - Jika `missing_cost_item_count > 0`, UI dan ekspor PDF/Excel **wajib** menampilkan label bahwa HPP, Laba Kotor, dan Estimasi Laba Bersih bersifat **Estimasi (data modal belum lengkap)**.

---

## 4. Aturan Refund Penuh & Parsial (PRD §6.1, §6.2, §11.2)

1. Refund hanya dapat diproses pada transaksi valid (`sale_status != 'cancelled'`).
2. Transaksi awal **TIDAK PERNAH DIHAPUS** ketika refund dilakukan.
3. Refund parsial dapat dilakukan **berkali-kali** selama:
   - Per item: `already_refunded_qty + request_qty <= sale_item.quantity`.
   - Total pengurangan nilai penjualan: `previous_sales_adjustment + request_sales_adjustment <= sale.total_amount`.
   - Total uang dikembalikan (`cash_refund_amount`): `previous_cash_refunded + request_cash_refund <= sale.paid_amount` **DAN** `request_cash_refund <= request_sales_adjustment`.
4. Untuk transaksi **Belum Lunas** (`paid_amount == 0`): `cash_refund_amount` wajib `0`; pembatalan/return item mengurangi `remaining_balance` hingga `0`.
5. Untuk transaksi **Sebagian** (`0 < paid_amount < total_amount`):
   - `cash_refund_amount` maksimal sebesar uang yang sudah benar-benar diterima (`net_paid`).
   - `remaining_balance` otomatis diperbarui menggunakan rumus konsisten pada Bagian 2.
6. **Dampak Laporan Keuangan:**
   - Refund mengurangi nilai penjualan bersih (`Omzet Bersih`) pada periode berdasarkan **`refunds.refund_date`** (PRD §11.2).
   - Dana yang dikembalikan (`cash_refund_amount`) mengurangi arus kas bersih pada periode berdasarkan **`refunds.refund_date`**.
7. **Dampak Stok:**
   - Setiap `refund_item` memiliki flag `restock_item` (bool) dan `item_condition` (`good` / `damaged`).
   - Stok produk dikembalikan (menambah `stock_movements` bertipe `refund_restock`) **hanya jika** produk mengaktifkan pelacakan stok **DAN** pengguna menandai barang layak jual kembali (`restock_item == true`).

---

## 5. Rumus Laporan Keuangan Sederhana (PRD §4.4.2)

Untuk rentang tanggal `[startDate, endDate]` (berdasarkan tanggal dan zona waktu perangkat lokal):

- `Omzet Kotor = SUM(sales.total_amount)` untuk transaksi yang dibuat dalam periode.
- `Nilai Refund Penjualan = SUM(refunds.sales_adjustment_amount)` untuk refund yang terjadi dalam periode.
- `Omzet Bersih = Omzet Kotor - Nilai Refund Penjualan`
- `Pembayaran Diterima = SUM(payments.amount)` untuk pembayaran dalam periode.
- `Dana Dikembalikan = SUM(refunds.cash_refund_amount)` untuk refund dalam periode.
- `Kas Penjualan Bersih = Pembayaran Diterima - Dana Dikembalikan`
- `Pemasukan Lain = SUM(other_incomes.amount)` dalam periode.
- `Sisa Tagihan (Piutang) = SUM(sales.remaining_balance)` untuk transaksi dengan `remaining_balance > 0`.
- `HPP = SUM(sale_items.known_cost_subtotal dalam periode) - SUM(refund_items.known_cost_subtotal dalam periode yang berlaku)` *(mengabaikan item dengan `unit_cost == NULL`, disertai pelaporan kelengkapan data modal)*.
- `Laba Kotor = Omzet Bersih - HPP`
- `Pengeluaran Operasional = SUM(expenses.amount)` dalam periode.
- `Estimasi Laba Bersih = Laba Kotor - Pengeluaran Operasional`
- `Margin Keuntungan = (Omzet Bersih > 0) ? (Estimasi Laba Bersih / Omzet Bersih) * 100 : null` *(ditampilkan "Tidak tersedia" jika `Omzet Bersih <= 0`)*.

---

## 6. Rumus Kalkulator Laba (PRD §4.5)

Seluruh hasil kalkulator diberi label tegas **"Simulasi — Bukan Laporan Aktual"**:

- `Laba per Produk = Harga Jual - Harga Modal`
- `Margin Produk (%) = (Harga Jual > 0) ? (Laba per Produk / Harga Jual) * 100 : null`
- `Markup (%) = (Harga Modal > 0) ? (Laba per Produk / Harga Modal) * 100 : null`
- `Harga Jual dari Target Margin (%) = Harga Modal / (1 - Target Margin / 100)` *(valid untuk `0 <= Target Margin < 100`)*
- `Estimasi Laba Harian = (Harga Jual - Harga Modal) * Estimasi Qty Harian - Biaya Operasional Harian`
- `BEP Unit = Biaya Tetap / (Harga Jual per Unit - Biaya Variabel per Unit)` *(valid hanya jika `Harga Jual > Biaya Variabel`; jika `<= 0`, tampilkan pesan tidak tercapai)*
- `BEP Nominal (Rp) = BEP Unit * Harga Jual per Unit`

---

## 7. Aturan Inventori Opsional (PRD §7)

1. Pelacakan stok (`track_stock`) bersifat opsional per produk (default `false`).
2. Jika `track_stock == false`: penjualan **tidak dibatasi** oleh nilai stok dan tidak menghasilkan error stok habis.
3. Jika `track_stock == true`:
   - Transaksi penjualan mengurangi stok secara atomik dan mencatat `stock_movements` bertipe `sale_out`.
   - Jika stok tidak mencukupi saat checkout, sistem menampilkan peringatan jelas (dengan kebijakan `allow_negative_stock` yang dapat diatur di `inventory_settings`, default `false` / peringatan tegas).
   - Setiap penambahan, pengurangan, penyesuaian, atau pengembalian stok wajib mencatat `stock_movements` berisi `previous_qty`, `change_qty`, `new_qty`, `movement_type`, `reference_id`, `note`, dan `created_at`.

---

## 8. Aturan Keamanan PIN & Backup (PRD §5 & §8)

1. PIN tidak pernah disimpan dalam bentuk plain text; di-hash menggunakan **PBKDF2-HMAC-SHA256** (120.000 iterasi + salt acak 16 byte) di `flutter_secure_storage`.
2. Kegagalan PIN berulang menerapkan lockout progresif (5x -> 30 detik, 8x -> 2 menit, 10x+ -> 5 menit).
3. Ganti PIN wajib memverifikasi PIN lama terlebih dahulu.
4. PIN dan Recovery Key **TIDAK PERNAH** dimasukkan ke dalam file backup ZIP maupun log aplikasi.
5. Backup wajib menyertakan `manifest.json` + checksum SHA-256 untuk database dan setiap file foto; jika enkripsi diaktifkan, gunakan **AES-256-GCM**.
6. Backup hanya dilaporkan berhasil **setelah** file terverifikasi ada di disk dan lolos pembacaan/checksum.
7. Sebelum Restore, sistem wajib menawarkan backup data saat ini terlebih dahulu.

---

## 9. Aturan Offline-First & Kritik Saran (PRD §3.2 & §4.6)

1. Seluruh fitur operasional (Dashboard, Kasir, Produk, Transaksi, Pembayaran, Refund, Keuangan, Pengeluaran, Inventori, Kalkulator Laba, Backup/Restore lokal, PIN) **wajib berjalan 100% tanpa internet**.
2. Hanya modul **Kritik & Saran** yang membutuhkan internet untuk pengiriman ke Supabase. Ketika offline, draf tetap dapat ditulis dan disimpan di SQLite lokal, dengan status pemberitahuan yang jelas.
