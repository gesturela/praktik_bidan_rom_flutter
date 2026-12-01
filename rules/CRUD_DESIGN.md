# Standardisasi Desain Halaman CRUD & Views (Reusable UI/UX Blueprint)

Dokumen ini berisi panduan tata letak (*layout*) dan komponen standar untuk seluruh tampilan visual (*views*) dalam aplikasi. Pola ini dirancang agar konsisten, mudah dipahami pengguna, dan fleksibel diterapkan pada berbagai modul data (pengguna, pasien, layanan, inventaris, transaksi, dll).

---

## 1. Aturan Utuh Lebar Tampilan (Global Full-Width Rule)

> **PRINSIP UTAMA:** Seluruh *views* (halaman *index*, form *create/edit*, halaman *detail/show*, modul laporan, hingga halaman pengaturan) **WAJIB menggunakan lebar 100% (`w-full` / `width: 100%`)** terhadap area kerja aplikasi (*content layout wrapper*).
>
> **TIDAK DIPERBOLEHKAN** ada ruang kosong (*gap*/rongga) yang tidak disengaja di sisi kanan atau kiri pada tampilan mana pun.

* **Layout Container:** Pembungkus utama halaman harus membentang penuh mengisi seluruh lebar layar yang tersedia di dalam dasbor (`max-w-none` atau `w-full`).
* **Konsistensi Responsif:** Baik pada layar laptop biasa maupun layar monitor lebar (*ultrawide*), komponen di dalamnya (kartu, form, tabel) harus otomatis menyesuaikan dan mengisi ruang horizontal secara simetris.

---

## 2. Anatomi Tata Letak Halaman Utama (Index / Listing View)

Tampilan halaman manajemen utama dibagi menjadi 5 zona yang membentang *full-width* dari atas ke bawah:

```
+-----------------------------------------------------------------------+
| [Kiri] Judul & Deskripsi Modul               [Kanan] Tombol Aksi Utama|
+-----------------------------------------------------------------------+
| [Kartu KPI 1]   [Kartu KPI 2]   [Kartu KPI 3]   [Kartu KPI 4]         |
+-----------------------------------------------------------------------+
| [ Search Bar (Pencarian) ]                  [ Filter Options (Opsional)]|
+-----------------------------------------------------------------------+
| TABEL DATA (Lebar Penuh / Full-Width 100%)                            |
| Kolom Utama | Informasi Tambahan | Badges / Status | Aksi (Cek,Edit,More)|
+-----------------------------------------------------------------------+
| [Kiri] Info Jumlah Data                      [Kanan] Navigasi Paginasi|
+-----------------------------------------------------------------------+
```

---

## 3. Rincian Komponen Generik Halaman Index

### A. Header (Bagian Atas)

* **Kiri Atas:**
  * **Judul Utama (`H1` / `H2`):** Nama modul data (misal: *Daftar Pengguna*, *Data Pasien*, *Katalog Layanan*).
  * **Deskripsi Singkat:** Kalimat penjelas 1 baris mengenai fungsi halaman tersebut.
* **Kanan Atas:**
  * **Tombol Aksi Utama (*Primary CTA*):** Tombol warna menonjol dengan ikon `+` untuk menambah data baru (misal: `+ Tambah Pengguna`, `+ Tambah Pasien`).

---

### B. Baris Kartu Ringkasan (Standardized KPI Cards Style)

Seluruh halaman wajib menggunakan **pola visual Kartu KPI Berkontainer Ikon di Kiri** (mengikuti standar *Jenis Imunisasi*).

#### Standardisasi Tata Letak & Struktur Visual Kartu KPI:

```
+-------------------------------------------------------------+
|  +---------+   Label Metrik (Abu-abu / Muted, small)        |
|  |  [IKON] |                                                |
|  | (Pastel)|   ANGKA / VALUE UTAMA (Bold, Large)            |
|  +---------+                                                |
+-------------------------------------------------------------+
```

1. **Kotak Ikon Sisi Kiri (*Left Icon Badge*):**
   * Berada di sebelah kiri teks (susunan horizontal / `flex items-center gap-3`).
   * Ikon dibungkus dalam wadah persegi bertepi tumpul (*rounded square container*).
   * **Skema Warna Pastel (*Pastel Backgrounds*):**
     * **Kartu Total / Netral:** Latar biru muda pastel (`bg-sky-100`), ikon biru muda (`text-sky-600`).
     * **Kartu Positif / Sukses / Aktif:** Latar hijau pastel (`bg-emerald-100`), ikon hijau (`text-emerald-600`).
     * **Kartu Peringatan / Pending / Belum Diatur:** Latar kuning/oranye pastel (`bg-amber-100`), ikon oranye (`text-amber-600`).
     * **Kartu Khusus / Tertinggi / Metrik Utama:** Latar merah muda pastel (`bg-pink-100`), ikon magenta (`text-pink-600`).

2. **Area Teks Sisi Kanan (Teks Berjajar Vertikal):**
   * **Baris Atas (Label):** Nama metrik/indikator dengan ukuran teks kecil dan warna abu-abu netral (misal: *Total Jenis*, *Harga Sudah Diatur*, *Harga Belum Diatur*, *Harga Tertinggi*).
   * **Baris Bawah (Angka / Nilai Utama):** Nilai kuantitatif dengan cetak tebal (*bold*) dan ukuran font menonjol (misal: `8`, `0`, `8`, `-`).

3. **Bingkai Kartu (*Outer Card Container*):**
   * Latar belakang kartu putih bersih dengan sudut melengkung (`rounded-xl` atau `rounded-2xl`).
   * Memiliki garis tepi (*border*) abu-abu sangat muda atau bayangan (*shadow*) halus agar serasi dengan keseluruhan tema dasbor.

---

### C. Bar Pemicu & Filter (Search & Action Bar)

* **Pencarian (`Search Input`):** Input pencarian *full-width* atau responsif dengan ikon kaca pembesar di sisi kiri.
* **Placeholder Adaptif:** Teks bantuan disesuaikan dengan modul (misal: *"Cari nama atau username..."*, *"Cari NIK atau Nama Pasien..."*).
* **Filter Tambahan (Opsional):** *Dropdown* status atau kategori di samping kanan pencarian jika jumlah data sangat besar.

---

### D. Tabel Data Utama (Data Table Grid - Strict Full-Width)

* **Wajib Full-Width (`w-full` / `width: 100%`):** Tabel dan kontainer pembungkusnya (*card wrapper*) harus selalu menggunakan lebar 100% dari area layar yang tersedia. Tidak boleh ada margin kanan berlebih atau celah kosong.
* **Distribusi Kolom Rata & Teratur:** Gunakan pembagian persentase atau perataan otomatis agar kolom isi melebar secara proporsional.
* **Kolom Aksi di Sisi Terkanan:** Kolom **AKSI** terkunci rapat di border paling kanan tabel dengan perataan kanan (*right-aligned*) atau tengah (*center-aligned*) untuk memastikan batas visual sejajar tegak lurus dengan elemen di atas dan bawahnya.

#### Susunan Kolom Standar:

1. **Kolom 1: Identitas Utama** (Nama, Judul, atau Kode unik).
2. **Kolom 2: ID / Username / Kontak** (Kredensial atau pengenal sekunder).
3. **Kolom 3: Peran / Kategori / Jenis** (Menggunakan *Badge* warna yang bervariasi per kategori).
4. **Kolom 4: Keterangan Tambahan / Kontak / Tanggal** (Informasi pelengkap).
5. **Kolom 5: Status** (Menggunakan *Badge* warna standar: Hijau untuk Aktif, Merah untuk Nonaktif, Kuning untuk Pending).
6. **Kolom 6: Aksi (Sisi Terkanan):**
   * Ikon Mata (`View/Detail`).
   * Ikon Pensil (`Edit`).
   * Ikon Titik Tiga Vertikal (`More Options` / Hapus / Nonaktifkan).

---

### E. Footer & Paginasi (Bagian Bawah)

* **Kiri Bawah:** Teks status lokasi data (misal: *"Halaman X dari Y - Total Z data"*).
* **Kanan Bawah:** Navigasi tombol panah sebelumnya (`<`) dan berikutnya (`>`).

---

## 4. Standardisasi Full-Width Pada Jenis Views Lainnya

Aturan *full-width* juga berlaku secara wajib untuk jenis *views* selain tabel:

### A. Halaman Form Input (Create & Edit Views)

* **Kartu Form Full-Width:** Kontainer form pembungkus harus mengisi lebar 100% area kerja.
* **Grid Form Multi-Kolom:** Input field disusun dalam grid 2 atau 3 kolom (misal: *Nama Depan* & *Nama Belakang* sejajar horizontal) agar mengisi ruang layar dengan proporsional dan tidak terlihat ompong di sisi kanan.
* **Baris Tombol Simpan/Batal:** Ditempatkan di bagian bawah form dan membentang rapat dari batas kiri hingga kanan (atau *right-aligned* di sudut kanan bawah kartu form).

### B. Halaman Detail (Show / Summary Views)

* **Header Detail:** Membentang penuh 100% menampilkan ringkasan profil / status entitas.
* **Layout Tab / Grid Informasi:** Menggunakan tata letak grid 2-3 kolom atau *tabbed view* yang membentang memenuhi 100% lebar layar untuk menampilkan informasi medis/administratif secara terorganisir.

### C. Halaman Laporan & Grafik (Analytics / Report Views)

* **Grid Grafik:** Grafik disusun 2 kolom sejajar (masing-masing 50% lebar) atau 1 grafik besar 100% lebar.
* **Tabel Rekapitulasi Laporan:** Mengikuti aturan tabel data utama (100% lebar tanpa celah kanan).

---

## 5. Matriks Contoh Penerapan Modul

| Modul | Judul Halaman | Tombol Utama | Kartu 1 (Biru Pastel) | Kartu 2 (Hijau Pastel) | Kartu 3 (Kuning Pastel) | Kartu 4 (Pink Pastel) |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Imunisasi** | Jenis Imunisasi | `+ Tambah Imunisasi` | Total Jenis | Harga Sudah Diatur | Harga Belum Diatur | Harga Tertinggi |
| **Pengguna** | Daftar Pengguna | `+ Tambah Pengguna` | Total Pengguna | Akun Aktif | Akun Nonaktif | Per Peran / Akses |
| **Pasien** | Data Pasien | `+ Registrasi Pasien` | Total Pasien | Pasien Aktif | Pasien Nonaktif | Pasien Baru Bulan Ini |
| **Layanan** | Katalog Layanan | `+ Tambah Layanan` | Total Layanan | Layanan Aktif | Belum Set Tarif | Tarif Tertinggi |
| **Obat** | Inventaris Obat | `+ Tambah Obat` | Total Jenis Obat | Stok Aman | Menipis / Habis | Kadaluarsa Bulan Ini |

---

## 6. Panduan Visual & Status (State Guidelines)

1. **State Kosong (*Empty State*):** Tampilkan pesan / ilustrasi di tengah-tengah kontainer *full-width* saat tidak ada data.
2. **State Memuat (*Loading State*):** Efek *skeleton loader* harus menyesuaikan bentuk grid/tabel 100% lebar agar tampilan konsisten saat proses pengambilan data.
3. **Status Disabled pada Paginasi:** Tombol panah paginasi berstatus *disabled* (tampilan redup) ketika pengguna berada di halaman batas (halaman awal/akhir).