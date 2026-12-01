lib/
├── main.dart
├── app_theme.dart
│
├── routes/
│   ├── app_routes.dart                      # konstanta path (flat: tanpa /pasien/:id/alergi, parent lewat ?query)
│   └── app_router.dart                      # semua GoRoute + guard login & peran
│
├── models/                                  # = app/Models (flat)
│   ├── alergi_pasien_model.dart
│   ├── detail_pembelian_obat_model.dart
│   ├── detail_transaksi_model.dart
│   ├── jenis_imunisasi_model.dart
│   ├── kehamilan_model.dart
│   ├── kunjungan_layanan_model.dart
│   ├── kunjungan_model.dart
│   ├── layanan_model.dart
│   ├── metode_kb_model.dart
│   ├── obat_model.dart
│   ├── pasien_model.dart
│   ├── pelayanan_kb_model.dart
│   ├── pembelian_obat_model.dart
│   ├── pemberian_imunisasi_model.dart
│   ├── pemeriksaan_model.dart
│   ├── pengguna_model.dart
│   ├── penyesuaian_stok_model.dart
│   ├── peran_model.dart
│   ├── resep_obat_model.dart
│   ├── supplier_model.dart
│   └── transaksi_model.dart
│
├── services/                                # Dio -> JSON -> object models
│   ├── api_client.dart                      # Dio + interceptor token + token storage + ApiPage
│   ├── api_exception.dart                   # 401, 403, 409, 422, 429, network
│   ├── auth_service.dart
│   │
│   ├── admin/
│   │   ├── dashboard_service.dart
│   │   ├── peran_service.dart
│   │   ├── pengguna_service.dart            # CRUD + setAktif + resetPassword
│   │   ├── layanan_service.dart             # CRUD + setAktif
│   │   ├── jenis_imunisasi_service.dart
│   │   ├── metode_kb_service.dart
│   │   ├── obat_service.dart                # CRUD + stok
│   │   ├── supplier_service.dart
│   │   ├── pasien_service.dart              # CRUD
│   │   ├── alergi_pasien_service.dart       # ?pasien_id= (key gabungan lewat query)
│   │   ├── riwayat_pasien_service.dart      # ?pasien_id=
│   │   ├── kehamilan_service.dart
│   │   ├── kunjungan_service.dart
│   │   ├── pemeriksaan_service.dart
│   │   ├── transaksi_service.dart
│   │   ├── pembelian_obat_service.dart
│   │   └── penyesuaian_stok_service.dart
│   ├── bidan/
│   │   ├── dashboard_service.dart
│   │   ├── referensi_service.dart
│   │   ├── antrian_service.dart             # index, show, panggil
│   │   ├── riwayat_kunjungan_service.dart
│   │   ├── pasien_service.dart
│   │   ├── alergi_pasien_service.dart       # ?pasien_id= (key gabungan lewat query)
│   │   ├── riwayat_pasien_service.dart      # ?pasien_id=
│   │   ├── kehamilan_service.dart           # CRUD + selesai
│   │   ├── pemeriksaan_service.dart         # + selesai
│   │   ├── resep_service.dart
│   │   ├── imunisasi_service.dart
│   │   ├── kb_service.dart
│   │   └── jadwal_kontrol_service.dart
│   ├── staf/
│   │   ├── dashboard_service.dart
│   │   ├── referensi_service.dart
│   │   ├── pasien_service.dart
│   │   ├── alergi_pasien_service.dart       # ?pasien_id= (key gabungan lewat query)
│   │   ├── riwayat_pasien_service.dart      # ?pasien_id=
│   │   ├── kehamilan_service.dart
│   │   ├── antrian_service.dart             # index + layar
│   │   ├── kunjungan_service.dart           # + batal
│   │   ├── kunjungan_layanan_service.dart
│   │   ├── jadwal_kontrol_service.dart
│   │   ├── tagihan_service.dart
│   │   ├── transaksi_service.dart           # + batal
│   │   ├── struk_service.dart               # ?transaksi_id=
│   │   ├── obat_service.dart
│   │   ├── supplier_service.dart
│   │   ├── pembelian_obat_service.dart
│   │   └── penyesuaian_stok_service.dart
│   └── owner/
│       ├── dashboard_service.dart
│       └── laporan/                         # 1 laporan = 1 service (nama sama dengan view model-nya)
│           ├── laporan_katalog_service.dart
│           ├── laporan_ringkasan_service.dart
│           ├── laporan_ekspor_service.dart
│           ├── keuangan/
│           │   ├── pendapatan_harian_service.dart
│           │   ├── pendapatan_bulanan_service.dart
│           │   ├── pendapatan_tahunan_service.dart
│           │   ├── pendapatan_per_layanan_service.dart
│           │   ├── pendapatan_per_obat_service.dart
│           │   ├── pendapatan_per_metode_bayar_service.dart
│           │   ├── pendapatan_per_kasir_service.dart
│           │   ├── daftar_transaksi_service.dart
│           │   ├── transaksi_batal_service.dart
│           │   ├── pengeluaran_pembelian_service.dart
│           │   └── laba_rugi_service.dart
│           ├── kunjungan/
│           │   ├── kunjungan_harian_service.dart
│           │   ├── kunjungan_bulanan_service.dart
│           │   ├── kunjungan_per_layanan_service.dart
│           │   ├── kunjungan_per_status_service.dart
│           │   ├── jam_sibuk_service.dart
│           │   └── rata_waktu_tunggu_service.dart
│           ├── pasien/
│           │   ├── pasien_baru_service.dart
│           │   ├── pasien_kunjungan_ulang_service.dart
│           │   └── demografi_pasien_service.dart
│           ├── klinis/
│           │   ├── imunisasi_service.dart
│           │   ├── kb_service.dart
│           │   ├── kehamilan_service.dart
│           │   ├── diagnosa_terbanyak_service.dart
│           │   └── jadwal_kontrol_service.dart
│           ├── kinerja/
│           │   ├── kinerja_bidan_service.dart
│           │   └── kinerja_staf_service.dart
│           └── obat/
│               ├── stok_obat_service.dart
│               ├── stok_menipis_service.dart
│               ├── obat_terlaris_service.dart
│               ├── pembelian_obat_service.dart
│               ├── pembelian_per_supplier_service.dart
│               └── penyesuaian_stok_service.dart
│
├── view_models/                             # 1 VM per resource
│   ├── base_view_model.dart
│   ├── auth/
│   │   └── auth_view_model.dart
│   ├── admin/
│   │   ├── dashboard_view_model.dart
│   │   ├── peran_view_model.dart
│   │   ├── pengguna_view_model.dart
│   │   ├── layanan_view_model.dart
│   │   ├── jenis_imunisasi_view_model.dart
│   │   ├── metode_kb_view_model.dart
│   │   ├── obat_view_model.dart
│   │   ├── supplier_view_model.dart
│   │   ├── pasien_view_model.dart
│   │   ├── alergi_pasien_view_model.dart
│   │   ├── riwayat_pasien_view_model.dart
│   │   ├── kehamilan_view_model.dart
│   │   ├── kunjungan_view_model.dart
│   │   ├── pemeriksaan_view_model.dart
│   │   ├── transaksi_view_model.dart
│   │   ├── pembelian_obat_view_model.dart
│   │   └── penyesuaian_stok_view_model.dart
│   ├── bidan/
│   │   ├── dashboard_view_model.dart
│   │   ├── referensi_view_model.dart
│   │   ├── antrian_view_model.dart
│   │   ├── riwayat_kunjungan_view_model.dart
│   │   ├── pasien_view_model.dart
│   │   ├── alergi_pasien_view_model.dart
│   │   ├── riwayat_pasien_view_model.dart
│   │   ├── kehamilan_view_model.dart
│   │   ├── pemeriksaan_view_model.dart
│   │   ├── resep_view_model.dart
│   │   ├── imunisasi_view_model.dart
│   │   ├── kb_view_model.dart
│   │   └── jadwal_kontrol_view_model.dart
│   ├── staf/
│   │   ├── dashboard_view_model.dart
│   │   ├── referensi_view_model.dart
│   │   ├── pasien_view_model.dart
│   │   ├── alergi_pasien_view_model.dart
│   │   ├── riwayat_pasien_view_model.dart
│   │   ├── kehamilan_view_model.dart
│   │   ├── antrian_view_model.dart
│   │   ├── kunjungan_view_model.dart
│   │   ├── kunjungan_layanan_view_model.dart
│   │   ├── jadwal_kontrol_view_model.dart
│   │   ├── tagihan_view_model.dart
│   │   ├── transaksi_view_model.dart
│   │   ├── struk_view_model.dart
│   │   ├── obat_view_model.dart
│   │   ├── supplier_view_model.dart
│   │   ├── pembelian_obat_view_model.dart
│   │   └── penyesuaian_stok_view_model.dart
│   └── owner/
│       ├── dashboard_view_model.dart
│       └── laporan/
│           ├── laporan_katalog_view_model.dart
│           ├── laporan_ringkasan_view_model.dart
│           ├── laporan_ekspor_view_model.dart
│           ├── keuangan/
│           │   ├── pendapatan_harian_view_model.dart
│           │   ├── pendapatan_bulanan_view_model.dart
│           │   ├── pendapatan_tahunan_view_model.dart
│           │   ├── pendapatan_per_layanan_view_model.dart
│           │   ├── pendapatan_per_obat_view_model.dart
│           │   ├── pendapatan_per_metode_bayar_view_model.dart
│           │   ├── pendapatan_per_kasir_view_model.dart
│           │   ├── daftar_transaksi_view_model.dart
│           │   ├── transaksi_batal_view_model.dart
│           │   ├── pengeluaran_pembelian_view_model.dart
│           │   └── laba_rugi_view_model.dart
│           ├── kunjungan/
│           │   ├── kunjungan_harian_view_model.dart
│           │   ├── kunjungan_bulanan_view_model.dart
│           │   ├── kunjungan_per_layanan_view_model.dart
│           │   ├── kunjungan_per_status_view_model.dart
│           │   ├── jam_sibuk_view_model.dart
│           │   └── rata_waktu_tunggu_view_model.dart
│           ├── pasien/
│           │   ├── pasien_baru_view_model.dart
│           │   ├── pasien_kunjungan_ulang_view_model.dart
│           │   └── demografi_pasien_view_model.dart
│           ├── klinis/
│           │   ├── imunisasi_view_model.dart
│           │   ├── kb_view_model.dart
│           │   ├── kehamilan_view_model.dart
│           │   ├── diagnosa_terbanyak_view_model.dart
│           │   └── jadwal_kontrol_view_model.dart
│           ├── kinerja/
│           │   ├── kinerja_bidan_view_model.dart
│           │   └── kinerja_staf_view_model.dart
│           └── obat/
│               ├── stok_obat_view_model.dart
│               ├── stok_menipis_view_model.dart
│               ├── obat_terlaris_view_model.dart
│               ├── pembelian_obat_view_model.dart
│               ├── pembelian_per_supplier_view_model.dart
│               └── penyesuaian_stok_view_model.dart
│
└── views/                                   # penamaan: index, create, edit, show
    #                                         # 1 resource = 1 folder (tanpa subfolder); resource turunan = folder sendiri
    ├── layouts/
    │   ├── admin_layout.dart
    │   ├── bidan_layout.dart
    │   ├── staf_layout.dart
    │   └── owner_layout.dart
    │
    ├── partials/
    │   ├── notifier.dart                    # toastification + quickalert (sukses, gagal, konfirmasi hapus)
    │   └── charts.dart                      # LineChartCard, BarChartCard, PieChartCard (fl_chart)
    │
    ├── auth/
    │   └── login.dart                       # Scaffold sendiri, tanpa layout
    │
    ├── admin/
    │   ├── dashboard/index.dart
    │   ├── peran/                           # master data: CRUD penuh
    │   │   ├── index.dart
    │   │   ├── create.dart
    │   │   ├── edit.dart
    │   │   └── show.dart
    │   ├── pengguna/                        # + aktif, reset password (di edit)
    │   │   ├── index.dart
    │   │   ├── create.dart
    │   │   ├── edit.dart
    │   │   └── show.dart
    │   ├── layanan/
    │   │   ├── index.dart
    │   │   ├── create.dart
    │   │   ├── edit.dart
    │   │   └── show.dart
    │   ├── jenis_imunisasi/
    │   │   ├── index.dart
    │   │   ├── create.dart
    │   │   ├── edit.dart
    │   │   └── show.dart
    │   ├── metode_kb/
    │   │   ├── index.dart
    │   │   ├── create.dart
    │   │   ├── edit.dart
    │   │   └── show.dart
    │   ├── obat/
    │   │   ├── index.dart
    │   │   ├── create.dart
    │   │   ├── edit.dart
    │   │   ├── show.dart
    │   │   └── stok/
    │   │       └── index.dart
    │   ├── supplier/
    │   │   ├── index.dart
    │   │   ├── create.dart
    │   │   ├── edit.dart
    │   │   └── show.dart
    │   ├── pasien/
    │   │   ├── index.dart
    │   │   ├── create.dart
    │   │   ├── edit.dart
    │   │   └── show.dart
    │   ├── alergi/                          # halaman mandiri; pasien dipilih di halaman / ?pasien_id=
    │   │   ├── index.dart
    │   │   ├── create.dart
    │   │   ├── edit.dart                    # ?pasien_id=&nama_alergi=
    │   │   └── show.dart
    │   ├── riwayat_pasien/                  # ?pasien_id=
    │   │   └── index.dart
    │   ├── kehamilan/
    │   │   ├── index.dart
    │   │   ├── create.dart
    │   │   ├── edit.dart
    │   │   └── show.dart
    │   ├── kunjungan/                       # index, show
    │   │   ├── index.dart
    │   │   └── show.dart
    │   ├── pemeriksaan/                     # index, show
    │   │   ├── index.dart
    │   │   └── show.dart
    │   ├── transaksi/                       # index, show
    │   │   ├── index.dart
    │   │   └── show.dart
    │   ├── pembelian_obat/                  # index, show
    │   │   ├── index.dart
    │   │   └── show.dart
    │   └── penyesuaian_stok/                # index, show
    │       ├── index.dart
    │       └── show.dart
    │
    ├── bidan/
    │   ├── dashboard/index.dart
    │   ├── antrian/                         # index, show (+ panggil)
    │   │   ├── index.dart
    │   │   └── show.dart
    │   ├── riwayat_kunjungan/               # index, show
    │   │   ├── index.dart
    │   │   └── show.dart
    │   ├── pasien/                          # index, show, edit
    │   │   ├── index.dart
    │   │   ├── edit.dart
    │   │   └── show.dart
    │   ├── alergi/                          # halaman mandiri; pasien dipilih di halaman / ?pasien_id=
    │   │   ├── index.dart
    │   │   ├── create.dart
    │   │   ├── edit.dart                    # ?pasien_id=&nama_alergi=
    │   │   └── show.dart
    │   ├── riwayat_pasien/                  # ?pasien_id=
    │   │   └── index.dart
    │   ├── kehamilan/                       # full (+ selesai)
    │   │   ├── index.dart
    │   │   ├── create.dart
    │   │   ├── edit.dart
    │   │   └── show.dart
    │   ├── pemeriksaan/                     # tanpa destroy (+ selesai)
    │   │   ├── index.dart
    │   │   ├── create.dart
    │   │   ├── edit.dart
    │   │   └── show.dart
    │   ├── resep/                           # ?pemeriksaan_id=  (edit/show: + &obat_id=)
    │   │   ├── index.dart
    │   │   ├── create.dart
    │   │   ├── edit.dart
    │   │   └── show.dart
    │   ├── imunisasi/                       # ?pemeriksaan_id=  (edit/show: + &jenis_imunisasi_id=)
    │   │   ├── index.dart
    │   │   ├── create.dart
    │   │   ├── edit.dart
    │   │   └── show.dart
    │   ├── kb/                              # 1 pemeriksaan = 1 data KB (?pemeriksaan_id=)
    │   │   ├── index.dart
    │   │   ├── create.dart
    │   │   ├── edit.dart
    │   │   └── show.dart
    │   └── jadwal_kontrol/
    │       └── index.dart
    │
    ├── staf/
    │   ├── dashboard/index.dart
    │   ├── pasien/
    │   │   ├── index.dart
    │   │   ├── create.dart
    │   │   ├── edit.dart
    │   │   └── show.dart
    │   ├── alergi/                          # halaman mandiri; pasien dipilih di halaman / ?pasien_id=
    │   │   ├── index.dart
    │   │   ├── create.dart
    │   │   ├── edit.dart                    # ?pasien_id=&nama_alergi=
    │   │   └── show.dart
    │   ├── riwayat_pasien/                  # ?pasien_id=
    │   │   └── index.dart
    │   ├── kehamilan/                       # tanpa destroy
    │   │   ├── index.dart
    │   │   ├── create.dart
    │   │   ├── edit.dart
    │   │   └── show.dart
    │   ├── antrian/
    │   │   ├── index.dart
    │   │   └── layar/                       # monitor ruang tunggu (tanpa layout)
    │   │       └── index.dart
    │   ├── kunjungan/                       # tanpa destroy (+ batal)
    │   │   ├── index.dart
    │   │   ├── create.dart
    │   │   ├── edit.dart
    │   │   └── show.dart
    │   ├── kunjungan_layanan/               # index, store, destroy (?kunjungan_id=)
    │   │   ├── index.dart
    │   │   └── create.dart
    │   ├── jadwal_kontrol/
    │   │   └── index.dart
    │   ├── tagihan/                         # index, show
    │   │   ├── index.dart
    │   │   └── show.dart
    │   ├── transaksi/                       # index, create, show (+ batal)
    │   │   ├── index.dart
    │   │   ├── create.dart
    │   │   └── show.dart
    │   ├── struk/                           # ?transaksi_id=
    │   │   └── index.dart
    │   ├── obat/
    │   │   ├── index.dart
    │   │   ├── create.dart
    │   │   ├── edit.dart
    │   │   ├── show.dart
    │   │   └── stok/
    │   │       └── index.dart
    │   ├── supplier/
    │   │   ├── index.dart
    │   │   ├── create.dart
    │   │   ├── edit.dart
    │   │   └── show.dart
    │   ├── pembelian_obat/
    │   │   ├── index.dart
    │   │   ├── create.dart
    │   │   ├── edit.dart
    │   │   └── show.dart
    │   └── penyesuaian_stok/                # index, create, show
    │       ├── index.dart
    │       ├── create.dart
    │       └── show.dart
    │
    └── owner/
        ├── dashboard/index.dart
        └── laporan/
            ├── index.dart
            ├── ringkasan/index.dart
            ├── ekspor/index.dart
            ├── keuangan/
            │   ├── pendapatan_harian/index.dart
            │   ├── pendapatan_bulanan/index.dart
            │   ├── pendapatan_tahunan/index.dart
            │   ├── per_layanan/index.dart
            │   ├── per_obat/index.dart
            │   ├── per_metode_bayar/index.dart
            │   ├── per_kasir/index.dart
            │   ├── transaksi/index.dart
            │   ├── transaksi_batal/index.dart
            │   ├── pengeluaran_pembelian/index.dart
            │   └── laba_rugi/index.dart
            ├── kunjungan/
            │   ├── harian/index.dart
            │   ├── bulanan/index.dart
            │   ├── per_layanan/index.dart
            │   ├── per_status/index.dart
            │   ├── jam_sibuk/index.dart
            │   └── waktu_tunggu/index.dart
            ├── pasien/
            │   ├── baru/index.dart
            │   ├── kunjungan_ulang/index.dart
            │   └── demografi/index.dart
            ├── klinis/
            │   ├── imunisasi/index.dart
            │   ├── kb/index.dart
            │   ├── kehamilan/index.dart
            │   ├── diagnosa_terbanyak/index.dart
            │   └── jadwal_kontrol/index.dart
            ├── kinerja/
            │   ├── bidan/index.dart
            │   └── staf/index.dart
            └── obat/
                ├── stok/index.dart
                ├── stok_menipis/index.dart
                ├── terlaris/index.dart
                ├── pembelian/index.dart
                ├── per_supplier/index.dart
                └── penyesuaian_stok/index.dart