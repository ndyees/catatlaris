# PRODUCT REQUIREMENTS DOCUMENT (PRD)
# CATAT LARIS
**Aplikasi Kasir, Manajemen Keuangan, dan Operasional UMKM Kuliner**

| Informasi | Keterangan |
|---|---|
| Nama Produk | Catat Laris |
| Versi Dokumen | 1.1 |
| Status | Finalisasi kebutuhan produk |
| Target Pengguna | UMKM bidang kuliner |
| Platform | Windows, Android, iOS |
| Teknologi Utama | Flutter & Dart |
| Pendekatan Sistem | Offline-First |
| Jenis Produk | Desktop dan Mobile Application |

---

# 1. Pendahuluan

## 1.1 Latar Belakang

UMKM kuliner membutuhkan sistem yang mampu membantu aktivitas operasional sehari-hari, mulai dari pencatatan transaksi penjualan, pengelolaan produk, pemantauan stok, hingga pengelolaan keuangan.

Namun, banyak pelaku UMKM masih menggunakan pencatatan manual atau aplikasi kasir yang hanya berfokus pada transaksi penjualan. Kondisi tersebut dapat menyebabkan kesulitan dalam mengetahui keuntungan, mengontrol pengeluaran, memantau persediaan, dan mengevaluasi performa usaha.

**Catat Laris** dikembangkan sebagai aplikasi kasir dan manajemen usaha yang mengintegrasikan pencatatan transaksi, pembukuan sederhana, pengelolaan produk, serta analisis keuntungan dalam satu aplikasi.

Aplikasi dirancang dengan pendekatan offline-first sehingga aktivitas utama tetap dapat berjalan tanpa koneksi internet. Pengguna juga dapat mengamankan aplikasi menggunakan PIN dan melakukan pencadangan data secara mandiri.

## 1.2 Visi Produk

Menjadi aplikasi kasir dan manajemen usaha yang praktis, terintegrasi, aman, dan mudah digunakan untuk membantu UMKM kuliner mengelola bisnis secara lebih terukur.

## 1.3 Tujuan Produk

1. Mempermudah proses transaksi penjualan melalui sistem kasir digital.
2. Membantu pemilik usaha memantau omzet dan keuntungan.
3. Menyediakan pencatatan pembayaran lunas, belum lunas, dan pembayaran sebagian.
4. Mendukung pencatatan refund penuh maupun sebagian.
5. Mengelola produk, kategori, dan persediaan barang.
6. Menyediakan pembukuan sederhana yang mudah dipahami UMKM.
7. Menjamin aktivitas utama tetap dapat dilakukan tanpa internet.
8. Menyediakan fitur backup dan restore untuk menjaga keamanan data.
9. Menyediakan saluran kritik dan saran untuk pengembangan aplikasi.

---

# 2. Target Pengguna

## 2.1 Segmen Pengguna

Catat Laris ditujukan untuk pelaku UMKM yang bergerak di bidang kuliner, antara lain:

- Warung makan dan rumah makan.
- Kedai kopi dan coffee shop.
- Bakery dan toko roti.
- Toko kue dan dessert.
- Usaha makanan rumahan.
- Catering dan jasa makanan.
- Gerai minuman dan jajanan.

## 2.2 Karakteristik Pengguna

- Memiliki pengetahuan teknologi yang beragam.
- Membutuhkan aplikasi yang mudah dipelajari.
- Membutuhkan pencatatan transaksi yang cepat.
- Tidak selalu memiliki koneksi internet stabil.
- Membutuhkan laporan keuangan tanpa kompleksitas akuntansi perusahaan.
- Menggunakan perangkat Android maupun komputer Windows.

---

# 3. Ruang Lingkup Produk

## 3.1 Platform

Catat Laris dikembangkan menggunakan Flutter agar dapat berjalan pada beberapa platform dengan basis kode utama yang sama.

| Platform | Dukungan |
|---|---|
| Windows | Aplikasi desktop |
| Android | Aplikasi mobile |
| iOS | Aplikasi mobile |

## 3.2 Prinsip Pengembangan

**Offline-first:** transaksi, produk, pengeluaran, dan laporan utama disimpan secara lokal.

**Local-first:** database lokal menjadi sumber data utama pada versi awal.

**User-friendly:** antarmuka sederhana dan konsisten untuk pengguna UMKM.

**Data ownership:** pengguna memiliki kendali terhadap data dan pencadangan.

**Financial accuracy:** transaksi, pembayaran, HPP, dan refund harus tercatat secara konsisten.

## 3.3 Batasan Versi 1.1

Versi ini berfokus pada satu usaha dalam satu instalasi aplikasi. Sinkronisasi cloud, multi-cabang, multi-kasir real-time, dan integrasi payment gateway belum menjadi bagian dari MVP.

---

# 4. Struktur Menu Utama

Catat Laris memiliki lima menu utama:

1. Dashboard
2. Kasir
3. Rekap Keuangan
4. Kalkulator Laba
5. Kritik & Saran

Menu pendukung meliputi manajemen produk, kategori, stok, riwayat transaksi, pengeluaran, backup, profil usaha, dan pengaturan aplikasi.

## 4.1 Dashboard

Dashboard menjadi halaman utama yang menampilkan ringkasan performa usaha.

Fitur:
- Identitas dan nama toko.
- Total omzet hari ini.
- Jumlah transaksi.
- Ringkasan pembayaran.
- Ringkasan pengeluaran.
- Estimasi keuntungan.
- Produk terlaris.
- Peringatan stok minimum.
- Pilihan sembunyikan atau tampilkan nominal keuangan.

Dashboard harus menampilkan data berdasarkan tanggal dan zona waktu perangkat yang digunakan.

## 4.2 Kasir (Point of Sale)

Kasir menjadi modul utama untuk mencatat transaksi penjualan.

Fitur:
- Daftar produk dan kategori.
- Pencarian produk.
- Keranjang belanja.
- Pengaturan kuantitas.
- Diskon transaksi atau item.
- Biaya tambahan.
- Catatan pesanan.
- Jenis pesanan: dine-in, takeaway, dan delivery.
- Pemilihan metode pembayaran.
- Perhitungan uang kembalian.
- Penyimpanan transaksi.
- Pencetakan atau berbagi struk.
- Riwayat transaksi.

Metode pembayaran:
- Tunai.
- Transfer bank.
- QRIS (pencatatan manual).
- Metode pembayaran lainnya yang dapat dikonfigurasi.

### 4.2.1 Status Pembayaran

Catat Laris mendukung tiga status pembayaran:

| Status | Penjelasan |
|---|---|
| Lunas | Seluruh tagihan telah dibayarkan |
| Belum Lunas | Belum ada pembayaran yang diterima |
| Sebagian | Pembayaran telah diterima, tetapi masih terdapat sisa tagihan |

Setiap transaksi menyimpan total tagihan, jumlah pembayaran yang diterima, dan sisa pembayaran.

Rumus:

`Sisa Pembayaran = Total Tagihan - Total Pembayaran Diterima`

Pengguna dapat menambahkan pembayaran lanjutan pada transaksi yang belum lunas.

Sistem harus menyimpan riwayat setiap pembayaran, termasuk tanggal, nominal, dan metode pembayaran. Pembayaran tambahan tidak boleh mengubah catatan pembayaran sebelumnya.

## 4.3 Manajemen Produk

Fitur:
- Tambah produk.
- Edit produk.
- Hapus atau nonaktifkan produk.
- Foto produk.
- Nama produk.
- Deskripsi opsional.
- Kategori.
- Harga jual.
- Harga modal opsional.
- Status produk.
- Pengaturan pelacakan stok.
- Varian produk.
- Modifier atau tambahan produk.

### 4.3.1 Harga Modal Opsional

Harga modal tidak diwajibkan saat pengguna menambahkan produk.

Aturan bisnis:

1. Produk dapat dibuat hanya dengan nama dan harga jual.
2. Harga modal dapat diisi atau diperbarui kapan saja.
3. Produk tanpa harga modal tetap dapat dijual.
4. Sistem tidak boleh menganggap harga modal kosong sebagai keuntungan bersih atau sebagai HPP nol yang pasti.
5. Laporan harus membedakan nilai HPP yang diketahui dan yang belum tersedia.
6. Harga modal yang digunakan pada transaksi harus disimpan sebagai snapshot agar perubahan harga modal produk tidak mengubah transaksi lama.

Jika harga modal tidak tersedia, laporan keuntungan harus diberi keterangan bahwa hasilnya merupakan estimasi berdasarkan data modal yang tersedia.

## 4.4 Rekap Keuangan

Modul ini menyediakan pencatatan dan laporan keuangan sederhana.

Fitur:
- Ringkasan omzet.
- Ringkasan pembayaran diterima.
- Ringkasan piutang atau sisa tagihan.
- Total HPP berdasarkan data modal yang tersedia.
- Laba kotor.
- Pengeluaran operasional.
- Estimasi laba bersih.
- Riwayat pemasukan dan pengeluaran.
- Filter harian, mingguan, bulanan, dan periode khusus.
- Ekspor PDF dan Excel.

### 4.4.1 Pembukuan Sederhana

Catat Laris menggunakan pendekatan pembukuan sederhana untuk UMKM, bukan sistem akuntansi penuh.

Kategori pemasukan:
- Penjualan.
- Penerimaan pembayaran tagihan.
- Pemasukan lain.

Kategori pengeluaran:
- Bahan baku.
- Gaji karyawan.
- Sewa tempat.
- Listrik dan air.
- Transportasi.
- Peralatan.
- Biaya operasional lainnya.

Sistem harus memisahkan nilai penjualan dari uang yang benar-benar diterima. Pembayaran atas transaksi yang sudah dicatat tidak boleh dianggap sebagai penjualan baru.

### 4.4.2 Rumus Keuangan

**Omzet penjualan**

Total nilai penjualan yang valid dalam periode laporan, setelah memperhitungkan diskon dan refund.

**HPP**

Jumlah kuantitas produk terjual dikalikan harga modal snapshot yang tersedia.

**Laba kotor**

`Laba Kotor = Omzet - HPP`

**Estimasi laba bersih**

`Estimasi Laba Bersih = Laba Kotor - Pengeluaran Operasional`

**Margin keuntungan**

`Margin = (Estimasi Laba Bersih / Omzet) × 100%`

Jika omzet bernilai nol, margin ditampilkan sebagai tidak tersedia.

Laporan harus menampilkan indikator kelengkapan data modal agar pengguna mengetahui apakah estimasi laba dapat dipercaya sepenuhnya.

### 4.4.3 Pengelolaan Pengeluaran

Fitur:
- Tambah pengeluaran.
- Edit pengeluaran.
- Hapus dengan konfirmasi.
- Kategori pengeluaran.
- Nominal.
- Tanggal pengeluaran.
- Catatan.
- Riwayat pengeluaran.

Setiap perubahan pengeluaran harus tercatat secara konsisten dalam laporan periode terkait.

## 4.5 Kalkulator Laba

Modul ini membantu pengguna melakukan simulasi keuangan usaha.

Fitur:
- Kalkulator laba per produk.
- Kalkulator margin keuntungan.
- Kalkulator harga jual.
- Kalkulator estimasi keuntungan harian.
- Kalkulator Break-Even Point (BEP).
- Simulasi perubahan harga jual dan biaya modal.

Rumus laba produk:

`Laba per Produk = Harga Jual - Harga Modal`

Rumus margin produk:

`Margin = (Laba per Produk / Harga Jual) × 100%`

Untuk BEP:

`BEP Unit = Biaya Tetap / (Harga Jual per Unit - Biaya Variabel per Unit)`

Kalkulator harus memberikan keterangan bahwa hasilnya merupakan simulasi dan bukan laporan transaksi aktual.

## 4.6 Kritik & Saran

Modul ini menjadi saluran komunikasi antara pengguna dan pengembang.

Kategori:
- Kritik.
- Saran.
- Keluhan.
- Laporan bug.
- Permintaan fitur.

Fitur:
- Formulir masukan.
- Deskripsi.
- Lampiran screenshot opsional.
- Informasi versi aplikasi.
- Informasi platform.
- Status pengiriman.

Fitur ini membutuhkan koneksi internet. Jika perangkat offline, aplikasi menampilkan informasi bahwa pengguna harus terhubung ke internet untuk mengirim masukan.

Draf masukan dapat disimpan secara lokal sebelum dikirim.

---

# 5. Keamanan Aplikasi

## 5.1 Autentikasi PIN

Catat Laris menggunakan PIN sebagai mekanisme keamanan untuk membuka aplikasi.

Fitur:
- Pembuatan PIN saat aktivasi keamanan.
- Verifikasi PIN saat membuka aplikasi.
- Konfirmasi PIN saat penggantian.
- Pengaturan aktif/nonaktif keamanan PIN.
- Penguncian aplikasi setelah tidak aktif dalam jangka waktu tertentu.
- Pengaturan waktu penguncian otomatis.

Aturan:
1. PIN tidak disimpan dalam bentuk teks biasa.
2. PIN disimpan menggunakan mekanisme hash yang aman dan salt.
3. Percobaan PIN yang salah dibatasi dengan jeda atau mekanisme pengamanan.
4. Pengguna harus memverifikasi PIN lama sebelum mengganti PIN.
5. PIN aplikasi tidak boleh menjadi bagian dari file backup.
6. Pengguna harus memperoleh mekanisme pemulihan yang aman apabila lupa PIN.

Pengamanan database dan backup tetap perlu diperhatikan. PIN tidak menggantikan enkripsi file backup.

---

# 6. Refund dan Pembatalan Transaksi

## 6.1 Dukungan Refund

Catat Laris mendukung refund penuh dan parsial.

**Refund penuh:** seluruh nilai transaksi dikembalikan kepada pelanggan.

**Refund parsial:** hanya sebagian item atau sebagian nilai transaksi yang dikembalikan.

Fitur:
- Refund dari riwayat transaksi.
- Pemilihan item yang direfund.
- Pengaturan kuantitas refund.
- Input nominal refund.
- Alasan refund.
- Tanggal refund.
- Metode pengembalian dana.
- Riwayat refund.

## 6.2 Aturan Bisnis Refund

1. Refund hanya dapat dilakukan terhadap transaksi yang valid.
2. Total refund tidak boleh melebihi nilai transaksi yang dapat dikembalikan.
3. Refund parsial dapat dilakukan lebih dari satu kali selama batas pengembalian belum terlampaui.
4. Refund harus menyimpan referensi transaksi awal.
5. Transaksi awal tidak boleh dihapus ketika refund dilakukan.
6. Refund harus memengaruhi laporan penjualan dan keuntungan.
7. Pengembalian stok dilakukan berdasarkan kondisi barang dan kebijakan pengguna.
8. Refund atas transaksi yang belum lunas tidak boleh melebihi pembayaran yang benar-benar diterima pelanggan.
9. Jika transaksi memiliki sisa tagihan, sistem harus memperbarui sisa tagihan secara konsisten ketika terjadi pembatalan atau penyesuaian.

Setiap refund memiliki status dan riwayat sendiri agar dapat diaudit.

---

# 7. Manajemen Inventori

Modul inventori bersifat opsional.

Fitur:
- Aktif/nonaktif pelacakan stok per produk.
- Stok awal.
- Penambahan stok.
- Pengurangan stok.
- Riwayat pergerakan stok.
- Stok minimum.
- Peringatan stok menipis.
- Penyesuaian stok manual.

Aturan:
1. Produk tanpa pelacakan stok tidak dibatasi jumlah penjualannya oleh sistem.
2. Produk dengan pelacakan stok akan mengalami pengurangan stok setelah transaksi sesuai aturan transaksi yang ditetapkan.
3. Refund dapat mengembalikan stok apabila barang memang layak dijual kembali.
4. Semua perubahan stok harus tercatat dalam stock movement.
5. Sistem dapat memberikan peringatan ketika stok tidak mencukupi.

---

# 8. Backup dan Restore

## 8.1 Backup

Fitur:
- Backup manual.
- Backup otomatis ketika aplikasi aktif.
- Riwayat backup.
- Pemilihan lokasi penyimpanan.
- Ekspor file backup.
- Opsi enkripsi backup.

File backup mencakup:
- Database lokal.
- Foto produk.
- Informasi konfigurasi yang diperlukan.

Format backup menggunakan arsip ZIP dengan manifest dan checksum untuk pemeriksaan integritas.

Jika enkripsi diaktifkan, file backup menggunakan enkripsi AES-256 melalui implementasi pustaka yang telah diaudit.

## 8.2 Restore

Fitur:
- Memilih file backup.
- Memeriksa integritas backup.
- Konfirmasi pemulihan.
- Pemulihan database dan aset.
- Penanganan versi database.
- Pemberitahuan hasil pemulihan.

Sebelum proses restore, sistem harus menyarankan pengguna melakukan backup terhadap data saat ini.

Backup tidak boleh memuat PIN dalam bentuk yang dapat digunakan untuk membuka aplikasi.

---

# 9. Arsitektur Sistem

## 9.1 Teknologi Utama

| Komponen | Teknologi |
|---|---|
| Framework | Flutter |
| Bahasa | Dart |
| State Management | Riverpod |
| Routing | GoRouter |
| Database lokal | SQLite |
| Database ORM | Drift |
| Model data | Freezed |
| Serialisasi | JSON Serializable |
| Penyimpanan konfigurasi | SharedPreferences |
| Penyimpanan aman | Flutter Secure Storage |
| File management | Path Provider |
| Pemilihan file | File Picker |
| Gambar | Image Picker |
| Ekspor PDF | pdf, printing |
| Ekspor Excel | excel |
| Backup archive | archive |
| Grafik | fl_chart |
| ID unik | uuid |
| Format tanggal dan angka | intl |
| Backend kritik & saran | Supabase |

Supabase digunakan untuk kebutuhan pengiriman kritik dan saran, bukan sebagai database transaksi utama pada MVP.

## 9.2 Pola Arsitektur

Menggunakan pendekatan Feature-First dengan prinsip Clean Architecture.

Struktur direktori:

```text
lib/
├── app/
│   ├── app.dart
│   ├── router/
│   └── theme/
│
├── core/
│   ├── constants/
│   ├── database/
│   ├── errors/
│   ├── security/
│   ├── services/
│   └── utils/
│
├── features/
│   ├── dashboard/
│   ├── pos/
│   ├── products/
│   ├── categories/
│   ├── transactions/
│   ├── payments/
│   ├── refunds/
│   ├── finance/
│   ├── expenses/
│   ├── inventory/
│   ├── profit_calculator/
│   ├── backup/
│   ├── feedback/
│   ├── authentication/
│   └── settings/
│
└── main.dart
```

Setiap fitur memiliki pemisahan presentation, domain, dan data sesuai kebutuhan kompleksitas modul.

---

# 10. Rancangan Database

Database utama menggunakan SQLite melalui Drift.

## 10.1 Daftar Tabel

| Tabel | Fungsi |
|---|---|
| store_profile | Informasi toko |
| categories | Kategori produk |
| products | Data produk |
| product_variants | Varian produk |
| modifier_groups | Grup tambahan produk |
| product_modifiers | Relasi produk dengan modifier |
| modifier_group_items | Pilihan tambahan produk |
| sales | Data transaksi penjualan |
| sale_items | Detail produk transaksi |
| sale_item_modifiers | Detail tambahan produk |
| payments | Riwayat pembayaran |
| refunds | Data refund |
| refund_items | Detail item refund |
| expenses | Pengeluaran usaha |
| expense_categories | Kategori pengeluaran |
| stock_movements | Riwayat perubahan stok |
| inventory_settings | Pengaturan inventori |
| profit_calculations | Riwayat simulasi laba |
| app_settings | Pengaturan aplikasi |
| backup_history | Riwayat backup |

## 10.2 Relasi Utama

- Satu kategori memiliki banyak produk.
- Satu produk dapat memiliki banyak varian.
- Satu transaksi memiliki banyak item penjualan.
- Satu transaksi dapat memiliki beberapa pembayaran.
- Satu transaksi dapat memiliki beberapa refund.
- Satu refund dapat memiliki beberapa item refund.
- Satu produk dapat memiliki banyak catatan pergerakan stok.
- Satu kategori pengeluaran memiliki banyak pengeluaran.

## 10.3 Prinsip Integritas Data

1. Seluruh ID menggunakan UUID.
2. Nilai Rupiah disimpan sebagai integer.
3. Harga jual dan modal transaksi disimpan sebagai snapshot.
4. Transaksi historis tidak boleh berubah ketika data produk diperbarui.
5. Operasi transaksi dan perubahan stok harus menggunakan database transaction.
6. Data transaksi tidak dihapus secara permanen melalui proses pembatalan biasa.
7. Perubahan penting harus memiliki jejak waktu dan referensi transaksi.
8. Perubahan skema database harus menggunakan migration.
9. Penghapusan data yang memiliki relasi harus mengikuti aturan referensial yang jelas.

## 10.4 Aturan Snapshot Keuangan

Setiap sale item menyimpan:
- Nama produk saat transaksi.
- Harga jual saat transaksi.
- Harga modal saat transaksi jika tersedia.
- Kuantitas.
- Diskon.
- Nilai subtotal.

Dengan demikian, perubahan harga produk tidak memengaruhi laporan transaksi historis.

Jika harga modal tidak tersedia saat transaksi, snapshot modal harus bernilai null, bukan otomatis nol.

---

# 11. Aturan Bisnis Keuangan

## 11.1 Pemisahan Penjualan dan Pembayaran

Catat Laris harus membedakan:

- Nilai penjualan.
- Uang yang sudah diterima.
- Sisa tagihan pelanggan.
- Pengembalian dana.
- Pengeluaran usaha.

Pembayaran lanjutan atas transaksi lama bukan transaksi penjualan baru.

## 11.2 Pencatatan Refund

Refund harus mengurangi nilai penjualan bersih dalam periode laporan berdasarkan tanggal refund.

Laporan juga harus dapat menampilkan:
- Nilai transaksi awal.
- Nilai refund.
- Nilai penjualan setelah refund.
- Nilai pembayaran yang diterima.
- Nilai dana yang dikembalikan.

## 11.3 Estimasi Keuntungan

Apabila terdapat produk dengan harga modal kosong, sistem harus menunjukkan bahwa perhitungan HPP dan keuntungan belum sepenuhnya lengkap.

Jangan menyajikan estimasi laba sebagai laba aktual yang pasti.

---

# 12. Kebutuhan Non-Fungsional

## 12.1 Performa

- Aplikasi harus dapat membuka dashboard dengan cepat pada perangkat yang memenuhi spesifikasi minimum.
- Pencarian produk harus responsif.
- Transaksi harus tersimpan secara atomik.
- Operasi database tidak boleh membuat antarmuka macet.

## 12.2 Keandalan

- Data transaksi tidak boleh hilang ketika aplikasi tertutup secara tidak normal.
- Database harus memiliki mekanisme migration.
- Backup harus dapat diverifikasi.
- Restore harus menangani file yang rusak atau tidak kompatibel.

## 12.3 Keamanan

- PIN disimpan menggunakan mekanisme hash yang aman.
- Data sensitif tidak ditampilkan pada log.
- Backup dapat dienkripsi.
- Validasi dilakukan pada input nominal, jumlah barang, dan transaksi.
- Pengiriman kritik dan saran menggunakan koneksi HTTPS.

## 12.4 Kompatibilitas

Antarmuka harus menyesuaikan ukuran layar desktop dan mobile tanpa mengorbankan fungsi utama.

---

# 13. Prioritas Pengembangan

## 13.1 MVP

Fitur yang wajib tersedia pada rilis awal:

- PIN aplikasi.
- Dashboard.
- Manajemen produk dan kategori.
- Harga modal opsional.
- Kasir dan keranjang.
- Pembayaran lunas, belum lunas, dan sebagian.
- Riwayat pembayaran.
- Riwayat transaksi.
- Refund penuh dan parsial.
- Rekap keuangan sederhana.
- Pencatatan pengeluaran.
- Kalkulator laba.
- Backup dan restore lokal.

## 13.2 Fitur Pengembangan Lanjutan

- Inventori yang lebih lengkap.
- Varian dan modifier produk.
- Ekspor laporan yang lebih fleksibel.
- Kritik dan saran berbasis internet.
- Analisis produk terlaris.
- Penyempurnaan notifikasi dan pengingat.

## 13.3 Fitur di Luar MVP

- Sinkronisasi cloud.
- Multi-cabang.
- Multi-kasir real-time.
- Integrasi payment gateway.
- Integrasi marketplace.
- Pemesanan online.
- Manajemen resep dan bahan baku.
- Analitik berbasis AI.

---

# 14. Roadmap Pengembangan

Estimasi pengembangan: 5–6 bulan, bergantung pada kapasitas tim dan pengujian lintas platform.

| Tahap | Durasi | Fokus |
|---|---|---|
| 1. Foundation | Minggu 1–3 | Setup Flutter, arsitektur, database, tema |
| 2. Product Management | Minggu 4–6 | Produk, kategori, varian, harga modal |
| 3. POS | Minggu 7–10 | Keranjang, transaksi, pembayaran, struk |
| 4. Finance | Minggu 11–14 | Pembukuan, pengeluaran, refund, kalkulator laba |
| 5. Inventory & Backup | Minggu 15–18 | Stok, backup, restore, keamanan |
| 6. Stabilization | Minggu 19–24 | Kritik & saran, pengujian, optimasi, rilis |

---

# 15. Pengujian dan Kriteria Penerimaan

## 15.1 Pengujian PIN

- Aplikasi dapat dikunci menggunakan PIN.
- PIN yang benar dapat membuka aplikasi.
- PIN yang salah ditolak.
- PIN tidak tersimpan sebagai teks biasa.
- Penggantian PIN memerlukan verifikasi.

## 15.2 Pengujian Produk

- Produk dapat disimpan tanpa harga modal.
- Produk dapat disimpan dengan harga modal.
- Perubahan harga tidak mengubah transaksi historis.
- Produk dapat diaktifkan dan dinonaktifkan.

## 15.3 Pengujian Pembayaran

- Transaksi lunas tercatat dengan benar.
- Transaksi belum lunas memiliki sisa tagihan.
- Pembayaran sebagian memperbarui sisa tagihan.
- Pembayaran lanjutan tercatat tanpa membuat penjualan baru.

## 15.4 Pengujian Refund

- Refund penuh dapat diproses.
- Refund parsial dapat diproses.
- Total refund tidak dapat melebihi batas transaksi.
- Riwayat refund dapat ditampilkan.
- Laporan keuangan menyesuaikan refund.
- Perubahan stok mengikuti kebijakan refund.

## 15.5 Pengujian Pembukuan

- Omzet dihitung dari transaksi yang valid setelah refund.
- HPP dihitung berdasarkan snapshot modal yang tersedia.
- Data modal yang kosong ditandai dengan jelas.
- Pengeluaran mengurangi estimasi laba bersih.
- Penerimaan pembayaran tidak dihitung sebagai penjualan baru.

## 15.6 Pengujian Offline

- Pengguna dapat mencatat transaksi tanpa internet.
- Pengguna dapat mengelola produk tanpa internet.
- Pengguna dapat melihat laporan lokal tanpa internet.
- Kritik dan saran menampilkan pemberitahuan ketika offline.
- Backup dan restore lokal dapat berjalan tanpa internet.

---

# 16. Risiko dan Mitigasi

| Risiko | Mitigasi |
|---|---|
| Perangkat rusak atau hilang | Backup manual dan otomatis |
| File backup rusak | Checksum dan validasi arsip |
| Lupa PIN | Mekanisme pemulihan yang aman |
| Kesalahan perhitungan keuntungan | Pengujian rumus dan validasi data |
| Harga modal tidak tersedia | Penanda kelengkapan data modal |
| Refund tidak konsisten | Validasi batas refund dan riwayat |
| Data stok tidak sesuai | Stock movement dan transaksi atomik |
| Perbedaan platform | Pengujian Windows, Android, dan iOS |
| Database tidak kompatibel | Database migration |
| Backup tidak membawa foto | Pengarsipan aset dan database bersama |

---

# 17. Indikator Keberhasilan Produk

Keberhasilan Catat Laris akan diukur melalui:

1. Pengguna dapat mencatat transaksi tanpa koneksi internet.
2. Proses transaksi dapat diselesaikan dengan langkah yang sederhana.
3. Laporan keuangan konsisten dengan data transaksi.
4. Pembayaran sebagian dan refund dapat diproses tanpa inkonsistensi.
5. Backup dapat dipulihkan dengan baik.
6. Aplikasi berjalan stabil pada platform yang didukung.
7. Pengguna dapat memahami omzet, pengeluaran, dan estimasi keuntungan.

---

# 18. Kesimpulan

Catat Laris versi 1.1 merupakan aplikasi kasir dan manajemen usaha yang dirancang untuk membantu UMKM kuliner mengelola operasional secara lebih praktis.

Dengan pendekatan offline-first, dukungan keamanan PIN, harga modal opsional, pembayaran fleksibel, refund penuh maupun parsial, serta pembukuan sederhana, Catat Laris tidak hanya berfungsi sebagai alat pencatat penjualan, tetapi juga sebagai sarana untuk memahami kondisi usaha.

Fokus utama pengembangan adalah menghasilkan aplikasi yang stabil, mudah digunakan, menjaga integritas data, dan dapat dikembangkan secara bertahap sesuai kebutuhan UMKM.

**Catat Laris — Catat Penjualan, Pantau Keuntungan, Kembangkan Usaha.**