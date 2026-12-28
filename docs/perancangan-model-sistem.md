# Perancangan Model Sistem Sarang Vapers

Dokumen ini merangkum model fungsional dan data aplikasi inventory Sarang Vapers berdasarkan halaman Nuxt, composable, endpoint server, dan seluruh migrasi Supabase yang tersedia di proyek. Diagram menggunakan Mermaid dan dapat dibaca melalui Markdown Preview di VS Code.

> **Batas model:** role pada diagram menggambarkan kontrol akses aplikasi yang terlihat di kode. RLS dan hak eksekusi RPC berbeda antar-tabel/fungsi; diagram ini bukan pernyataan bahwa seluruh akses basis data telah dibatasi seragam berdasarkan role.

## 1. Use case diagram

```mermaid
flowchart LR
    Visitor[Pengunjung]
    Staff[Staff]
    Admin[Admin]
    SuperAdmin[Super Admin]
    Auth[Supabase Auth]
    DB[(Supabase Database)]

    subgraph System["Sistem Inventory Sarang Vapers"]
        UC01([UC-01 Masuk / Daftar / Keluar])
        UC02([UC-02 Melihat dashboard])
        UC03([UC-03 Melihat dan mencari produk])
        UC04([UC-04 Mengelola produk])
        UC05([UC-05 Mengelola kategori dan brand])
        UC06([UC-06 Mengelola varian dan bundling])
        UC07([UC-07 Mengelola visibilitas dan ekspor katalog])
        UC08([UC-08 Mencatat stok keluar])
        UC09([UC-09 Membuat dan mengelola invoice pembelian])
        UC10([UC-10 Mengelola supplier])
        UC11([UC-11 Melihat riwayat transaksi dan log])
        UC12([UC-12 Mengubah transaksi])
        UC13([UC-13 Membuat, mencetak, dan memindai QR])
        UC14([UC-14 Melihat permission dan mengelola role akun])
    end

    Visitor --> UC01
    Staff --> UC01
    Admin --> UC01
    SuperAdmin --> UC01

    Staff --> UC02
    Staff --> UC03
    Staff --> UC08
    Staff --> UC09
    Staff --> UC11
    Staff --> UC13
    Admin --> UC02
    Admin --> UC03
    Admin --> UC04
    Admin --> UC05
    Admin --> UC06
    Admin --> UC07
    Admin --> UC08
    Admin --> UC09
    Admin --> UC10
    Admin --> UC11
    Admin --> UC12
    Admin --> UC13
    SuperAdmin --> UC02
    SuperAdmin --> UC03
    SuperAdmin --> UC04
    SuperAdmin --> UC05
    SuperAdmin --> UC06
    SuperAdmin --> UC07
    SuperAdmin --> UC08
    SuperAdmin --> UC09
    SuperAdmin --> UC10
    SuperAdmin --> UC11
    SuperAdmin --> UC12
    SuperAdmin --> UC13
    SuperAdmin --> UC14

    UC01 -. autentikasi sesi .-> Auth
    UC14 -. daftar akun dan perubahan role .-> Auth
    UC02 -. query ringkasan .-> DB
    UC03 -. query katalog .-> DB
    UC04 -. CRUD produk .-> DB
    UC05 -. CRUD kategori / brand .-> DB
    UC06 -. data varian / bundling .-> DB
    UC08 -. RPC transaksi .-> DB
    UC09 -. RPC invoice dan stok .-> DB
    UC10 -. CRUD supplier .-> DB
    UC11 -. baca transaksi / log .-> DB
    UC12 -. RPC update transaksi .-> DB
```

Role Admin mencakup kemampuan operasional Staff; Super Admin mencakup kemampuan Admin dan dapat mengelola role akun. Halaman katalog dan beberapa aksi operasional dilindungi di antarmuka, sementara batas server/database tetap mengikuti policy dan RPC masing-masing. QR dibuat di browser dan hasil scan hanya menampilkan payload, bukan membaca ulang data atau mencatat stok.

## 2. Deskripsi use case

### UC-01 — Masuk, daftar, dan keluar

- **Aktor:** Pengunjung atau pengguna terdaftar.
- **Prasyarat:** Aplikasi terhubung ke Supabase Auth. Untuk daftar, pendaftaran email diizinkan.
- **Alur utama:** Pengguna mengisi email dan password; memilih masuk atau daftar; sistem meminta Supabase memvalidasi kredensial/membuat akun; setelah sesi tersedia, pengguna diarahkan ke dashboard. Pengguna yang keluar memilih logout dan sesi diakhiri.
- **Alternatif/kesalahan:** Isian tidak valid, kredensial salah, atau pendaftaran gagal menampilkan kesalahan. Jika konfirmasi email aktif, akun perlu mengonfirmasi email sebelum dapat memperoleh sesi.
- **Hasil:** Sesi autentikasi terbentuk atau diakhiri. Middleware mengarahkan pengguna tanpa sesi ke halaman login.

### UC-02 — Melihat dashboard

- **Aktor:** Staff, Admin, Super Admin.
- **Prasyarat:** Pengguna sudah masuk.
- **Alur utama:** Sistem membaca role dari `app_metadata`, mengambil produk dan transaksi 30 hari terakhir, menghitung jumlah produk aktif, stok rendah (`stock <= min_stock`), nilai persediaan, dan ringkasan transaksi. Informasi yang diizinkan untuk role ditampilkan.
- **Alternatif/kesalahan:** Jika query gagal, halaman menampilkan status/kesalahan pemuatan; dashboard tidak mengubah data.
- **Hasil:** Ringkasan persediaan dan/atau penjualan ditampilkan sesuai permission aplikasi.

### UC-03 — Melihat dan mencari produk

- **Aktor:** Staff, Admin, Super Admin.
- **Prasyarat:** Pengguna sudah masuk.
- **Alur utama:** Sistem membaca produk beserta relasi kategori dan brand; pengguna mencari nama/SKU atau memfilter daftar; sistem menampilkan informasi stok, harga, dan status produk.
- **Alternatif/kesalahan:** Daftar kosong atau query gagal ditampilkan sebagai keadaan kosong/kesalahan.
- **Hasil:** Data katalog tampil tanpa perubahan pada basis data.

### UC-04 — Mengelola produk

- **Aktor:** Admin, Super Admin.
- **Prasyarat:** Pengguna memiliki permission `products.update`.
- **Alur utama:** Pengguna menambah atau mengubah nama, SKU, kategori, harga, modal, stok, satuan, brand, dan atribut produk; sistem menyimpan perubahan ke `products`.
- **Alternatif/kesalahan:** SKU duplikat, data tidak valid, atau perubahan ditolak database; sistem menampilkan kesalahan. Penghapusan produk dapat ditolak jika referensi database tidak mengizinkan.
- **Hasil:** Produk tersimpan atau terhapus sesuai aturan database.

### UC-05 — Mengelola kategori dan brand

- **Aktor:** Admin, Super Admin.
- **Prasyarat:** Pengguna memiliki permission pengelolaan katalog.
- **Alur utama:** Pengguna membuat, mengubah, atau menghapus kategori/brand; sistem menyimpan perubahan dan memperbarui daftar.
- **Alternatif/kesalahan:** Nama kategori yang sudah digunakan atau kesalahan relasi ditolak database dan dilaporkan.
- **Hasil:** Data kategori atau brand diperbarui. Penghapusan kategori pada produk terkait mengosongkan `category_id`; penghapusan brand mengosongkan referensi `brand_id`.

### UC-06 — Mengelola varian dan bundling

- **Aktor:** Admin, Super Admin.
- **Prasyarat:** Produk penyusun sudah tersedia; pengguna memiliki permission pengelolaan produk.
- **Alur utama:** Untuk varian, pengguna menyimpan nama dan atribut pada produk. Untuk bundling, pengguna memilih produk serta kuantitas, menentukan margin, lalu sistem menghitung total modal dan harga jual serta menyimpan bundling beserta itemnya melalui RPC.
- **Alternatif/kesalahan:** Bundling tanpa item, jumlah tidak positif, SKU bentrok, margin tidak valid, atau biaya modal tidak valid ditolak.
- **Hasil:** Varian produk atau komposisi bundling tersimpan. Perubahan harga modal produk dapat memperbarui perhitungan bundling terkait.

### UC-07 — Mengelola visibilitas dan ekspor katalog

- **Aktor:** Staff, Admin, Super Admin.
- **Prasyarat:** Pengguna dapat melihat katalog; perubahan visibilitas memerlukan permission pengelolaan produk.
- **Alur utama:** Pengguna mencari/filter produk dan bundling, menandai produk yang siap ditampilkan, lalu mengekspor item aktif dan terlihat ke berkas JSON.
- **Alternatif/kesalahan:** Jika tidak ada item yang siap ekspor, tombol ekspor tidak aktif; kesalahan pembacaan atau ekspor ditampilkan.
- **Hasil:** Berkas JSON lokal diunduh. Ekspor bukan sinkronisasi otomatis ke platform toko.

### UC-08 — Mencatat stok keluar

- **Aktor:** Staff, Admin, Super Admin.
- **Prasyarat:** Pengguna sudah masuk; produk aktif tersedia.
- **Alur utama:** Pengguna memilih produk, mengisi jumlah, harga, referensi, dan catatan; sistem memvalidasi jumlah positif dan kecukupan stok melalui RPC `create_transaction`; transaksi dicatat, stok produk dikurangi, dan log pembuatan dibuat oleh trigger.
- **Alternatif/kesalahan:** Produk tidak dipilih, jumlah melebihi stok, atau RPC gagal; sistem menolak/menampilkan kesalahan. Terdapat jalur fallback di composable yang memasukkan transaksi lalu mengubah stok melalui query terpisah, sehingga jalur tersebut tidak atomik.
- **Hasil:** Transaksi bertipe `out` tersimpan dan stok diperbarui.

### UC-09 — Membuat dan mengelola invoice pembelian

- **Aktor:** Staff, Admin, Super Admin.
- **Prasyarat:** Supplier dan produk tersedia.
- **Alur utama:** Pengguna membuat invoice berisi supplier, produk, jumlah, harga modal, pajak, referensi, catatan, dan tanggal jatuh tempo. Sistem menyimpan invoice dan barisnya melalui `create_purchase_invoice`, serta menghitung subtotal dan total. Untuk menambah stok, pengguna mengubah status menjadi `success` dan laporan menjadi `posted`; sistem menerapkan stok dan membuat transaksi masuk tertaut ke baris invoice.
- **Alternatif/kesalahan:** Invoice tanpa item, jumlah tidak positif, harga/pajak tidak valid, atau status tidak sah ditolak. Invoice yang telah dibayar tidak dapat dikembalikan ke status yang membatalkan penerapan stok.
- **Hasil:** Invoice tersimpan; stok hanya berubah ketika memenuhi kondisi `success` dan `posted`. Status pembayaran dapat ditandai lunas setelah laporan diposting.

### UC-10 — Mengelola supplier

- **Aktor:** Admin, Super Admin.
- **Prasyarat:** Pengguna memiliki permission `suppliers.manage`.
- **Alur utama:** Pengguna melihat, menambah, mengubah, atau menghapus nama, nomor telepon, dan alamat supplier.
- **Alternatif/kesalahan:** Nama supplier duplikat atau supplier masih direferensikan invoice sehingga penghapusan ditolak oleh basis data.
- **Hasil:** Data supplier diperbarui sesuai relasi invoice.

### UC-11 — Melihat riwayat transaksi dan log

- **Aktor:** Staff, Admin, Super Admin.
- **Prasyarat:** Pengguna sudah masuk.
- **Alur utama:** Sistem membaca transaksi dengan filter tipe/produk dan menampilkan data terbaru. Role yang berhak juga membaca log pembuatan/perubahan transaksi.
- **Alternatif/kesalahan:** Jika query gagal, sistem menampilkan kesalahan dan tidak mengubah transaksi.
- **Hasil:** Riwayat dan, bila diizinkan, log audit ditampilkan.

### UC-12 — Mengubah transaksi

- **Aktor:** Admin, Super Admin.
- **Prasyarat:** Transaksi bukan transaksi invoice pembelian; role diizinkan oleh permission aplikasi dan RPC.
- **Alur utama:** Pengguna mengubah jumlah, harga per unit, catatan, atau referensi. RPC `update_transaction` mengunci/membaca transaksi, memeriksa jumlah dan kecukupan stok, menyesuaikan stok, memperbarui transaksi, lalu menulis snapshot perubahan ke `transaction_logs`.
- **Alternatif/kesalahan:** Jumlah tidak positif, stok tidak cukup, transaksi tidak ditemukan, atau transaksi berasal dari invoice; perubahan ditolak.
- **Hasil:** Transaksi dan stok konsisten diperbarui serta log perubahan tercatat.

### UC-13 — Membuat, mencetak, dan memindai QR

- **Aktor:** Staff, Admin, Super Admin.
- **Prasyarat:** Daftar produk tersedia; pemindaian memerlukan izin kamera perangkat.
- **Alur utama:** Pengguna memilih produk untuk membuat QR label satuan atau massal, lalu mencetak label; pengguna dapat membuka scanner dan memindai payload QR.
- **Alternatif/kesalahan:** Izin kamera tidak tersedia, kamera gagal dibuka, atau payload bukan JSON produk yang dikenali; hasil scan mentah/kesalahan ditampilkan.
- **Hasil:** Label QR dibuat atau isi payload ditampilkan. Pemindaian belum mencari ulang produk di database dan tidak membuat transaksi stok.

### UC-14 — Melihat permission dan mengelola role akun

- **Aktor:** Super Admin.
- **Prasyarat:** Pengguna memiliki role Super Admin yang berasal dari `app_metadata`.
- **Alur utama:** Super Admin meminta daftar akun ke endpoint server, memilih akun dan role, kemudian server memverifikasi access token dan role pemanggil sebelum memperbarui `app_metadata` akun target menggunakan Supabase Auth Admin.
- **Alternatif/kesalahan:** Sesi/token tidak valid, pemanggil bukan Super Admin, atau konfigurasi service key tidak tersedia; server menolak permintaan.
- **Hasil:** Role akun diperbarui pada Supabase Auth. Akun aplikasi tidak disimpan dalam tabel `public.users`.

## 3. Activity diagram

### 3.1 Autentikasi dan akses aplikasi

```mermaid
flowchart TD
    A([Mulai]) --> B{Sudah memiliki akun?}
    B -- Tidak --> C[Isi nama, email, password, konfirmasi]
    C --> D{Validasi form berhasil?}
    D -- Tidak --> C
    D -- Ya --> E[Supabase Auth: signUp]
    E --> F{Konfirmasi email diperlukan?}
    F -- Ya --> G[Konfirmasi melalui email]
    G --> H[Masuk dengan email dan password]
    F -- Tidak --> H
    B -- Ya --> H
    H --> I[Supabase Auth: signInWithPassword]
    I --> J{Sesi berhasil dibuat?}
    J -- Tidak --> K[Tampilkan kesalahan]
    K --> H
    J -- Ya --> L[Ambil role tepercaya dari app_metadata]
    L --> M{Role tersedia?}
    M -- Tidak --> N[Gunakan role minimum Staff]
    M -- Ya --> O[Gunakan role terverifikasi]
    N --> P[Arahkan ke dashboard]
    O --> P
    P --> Q{Pengguna memilih logout?}
    Q -- Tidak --> P
    Q -- Ya --> R[Supabase Auth: signOut]
    R --> S([Selesai])
```

### 3.2 Pencatatan stok keluar

```mermaid
flowchart TD
    A([Mulai]) --> B[Muat produk aktif dan riwayat stok keluar]
    B --> C[Pilih produk]
    C --> D[Isi jumlah, harga, referensi, catatan]
    D --> E{Produk dipilih dan jumlah valid?}
    E -- Tidak --> F[Tampilkan validasi]
    F --> C
    E -- Ya --> G[Panggil RPC create_transaction]
    G --> H{Tipe, jumlah, dan stok mencukupi?}
    H -- Tidak --> I[RPC menolak; tampilkan kesalahan]
    I --> D
    H -- Ya --> J[Simpan transaksi dan kurangi stok]
    J --> K[Trigger mencatat transaction_logs]
    K --> L[Muat ulang produk dan riwayat]
    L --> M[Tampilkan konfirmasi berhasil]
    M --> N([Selesai])
```

### 3.3 Invoice pembelian hingga stok diterapkan

```mermaid
flowchart TD
    A([Mulai]) --> B[Pilih supplier]
    B --> C[Tambah satu atau lebih produk, kuantitas, harga]
    C --> D[Isi pajak, referensi, catatan, tanggal jatuh tempo]
    D --> E{Supplier dan item valid?}
    E -- Tidak --> F[Tampilkan kesalahan validasi]
    F --> B
    E -- Ya --> G[Panggil RPC create_purchase_invoice]
    G --> H[Hitung subtotal, pajak, dan total]
    H --> I[Simpan invoice sebagai pending dan draft]
    I --> J{Status pembelian success dan laporan posted?}
    J -- Tidak --> K[Invoice tersimpan; stok belum berubah]
    K --> L{Akan diposting kemudian?}
    L -- Tidak --> M([Selesai])
    L -- Ya --> J
    J -- Ya --> N[Panggil RPC set_purchase_invoice_status]
    N --> O[Tambahkan stok per produk]
    O --> P[Buat transaksi masuk tertaut ke item invoice]
    P --> Q[Set stock_applied = true]
    Q --> R{Akan ditandai lunas?}
    R -- Tidak --> M
    R -- Ya --> S[Panggil RPC set_purchase_invoice_payment_status]
    S --> T[Set payment_status = paid dan paid_at]
    T --> M
```

### 3.4 Membuat dan memindai label QR

```mermaid
flowchart TD
    A([Mulai]) --> B[Muat produk aktif]
    B --> C{Pilih tindakan}
    C -- Buat label --> D[Pilih satu produk atau maksimal enam untuk cetak massal]
    D --> E[Susun payload produk di browser]
    E --> F[Generate QR dan tampilkan/cetak label]
    C -- Scan --> G[Minta akses kamera]
    G --> H{Kamera tersedia dan diizinkan?}
    H -- Tidak --> I[Tampilkan kesalahan kamera]
    I --> J([Selesai])
    H -- Ya --> K[Decode teks QR]
    K --> L{Payload memuat SKU dan nama?}
    L -- Ya --> M[Tampilkan data produk dari payload]
    L -- Tidak --> N[Tampilkan teks hasil scan]
    M --> O[Hentikan scanner]
    N --> O
    F --> J
    O --> J
```

## 4. Sequence diagram

### 4.1 Masuk

```mermaid
sequenceDiagram
    actor U as Pengguna
    participant UI as Halaman Login
    participant Auth as Supabase Auth
    participant MW as Middleware Nuxt
    participant PS as Permission System

    U->>UI: Masukkan email dan password
    UI->>Auth: signInWithPassword(credentials)
    alt Kredensial tidak valid
        Auth-->>UI: Error autentikasi
        UI-->>U: Tampilkan pesan kesalahan
    else Sesi dibuat
        Auth-->>UI: Session dan user
        UI->>PS: Baca role dari app_metadata
        alt Role tidak ditemukan
            PS->>PS: Terapkan role minimum Staff
        else Role ditemukan
            PS->>PS: Sinkronkan role terverifikasi
        end
        UI->>MW: Navigasi ke dashboard
        MW->>Auth: Periksa sesi pengguna
        Auth-->>MW: Sesi valid
        MW-->>U: Tampilkan dashboard
    end
```

### 4.2 Pencatatan transaksi stok keluar

```mermaid
sequenceDiagram
    actor U as Staff/Admin
    participant UI as Halaman Stok Keluar
    participant Inv as useInventory
    participant DB as Supabase PostgreSQL
    participant Log as Trigger transaction log

    U->>UI: Pilih produk dan isi transaksi
    UI->>UI: Validasi produk dan jumlah terhadap stok tampilan
    UI->>Inv: createTransaction(type=out, data)
    Inv->>DB: RPC create_transaction(...)
    DB->>DB: Validasi tipe, jumlah positif, dan stok cukup
    alt Validasi gagal
        DB-->>Inv: Error RPC
        Inv->>DB: Fallback INSERT transactions
        DB-->>Inv: Baris transaksi
        Inv->>DB: SELECT stok produk
        DB-->>Inv: Stok saat ini
        Inv->>DB: UPDATE stok produk
        DB-->>Inv: Hasil query (error update tidak diperiksa)
        Note over Inv,DB: Fallback hanya dipakai jika RPC gagal dan bukan satu transaksi atomik.
        Inv-->>UI: Kembalikan baris transaksi
    else Validasi lolos
        DB->>DB: Insert transactions
        DB->>DB: Kurangi products.stock
        DB->>Log: Trigger setelah insert
        Log->>DB: Insert transaction_logs(action=created)
        DB-->>Inv: Transaksi tersimpan
        Inv->>DB: Ambil transaksi beserta relasi produk
        DB-->>Inv: Data transaksi
        Inv-->>UI: Transaksi berhasil
    end
    UI->>DB: Muat ulang produk dan riwayat
    DB-->>UI: Data terbaru
    UI-->>U: Tampilkan konfirmasi
```

### 4.3 Membuat dan mem-posting invoice pembelian

```mermaid
sequenceDiagram
    actor U as Pengguna
    participant UI as Halaman Pembelian
    participant Inv as useInventory
    participant DB as Supabase PostgreSQL

    U->>UI: Isi supplier, item, pajak, referensi
    UI->>Inv: createPurchaseInvoice(data)
    Inv->>DB: RPC create_purchase_invoice(...)
    DB->>DB: Validasi pajak dan item
    DB->>DB: Insert purchase_invoices
    DB->>DB: Insert purchase_invoice_items
    DB->>DB: Hitung subtotal, pajak, total
    DB-->>Inv: invoice_id
    Inv-->>UI: Invoice tersimpan sebagai pending/draft

    U->>UI: Ubah status menjadi success + posted
    UI->>Inv: updatePurchaseStatus(id, success, posted)
    Inv->>DB: RPC set_purchase_invoice_status(...)
    DB->>DB: Tambah stok untuk tiap item
    DB->>DB: Insert transactions bertipe in
    DB->>DB: Set stock_applied = true
    DB-->>Inv: Status tersimpan
    Inv-->>UI: Berhasil
    UI-->>U: Tampilkan status invoice dan stok masuk
```

### 4.4 Perubahan role akun

```mermaid
sequenceDiagram
    actor SA as Super Admin
    participant UI as Halaman Permission
    participant API as Nuxt Server API
    participant Auth as Supabase Auth Admin

    SA->>UI: Pilih akun dan role baru
    UI->>API: PATCH /api/admin/users + access token
    API->>Auth: Validasi token dan baca pemanggil
    Auth-->>API: Identitas dan app_metadata pemanggil
    alt Pemanggil bukan Super Admin atau token tidak valid
        API-->>UI: Tolak permintaan
        UI-->>SA: Tampilkan kesalahan
    else Pemanggil Super Admin
        API->>Auth: Update app_metadata.role akun target
        Auth-->>API: Role akun diperbarui
        API-->>UI: Akun dan role terbaru
        UI-->>SA: Perbarui tampilan
    end
```

### 4.5 Mengubah transaksi dan mencatat audit

```mermaid
sequenceDiagram
    actor U as Admin/Super Admin
    participant UI as Halaman Transaksi
    participant Inv as useInventory
    participant DB as Supabase PostgreSQL
    participant Log as transaction_logs

    U->>UI: Ubah jumlah, harga, catatan, atau referensi
    UI->>Inv: updateTransaction(id, data)
    Inv->>DB: RPC update_transaction(...)
    DB->>DB: Validasi role, transaksi, jumlah, dan stok
    alt Tidak valid atau transaksi berasal dari invoice
        DB-->>UI: Error; perubahan ditolak
    else Valid
        DB->>DB: Kunci transaksi dan sesuaikan stok
        DB->>DB: Simpan transaksi yang diperbarui
        DB->>Log: Insert snapshot old_data/new_data
        DB-->>Inv: Transaksi terbaru
        Inv-->>UI: Hasil perubahan
        UI-->>U: Tampilkan transaksi dan log terbaru
    end
```

### 4.6 Pembuatan dan pemindaian QR

```mermaid
sequenceDiagram
    actor U as Pengguna
    participant UI as Halaman Warehouse QR
    participant DB as Supabase PostgreSQL
    participant QR as Library QR / Kamera Browser

    UI->>DB: Ambil produk aktif
    DB-->>UI: Daftar produk
    U->>UI: Pilih produk untuk label
    UI->>QR: Generate QR dari payload JSON produk
    QR-->>UI: Data URL gambar QR
    UI-->>U: Tampilkan atau cetak label

    U->>UI: Mulai scanner dan arahkan kamera
    UI->>QR: Decode QR dari kamera
    QR-->>UI: Teks payload
    UI->>UI: Parse SKU dan nama dari payload
    UI-->>U: Tampilkan data hasil decode
    Note over UI,DB: Hasil scan tidak memanggil database dan tidak membuat transaksi stok.
```

## 5. Class diagram

```mermaid
classDiagram
    class Category {
        +UUID id
        +string name
        +string color
        +datetime created_at
    }

    class Brand {
        +UUID id
        +string name
        +datetime created_at
    }

    class Product {
        +UUID id
        +string name
        +string sku
        +UUID category_id
        +UUID brand_id
        +string description
        +string brand
        +decimal price
        +decimal cost_price
        +int stock
        +int min_stock
        +string unit
        +string image_url
        +string variant_name
        +JSON variant_attributes
        +boolean store_visible
        +boolean is_active
        +datetime created_at
        +datetime updated_at
    }

    class Transaction {
        +UUID id
        +UUID product_id
        +TransactionType type
        +int quantity
        +decimal price_per_unit
        +decimal total_price
        +string note
        +string reference
        +UUID purchase_invoice_item_id
        +datetime created_at
        +datetime updated_at
    }

    class TransactionLog {
        +UUID id
        +UUID transaction_id
        +LogAction action
        +UUID changed_by
        +string changed_by_email
        +JSON old_data
        +JSON new_data
        +datetime created_at
    }

    class Supplier {
        +UUID id
        +string name
        +string phone
        +string address
        +datetime created_at
    }

    class PurchaseInvoice {
        +UUID id
        +UUID supplier_id
        +string reference
        +InvoiceStatus status
        +ReportStatus report_status
        +PaymentStatus payment_status
        +TaxType tax_type
        +decimal tax_value
        +decimal subtotal
        +decimal tax_amount
        +decimal total_amount
        +date due_date
        +string note
        +boolean stock_applied
        +datetime paid_at
        +datetime created_at
        +datetime updated_at
    }

    class PurchaseInvoiceItem {
        +UUID id
        +UUID purchase_invoice_id
        +UUID product_id
        +int quantity
        +decimal price_per_unit
        +decimal line_total
    }

    class Bundle {
        +UUID id
        +string name
        +string sku
        +string description
        +MarginType margin_type
        +decimal margin_value
        +decimal cost_total
        +decimal sale_price
        +boolean is_active
        +boolean store_visible
        +datetime created_at
        +datetime updated_at
    }

    class BundleItem {
        +UUID id
        +UUID bundle_id
        +UUID product_id
        +int quantity
    }

    class AuthUser {
        +UUID id
        +string email
        +JSON app_metadata
    }

    class UseInventory {
        +getProducts(filters)
        +createProduct(product)
        +updateProduct(id, product)
        +createTransaction(data)
        +updateTransaction(id, data)
        +createPurchaseInvoice(data)
        +saveBundle(data)
        +getDashboardStats()
    }

    class PermissionSystem {
        +RoleName role
        +getPermissionMatrix()
        +canAccess(key)
        +canManageProducts()
        +canEditTransactions()
        +updateUserRole(role)
    }

    class TransactionType {
        <<enumeration>>
        in
        out
    }
    class LogAction {
        <<enumeration>>
        created
        updated
    }
    class InvoiceStatus {
        <<enumeration>>
        pending
        success
    }
    class ReportStatus {
        <<enumeration>>
        draft
        posted
    }
    class PaymentStatus {
        <<enumeration>>
        unpaid
        paid
    }
    class TaxType {
        <<enumeration>>
        percent
        nominal
    }
    class MarginType {
        <<enumeration>>
        percent
        nominal
    }
    class RoleName {
        <<enumeration>>
        SuperAdmin
        Admin
        Staff
    }

    Category "0..1" --> "0..*" Product : mengelompokkan
    Brand "0..1" --> "0..*" Product : merek
    Product "0..1" --> "0..*" Transaction : memiliki riwayat
    Transaction "1" --> "0..*" TransactionLog : diaudit
    AuthUser "0..1" --> "0..*" TransactionLog : pelaku
    Supplier "1" --> "0..*" PurchaseInvoice : memasok
    PurchaseInvoice "1" *-- "1..*" PurchaseInvoiceItem : berisi
    Product "1" --> "0..*" PurchaseInvoiceItem : dibeli
    PurchaseInvoiceItem "0..1" --> "0..1" Transaction : menghasilkan
    Bundle "1" *-- "1..*" BundleItem : komposisi
    Product "1" --> "0..*" BundleItem : komponen
    UseInventory ..> Product : mengakses
    UseInventory ..> Transaction : mengakses
    UseInventory ..> PurchaseInvoice : mengakses
    PermissionSystem ..> AuthUser : membaca app_metadata
    PermissionSystem ..> RoleName
```

Class diagram memisahkan entitas domain dari dua layanan sisi aplikasi (`UseInventory` dan `PermissionSystem`). `AuthUser` merupakan identitas pada Supabase Auth, bukan tabel lokal. `Transaction.total_price` dan `PurchaseInvoiceItem.line_total` dihitung oleh PostgreSQL; atribut relasi yang opsional mengikuti nullability skema basis data.

## 6. ERD lengkap

```mermaid
erDiagram
    AUTH_USERS {
        uuid id PK
        text email "nullable"
        jsonb app_metadata "nullable"
    }
    CATEGORIES {
        uuid id PK
        text name UK
        text color
        timestamptz created_at "nullable"
    }
    BRANDS {
        uuid id PK
        text name
        timestamptz created_at
    }
    PRODUCTS {
        uuid id PK
        text name
        text sku UK
        uuid category_id FK "nullable"
        uuid brand_id FK "nullable"
        text description "nullable"
        numeric price
        numeric cost_price
        integer stock
        integer min_stock
        text unit
        text brand "legacy nullable"
        text variant_name
        jsonb variant_attributes
        text image_url "nullable"
        boolean is_active
        boolean store_visible
        timestamptz created_at "nullable"
        timestamptz updated_at "nullable"
    }
    TRANSACTIONS {
        uuid id PK
        uuid product_id FK "nullable"
        text type "in atau out"
        integer quantity
        numeric price_per_unit
        numeric total_price "generated"
        text note "nullable"
        text reference "nullable"
        uuid purchase_invoice_item_id "nullable FK unique"
        timestamptz created_at "nullable"
        timestamptz updated_at "nullable"
    }
    TRANSACTION_LOGS {
        uuid id PK
        uuid transaction_id FK
        text action "created atau updated"
        uuid changed_by FK "nullable"
        text changed_by_email "nullable"
        jsonb old_data "nullable"
        jsonb new_data "nullable"
        timestamptz created_at
    }
    SUPPLIERS {
        uuid id PK
        text name UK
        text phone
        text address
        timestamptz created_at
    }
    PURCHASE_INVOICES {
        uuid id PK
        uuid supplier_id FK
        text reference
        text status "pending atau success"
        text report_status "draft atau posted"
        text payment_status "unpaid atau paid"
        text tax_type "percent atau nominal"
        numeric tax_value
        numeric subtotal
        numeric tax_amount
        numeric total_amount
        date due_date "nullable"
        text note
        boolean stock_applied
        timestamptz paid_at "nullable"
        timestamptz created_at
        timestamptz updated_at
    }
    PURCHASE_INVOICE_ITEMS {
        uuid id PK
        uuid purchase_invoice_id FK
        uuid product_id FK
        integer quantity
        numeric price_per_unit
        numeric line_total "generated"
    }
    BUNDLES {
        uuid id PK
        text name
        text sku UK
        text description
        text margin_type "percent atau nominal"
        numeric margin_value
        numeric cost_total
        numeric sale_price
        boolean is_active
        boolean store_visible
        timestamptz created_at
        timestamptz updated_at
    }
    BUNDLE_ITEMS {
        uuid id PK
        uuid bundle_id FK
        uuid product_id FK
        integer quantity
    }

    CATEGORIES o|--o{ PRODUCTS : mengelompokkan
    BRANDS o|--o{ PRODUCTS : merek
    PRODUCTS o|--o{ TRANSACTIONS : mutasi
    TRANSACTIONS ||--o{ TRANSACTION_LOGS : memiliki
    AUTH_USERS o|--o{ TRANSACTION_LOGS : pelaku
    SUPPLIERS ||--o{ PURCHASE_INVOICES : memasok
    PURCHASE_INVOICES ||--|{ PURCHASE_INVOICE_ITEMS : berisi
    PRODUCTS ||--o{ PURCHASE_INVOICE_ITEMS : barang
    PURCHASE_INVOICE_ITEMS o|--o| TRANSACTIONS : menghasilkan
    BUNDLES ||--|{ BUNDLE_ITEMS : terdiri_dari
    PRODUCTS ||--o{ BUNDLE_ITEMS : komponen
```

### Keterangan ERD dan constraint

- Seluruh `id` pada tabel aplikasi adalah UUID dengan default `gen_random_uuid()` dan primary key.
- `categories.name`, `products.sku`, `suppliers.name`, dan `bundles.sku` memiliki constraint unik. `brands.name` memiliki unique index case-insensitive (`lower(name)`).
- Kolom wajib (`NOT NULL`) mengikuti migrasi: `categories.name/color`; `brands.name/created_at`; `products.name/sku/price/cost_price/stock/min_stock/unit/is_active/variant_name/variant_attributes/store_visible`; `transactions.type/quantity/price_per_unit`; `transaction_logs.transaction_id/action/created_at`; `suppliers.name/phone/address/created_at`; seluruh kolom header invoice kecuali `due_date/paid_at`; seluruh kolom item invoice; seluruh kolom bundle; dan seluruh kolom `bundle_items`.
- `products.category_id` mengarah ke `categories.id` (`ON DELETE SET NULL`); `products.brand_id` mengarah ke `brands.id` (`ON DELETE SET NULL`).
- `transactions.product_id` mengarah ke `products.id` (`ON DELETE CASCADE`). `transactions.purchase_invoice_item_id` bersifat nullable dan unik; relasinya mengarah ke item invoice (`ON DELETE CASCADE`).
- `transaction_logs.transaction_id` mengarah ke transaksi (`ON DELETE CASCADE`); `changed_by` mengarah ke `auth.users.id` (`ON DELETE SET NULL`). `changed_by_email` merupakan snapshot email, bukan foreign key.
- `purchase_invoices.supplier_id` memakai `ON DELETE RESTRICT`; `purchase_invoice_items.purchase_invoice_id` memakai `ON DELETE CASCADE`; `purchase_invoice_items.product_id` memakai `ON DELETE RESTRICT`.
- `bundle_items.bundle_id` memakai `ON DELETE CASCADE`; `bundle_items.product_id` memakai `ON DELETE RESTRICT`. Pasangan `(bundle_id, product_id)` unik.
- `transactions.total_price` dihitung sebagai `quantity * price_per_unit`; `purchase_invoice_items.line_total` dihitung sebagai `quantity * price_per_unit`.
- Constraint domain mencakup tipe transaksi `in/out`, status invoice `pending/success`, status laporan `draft/posted`, status pembayaran `unpaid/paid`, tipe pajak/margin `percent/nominal`, jumlah item invoice dan bundle positif, serta nilai pajak/harga/margin tidak negatif.
- Presisi numerik: harga produk, harga unit transaksi, dan nilai pajak memakai `numeric(12,2)`; subtotal, nilai pajak/total invoice, total baris invoice, serta nilai bundling memakai `numeric(14,2)`. Kolom `total_price` transaksi menggunakan presisi `numeric(12,2)`.
- Nilai default penting: kategori berwarna `#00ff88`; stok awal `0`, batas minimum `5`, satuan `pcs`, harga `0`, dan produk aktif; invoice baru `pending/draft/unpaid`, pajak default `percent` dengan nilai `11`, dan stok belum diterapkan; bundling aktif dengan margin `percent` bernilai `0`, tidak tampil di katalog.
- `AUTH_USERS` pada ERD adalah representasi eksternal dari `auth.users` hanya untuk menjelaskan relasi log. Akun, email, dan role tidak disimpan pada tabel aplikasi tersendiri; role tepercaya berada pada `app_metadata`.
- Keterangan `generated` menandai kolom terhitung; atribut bertanda `nullable` memang dapat berisi `NULL`. ERD ini mencantumkan atribut dan tipe data penting sehingga kamus data terpisah tidak diperlukan.

## 7. Pemetaan model ke implementasi

| Area model | Implementasi utama |
|---|---|
| Autentikasi dan sesi | `pages/login.vue`, `middleware/auth.global.ts`, Supabase Auth |
| Role dan akses aplikasi | `composables/usePermissionSystem.ts`, `components/RoleGate.vue` |
| Katalog, transaksi, dashboard, invoice, bundling | `composables/useInventory.ts` |
| Pengelolaan akun dan role | `pages/permissions.vue`, `server/api/admin/users.get.ts`, `server/api/admin/users.patch.ts` |
| Model data dan relasi | `supabase/migrations/*.sql` |
| QR label dan scanner | `pages/warehouse-qr.vue` |

