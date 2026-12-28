# Dokumentasi Implementasi Sistem Inventory Sarang Vapers

## Catatan penggunaan

Dokumen ini merupakan bahan tambahan siap-adaptasi untuk bagian perancangan dan implementasi skripsi. Isinya disusun dari kode aplikasi dan berkas migrasi basis data yang tersedia di proyek, bukan dari perkiraan fitur. Sebelum dimasukkan ke naskah final, cocokkan kembali dengan hasil wawancara/observasi, konfigurasi Supabase yang benar-benar dipakai, dan hasil pengujian. Klaim angka performa, akurasi, atau dampak operasional tidak dicantumkan karena belum dibuktikan oleh kode maupun hasil uji.

## 1. Gambaran arsitektur implementasi

Sistem Inventory Sarang Vapers dibuat menggunakan Nuxt 3 dengan Vue 3 dan TypeScript pada sisi antarmuka. Aplikasi menggunakan modul `@nuxtjs/supabase` dan Supabase JavaScript Client untuk autentikasi serta operasi data. Sebagian operasi administratif dilakukan melalui endpoint server Nuxt, sedangkan aturan transaksi dan beberapa proses katalog dijalankan melalui fungsi PostgreSQL (RPC). Detail arsitektur ditunjukkan pada **Gambar 1**.

Alur umumnya adalah: pengguna membuka aplikasi dan memperoleh sesi melalui Supabase Auth; middleware Nuxt mengarahkan pengguna yang belum masuk ke halaman login; setelah masuk, role dibaca dari `app_metadata`; halaman dan aksi tertentu ditampilkan sesuai permission pada aplikasi; data dibaca atau ditulis ke PostgreSQL melalui Supabase; transaksi stok diproses melalui RPC `create_transaction` dan dicatat ke riwayat/log.

Nuxt menyediakan kemampuan rendering server maupun klien, tetapi keberadaan Nuxt saja tidak membuktikan bahwa proses data pada aplikasi berjalan secara real-time atau bahwa target latensi tertentu telah tercapai. Di kode yang ditinjau tidak ditemukan subscription Supabase Realtime. Pengambilan data dashboard dilakukan melalui query, termasuk query statistik transaksi untuk 30 hari terakhir.

![Gambar 1. Arsitektur aplikasi dan jalur akses data](arsitektur-sistem.svg)

## 2. Fungsi dan modul aplikasi

| Modul | Fungsi yang tersedia pada kode | Implementasi utama |
|---|---|---|
| Autentikasi | Registrasi email/password, login, konfirmasi email sesuai konfigurasi Supabase, dan logout | `pages/login.vue`, `middleware/auth.global.ts` |
| Dashboard | Ringkasan produk aktif, nilai stok, stok rendah, mutasi, daftar transaksi, dan grafik untuk role yang berhak | `pages/index.vue`, `composables/useInventory.ts` |
| Produk | Pencarian/filter produk, data SKU, harga, stok, satuan, kategori, merek, status aktif, dan perubahan data bagi role pengelola | `pages/products.vue`, `composables/useInventory.ts` |
| Kategori dan merek | Membaca serta mengelola kategori/merek sesuai kontrol role pada antarmuka dan kebijakan basis data terkait | `pages/categories.vue`, `pages/brands.vue` |
| Stok keluar | Memilih produk, memvalidasi kuantitas terhadap stok tersedia, lalu mencatat transaksi keluar | `pages/stock-out.vue`, RPC `create_transaction` |
| Pembelian/stok masuk | Membuat invoice supplier, memasukkan item dan pajak, mengubah status invoice, mem-posting stok, serta mengelola pembayaran/jatuh tempo | `pages/stock-in.vue`, `pages/due-invoices.vue`, fungsi RPC invoice |
| Riwayat dan log | Melihat transaksi serta merekam pembuatan/perubahan transaksi; perubahan kuantitas memperbarui stok terkait | `pages/transactions.vue`, tabel `transaction_logs` |
| Supplier | Melihat, menambah, memperbarui, dan menghapus data supplier; tampilan manajemen dibatasi pada Admin/Super Admin | `pages/suppliers.vue` |
| Varian dan bundling | Menyimpan atribut varian dan mengelola bundling produk beserta perhitungan modal/harga | `pages/variants.vue`, `pages/bundles.vue`, RPC bundling |
| QR warehouse | Membuat QR label produk, mencetak satu atau beberapa label, dan membaca QR memakai kamera perangkat | `pages/warehouse-qr.vue`, `qrcode`, `html5-qrcode` |
| Pengguna dan role | Super Admin melihat daftar akun serta mengubah role melalui endpoint server; matriks permission menunjukkan aturan antarmuka | `pages/permissions.vue`, `server/api/admin/users.*` |

### 2.1 Uraian fungsi utama

**`useInventory()`** mengelompokkan operasi data yang dipakai oleh halaman. Fungsi pembacaan seperti `getProducts`, `getTransactions`, `getCategories`, `getSuppliers`, dan `getPurchaseInvoices` melakukan query Supabase dan melemparkan error bila query gagal. Fungsi perubahan data meliputi CRUD produk/kategori/merek/supplier, transaksi, invoice pembelian, bundling, dan statistik dashboard. Dengan demikian, composable ini menjadi lapisan akses data di sisi aplikasi, bukan pengganti kebijakan akses pada server/database.

**Pencatatan transaksi stok** menggunakan RPC `create_transaction` sebagai jalur utama. Fungsi PostgreSQL memeriksa tipe transaksi (`in`/`out`), jumlah positif, dan kecukupan stok untuk transaksi keluar, kemudian menulis transaksi serta memperbarui stok produk. Trigger terpisah mencatat pembuatan transaksi untuk audit. Pada composable terdapat jalur fallback jika RPC gagal yang mencoba insert transaksi dan memperbarui stok dari klien; operasi fallback ini bukan satu transaksi atomik, dan error pada pembacaan/pembaruan stok tidak diperiksa secara eksplisit. Karena itu, hasil pengujian integritas stok harus mengevaluasi jalur ini; jangan menyebut semua transaksi dijamin atomik sebelum fallback ditangani atau dibuktikan aman.

**Invoice pembelian** menyimpan header invoice dan detail barang, menghitung subtotal/pajak/total melalui fungsi basis data, dan baru menerapkan stok ketika invoice memenuhi status yang dipersyaratkan (`success` dan `posted`). Item invoice yang diposting menghasilkan transaksi masuk yang tertaut ke item invoice. Pembayaran dicatat sebagai status invoice, bukan sebagai modul akuntansi umum.

**Dashboard** menghitung indikator berdasarkan produk aktif dan transaksi. Produk disebut stok rendah jika nilai `stock` kurang dari atau sama dengan `min_stock` milik produk. Data mutasi dashboard dibatasi pada 30 hari terakhir pada fungsi statistik. Ini adalah peringatan visual di dashboard; tidak ditemukan implementasi pengiriman email, notifikasi terjadwal, atau threshold yang dihitung per kategori.

## 3. Autentikasi dan otorisasi

### 3.1 Autentikasi (AuthN)

Autentikasi menggunakan **Supabase Auth dengan email dan password**. Halaman login memakai `signInWithPassword`, sedangkan pendaftaran memakai `signUp`. Aplikasi memeriksa isian nama, format isian yang diperlukan, panjang password minimal enam karakter, dan kecocokan konfirmasi password. Apabila konfirmasi email diaktifkan pada proyek Supabase, pengguna perlu mengonfirmasi alamat email sebelum sesi login tersedia. Sesi yang dikelola Supabase digunakan untuk permintaan data dan endpoint server.

Middleware global memeriksa `useSupabaseUser()`: pengguna tanpa sesi diarahkan ke `/login`, sedangkan pengguna yang sudah masuk tidak diarahkan kembali ke halaman login. Logout memanggil `signOut` dengan cakupan global, menghapus cache role di sisi klien, kemudian mengarahkan pengguna ke login.

### 3.2 Otorisasi (AuthZ) dan role

Sistem mengenal tiga nilai role: `SuperAdmin`, `Admin`, dan `Staff`. Aplikasi membaca klaim role dari `app_metadata` Supabase, yang dikelola dari sisi server. `user_metadata` dan `localStorage` bukan sumber otorisasi; bila role tepercaya tidak tersedia, aplikasi menggunakan role minimum `Staff`. Cache lokal hanya membantu tampilan.

Pengelolaan role dilakukan melalui endpoint server. Endpoint memvalidasi access token menggunakan Supabase Auth, memeriksa bahwa pemanggil memiliki role `SuperAdmin`, lalu menggunakan service-role key di server untuk membaca atau memperbarui `app_metadata` target. Service-role key tidak boleh diekspos ke browser. Proses setup Super Admin pertama memeriksa email yang diizinkan pada konfigurasi server, status konfirmasi email, dan ketiadaan Super Admin yang sudah ada.

Matriks permission yang didefinisikan di `usePermissionSystem()`:

| Permission | SuperAdmin | Admin | Staff |
|---|---:|---:|---:|
| Melihat dashboard item | Ya | Ya | Ya |
| Melihat daftar produk | Ya | Ya | Ya |
| Mengubah produk | Ya | Ya | Tidak |
| Mengelola kategori | Ya | Ya | Tidak |
| Mengelola supplier | Ya | Ya | Tidak |
| Mengedit transaksi | Ya | Ya | Tidak |
| Melihat dashboard penjualan | Ya | Tidak | Tidak |
| Melihat halaman permission | Ya | Tidak | Tidak |
| Mengelola akun dan role | Ya | Tidak | Tidak |

Matriks ini adalah permission sisi aplikasi. Beberapa halaman operasional (misalnya stok masuk, stok keluar, riwayat transaksi, dan QR warehouse) tidak dibungkus oleh pemeriksaan role yang sama pada navigasi/halaman; karena itu jangan mengklaim bahwa seluruh halaman dibatasi eksklusif sesuai tabel di atas.

### 3.3 Catatan keamanan Row Level Security

RLS diaktifkan pada tabel-tabel yang didefinisikan dalam migrasi, tetapi **RLS aktif tidak otomatis berarti semua operasi sudah dibatasi berdasarkan role**. Migrasi awal memberi sebagian kebijakan baca/tulis kepada `anon` dan/atau semua pengguna terautentikasi. Migrasi berikutnya memperketat beberapa operasi, misalnya pengelolaan kategori, merek, supplier, dan pengeditan transaksi; namun kebijakan dan hak eksekusi berbeda antar-tabel/fungsi. Sebagai contoh, kebijakan produk dan transaksi berasal dari aturan yang lebih permisif, dan beberapa RPC invoice diberi hak eksekusi kepada `anon` serta `authenticated`.

Oleh sebab itu, rumusan akademik yang akurat adalah: aplikasi menerapkan autentikasi Supabase dan kontrol role pada antarmuka/endpoint tertentu, sementara cakupan pembatasan RLS perlu dinyatakan per tabel dan diverifikasi pada konfigurasi Supabase aktual. Sebelum menyatakan sistem telah memiliki RBAC yang aman di level database, tinjau ulang kebijakan untuk semua tabel/RPC, cabut hak `anon` yang tidak diperlukan, dan uji akses menggunakan akun tiap role serta tanpa sesi.

## 4. Alur QR Code dan batas implementasi

QR Code dibuat menggunakan paket `qrcode`. Label berisi data JSON produk; payload label tunggal dapat mencakup ID, SKU, nama, stok, satuan, dan kategori, sedangkan pembuatan label massal menyertakan ID, SKU, dan nama. Pemindaian memakai `Html5Qrcode` dari kamera perangkat dengan mode kamera belakang bila tersedia. Hasil decode ditampilkan sebagai informasi produk dari isi QR.

**Pada kode yang ditinjau, hasil scan belum dipakai untuk mencari ulang produk di database dan belum menjadi pemicu pencatatan stok masuk/keluar.** Form stok masuk/keluar memilih produk melalui daftar/pencarian teks. Tidak terlihat mekanisme penolakan scan ganda dalam satu transaksi. Karena sebagian payload memuat nilai stok saat label dibuat, nilai pada QR dapat berbeda dari stok terkini. Maka QR saat ini lebih tepat dideskripsikan sebagai fasilitas pembuatan/pemindaian label identifikasi, bukan otomatisasi transaksi stok end-to-end.

![Gambar 2. Alur QR yang benar-benar diimplementasikan](alur-qr-aktual.svg)

## 5. Rancangan basis data

Gambar 3 menunjukkan entitas inti yang ditemukan pada migrasi. Identitas akun berada pada Supabase Auth (`auth.users`), bukan pada tabel aplikasi bernama `users`. Relasi `transaction_logs.changed_by` merujuk ke akun Auth; tabel log perubahan menyimpan aksi, waktu, dan data lama/baru. Skema berkembang melalui beberapa migrasi sehingga struktur aktual perlu disamakan dengan seluruh migrasi yang telah diterapkan pada proyek Supabase.

![Gambar 3. ERD aktual berdasarkan migrasi proyek](erd-aktual.svg)

| Entitas | Atribut/fungsi penting |
|---|---|
| `categories` | Nama kategori unik dan warna tampilan |
| `products` | SKU, kategori, merek, varian, harga, stok, stok minimum, satuan, status aktif, visibilitas |
| `brands` | Daftar merek; terhubung ke produk melalui `brand_id` |
| `transactions` | Produk, tipe masuk/keluar, kuantitas, harga unit, referensi, waktu, tautan opsional ke item invoice |
| `transaction_logs` | Aksi pembuatan/perubahan transaksi, pelaku, snapshot data lama/baru, waktu |
| `suppliers` | Nama, telepon, alamat supplier |
| `purchase_invoices` | Supplier, nomor referensi, status, status laporan/pembayaran, pajak, subtotal/total, jatuh tempo |
| `purchase_invoice_items` | Relasi invoice-produk, kuantitas, harga unit, total baris |
| `bundles` | SKU dan informasi bundling serta perhitungan biaya/harga |
| `bundle_items` | Komposisi produk dan kuantitas dalam bundling |

Skema mencakup primary key UUID, relasi foreign key, nilai unik, dan beberapa CHECK constraint. Namun keberadaan constraint tidak membuktikan bahwa keseluruhan skema telah dinormalisasi ke 3NF; klaim normalisasi perlu dibuktikan melalui analisis fungsionalitas dan dependensi atribut, bukan hanya berdasarkan penggunaan PostgreSQL.

## 6. Rencana pengujian black-box yang disarankan

Daftar berikut adalah **skenario untuk dijalankan**, bukan hasil pengujian. Isikan hasil aktual (berhasil/gagal, bukti, dan tanggal) setelah pengujian dilakukan.

| ID | Skenario | Hasil yang diharapkan |
|---|---|---|
| TC-01 | Membuka halaman terlindungi tanpa sesi | Dialihkan ke halaman login |
| TC-02 | Login dengan kredensial valid | Sesi terbentuk dan pengguna masuk ke dashboard |
| TC-03 | Mencoba mengubah role melalui endpoint tanpa role SuperAdmin | Permintaan ditolak oleh server |
| TC-04 | Stok keluar melebihi stok tersedia melalui RPC | Transaksi ditolak dan stok tidak berkurang |
| TC-05 | Mengirim kuantitas nol/negatif pada RPC transaksi | Permintaan ditolak |
| TC-06 | Membuat invoice tanpa item atau dengan kuantitas tidak valid | Invoice ditolak dan tidak ada stok yang diterapkan |
| TC-07 | Mem-posting invoice valid dengan status yang dipersyaratkan | Stok bertambah dan transaksi masuk tercatat |
| TC-08 | Membuat QR dan memindai QR yang valid | Data yang terdekode ditampilkan; stok tidak berubah |
| TC-09 | Memindai QR dengan format tidak dikenal | Tidak ada produk valid yang dikenali; tampilkan kondisi kesalahan yang sesuai |
| TC-10 | Membaca/mengubah data langsung melalui Supabase dengan role berbeda | Hak akses sesuai kebijakan RLS aktual untuk tiap tabel/RPC |

## 7. Penyesuaian yang perlu dilakukan pada naskah proposal

| Pernyataan pada draft | Penyesuaian berdasarkan kode |
|---|---|
| Scanner menggunakan `jsQR` | Ganti menjadi `html5-qrcode` untuk pemindaian dan `qrcode` untuk pembuatan QR |
| QR scan otomatis mencatat barang masuk/keluar dan mendeteksi scan ganda | Nyatakan scan saat ini hanya mendekode/menampilkan payload QR; belum terhubung ke transaksi stok atau pencegahan duplikasi |
| Low-stock mengirim email/notifikasi terjadwal dan memakai threshold per kategori | Nyatakan alert visual dashboard dihitung dari `products.min_stock`; notifikasi terjadwal/email belum ditemukan |
| Data tersinkron real-time melalui Supabase Realtime | Hapus klaim real-time; kode yang ditinjau melakukan query saat pemuatan/refresh dan tidak menunjukkan subscription Realtime |
| RLS sepenuhnya membatasi data sesuai role | Batasi klaim; kebijakan berbeda per tabel dan beberapa hak masih luas. Verifikasi serta perbaiki policy sebelum membuat klaim keamanan penuh |
| Ada tabel `users` yang menyimpan data akun | Jelaskan akun disimpan di Supabase Auth; metadata role berada pada `app_metadata` |
| Sistem menyediakan ekspor laporan PDF | Tidak ditemukan pada kode yang ditinjau; hapus atau implementasikan dan uji dahulu |
| Sistem telah mencapai akurasi scan ≥99% atau respons <2 detik | Cantumkan hanya setelah pengukuran dengan prosedur, sampel, dan hasil uji yang dapat direproduksi |

## 8. Pemetaan sumber implementasi

Keterangan disusun dengan memeriksa berkas berikut pada proyek:

- `[K1]` `pages/login.vue`, `middleware/auth.global.ts` — registrasi, login, dan pemeriksaan sesi.
- `[K2]` `composables/usePermissionSystem.ts`, `components/RoleGate.vue` — pembacaan role dan permission sisi aplikasi.
- `[K3]` `server/api/admin/users.get.ts`, `server/api/admin/users.patch.ts`, `server/api/setup/initial-superadmin.post.ts` — administrasi role dan bootstrap Super Admin.
- `[K4]` `composables/useInventory.ts` — operasi CRUD, dashboard, transaksi, invoice, dan bundling.
- `[K5]` `pages/warehouse-qr.vue` — pembuatan label dan proses pemindaian QR.
- `[K6]` `supabase/migrations/*.sql` — tabel, relasi, trigger, RPC, dan kebijakan RLS.

