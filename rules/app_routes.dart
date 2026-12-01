/// Konstanta path seluruh halaman. Pola (':id') dipakai di app_router.dart,
/// sedangkan fungsi `toXxx(...)` dipakai saat navigasi: context.go(AppRoutes.toAdminPasienShow(id)).
///
/// ATURAN: tidak ada rute bersarang seperti /pasien/:id/alergi. Data turunan
/// (alergi, riwayat pasien, resep, imunisasi, kb, layanan kunjungan, struk)
/// adalah halaman mandiri di level peran. Induknya dipilih di dalam halaman,
/// atau dikirim lewat query supaya langsung terisi:
///   /admin/alergi?pasien_id=5
///   /bidan/resep/edit?pemeriksaan_id=9&obat_id=3
abstract final class AppRoutes {
  AppRoutes._();

  /// Menempelkan query ke path. Nilai null / kosong dilewati.
  static String _query(String path, Map<String, String?> param) {
    final List<String> bagian = [];
    param.forEach((kunci, nilai) {
      if (nilai != null && nilai.isNotEmpty) {
        bagian.add('$kunci=${Uri.encodeQueryComponent(nilai)}');
      }
    });
    if (bagian.isEmpty) {
      return path;
    }
    return '$path?${bagian.join('&')}';
  }

  static const root = '/';
  static const login = '/login';

  /// Mengembalikan halaman awal (dashboard) sesuai peran.
  /// Jika peran tidak dikenal, kembali ke halaman login.
  static String homeOf(String peran) {
    if (peran == 'admin') {
      return '/admin/dashboard';
    } else if (peran == 'bidan') {
      return '/bidan/dashboard';
    } else if (peran == 'staf') {
      return '/staf/dashboard';
    } else if (peran == 'owner') {
      return '/owner/dashboard';
    } else {
      return login;
    }
  }

  /// Awalan path tiap peran (dipakai untuk memeriksa hak akses).
  static const adminPrefix = '/admin';
  static const bidanPrefix = '/bidan';
  static const stafPrefix = '/staf';
  static const ownerPrefix = '/owner';


  // ======== ADMIN ========
  static const adminDashboard = '/admin/dashboard';
  static const adminPeran = '/admin/peran';
  static const adminPeranCreate = '/admin/peran/create';
  static const adminPeranShow = '/admin/peran/:id';
  static String toAdminPeranShow(String id) => '/admin/peran/${Uri.encodeComponent(id)}';
  static const adminPeranEdit = '/admin/peran/:id/edit';
  static String toAdminPeranEdit(String id) => '/admin/peran/${Uri.encodeComponent(id)}/edit';
  static const adminPengguna = '/admin/pengguna';
  static const adminPenggunaCreate = '/admin/pengguna/create';
  static const adminPenggunaShow = '/admin/pengguna/:id';
  static String toAdminPenggunaShow(String id) => '/admin/pengguna/${Uri.encodeComponent(id)}';
  static const adminPenggunaEdit = '/admin/pengguna/:id/edit';
  static String toAdminPenggunaEdit(String id) => '/admin/pengguna/${Uri.encodeComponent(id)}/edit';
  static const adminLayanan = '/admin/layanan';
  static const adminLayananCreate = '/admin/layanan/create';
  static const adminLayananShow = '/admin/layanan/:id';
  static String toAdminLayananShow(String id) => '/admin/layanan/${Uri.encodeComponent(id)}';
  static const adminLayananEdit = '/admin/layanan/:id/edit';
  static String toAdminLayananEdit(String id) => '/admin/layanan/${Uri.encodeComponent(id)}/edit';
  static const adminJenisImunisasi = '/admin/jenis-imunisasi';
  static const adminJenisImunisasiCreate = '/admin/jenis-imunisasi/create';
  static const adminJenisImunisasiShow = '/admin/jenis-imunisasi/:id';
  static String toAdminJenisImunisasiShow(String id) => '/admin/jenis-imunisasi/${Uri.encodeComponent(id)}';
  static const adminJenisImunisasiEdit = '/admin/jenis-imunisasi/:id/edit';
  static String toAdminJenisImunisasiEdit(String id) => '/admin/jenis-imunisasi/${Uri.encodeComponent(id)}/edit';
  static const adminMetodeKb = '/admin/metode-kb';
  static const adminMetodeKbCreate = '/admin/metode-kb/create';
  static const adminMetodeKbShow = '/admin/metode-kb/:id';
  static String toAdminMetodeKbShow(String id) => '/admin/metode-kb/${Uri.encodeComponent(id)}';
  static const adminMetodeKbEdit = '/admin/metode-kb/:id/edit';
  static String toAdminMetodeKbEdit(String id) => '/admin/metode-kb/${Uri.encodeComponent(id)}/edit';
  static const adminObat = '/admin/obat';
  static const adminObatCreate = '/admin/obat/create';
  static const adminObatStok = '/admin/obat/stok';
  static const adminObatShow = '/admin/obat/:id';
  static String toAdminObatShow(String id) => '/admin/obat/${Uri.encodeComponent(id)}';
  static const adminObatEdit = '/admin/obat/:id/edit';
  static String toAdminObatEdit(String id) => '/admin/obat/${Uri.encodeComponent(id)}/edit';
  static const adminSupplier = '/admin/supplier';
  static const adminSupplierCreate = '/admin/supplier/create';
  static const adminSupplierShow = '/admin/supplier/:id';
  static String toAdminSupplierShow(String id) => '/admin/supplier/${Uri.encodeComponent(id)}';
  static const adminSupplierEdit = '/admin/supplier/:id/edit';
  static String toAdminSupplierEdit(String id) => '/admin/supplier/${Uri.encodeComponent(id)}/edit';
  static const adminPasien = '/admin/pasien';
  static const adminPasienCreate = '/admin/pasien/create';
  static const adminPasienShow = '/admin/pasien/:id';
  static String toAdminPasienShow(String id) => '/admin/pasien/${Uri.encodeComponent(id)}';
  static const adminPasienEdit = '/admin/pasien/:id/edit';
  static String toAdminPasienEdit(String id) => '/admin/pasien/${Uri.encodeComponent(id)}/edit';
  static const adminAlergi = '/admin/alergi';
  static String toAdminAlergi({String? pasienId}) => _query(adminAlergi, {'pasien_id': pasienId});
  static const adminAlergiCreate = '/admin/alergi/create';
  static String toAdminAlergiCreate({String? pasienId}) => _query(adminAlergiCreate, {'pasien_id': pasienId});
  static const adminAlergiShow = '/admin/alergi/detail';
  static String toAdminAlergiShow(String pasienId, String namaAlergi) => _query(adminAlergiShow, {'pasien_id': pasienId, 'nama_alergi': namaAlergi});
  static const adminAlergiEdit = '/admin/alergi/edit';
  static String toAdminAlergiEdit(String pasienId, String namaAlergi) => _query(adminAlergiEdit, {'pasien_id': pasienId, 'nama_alergi': namaAlergi});
  static const adminRiwayatPasien = '/admin/riwayat-pasien';
  static String toAdminRiwayatPasien({String? pasienId}) => _query(adminRiwayatPasien, {'pasien_id': pasienId});
  static const adminKehamilan = '/admin/kehamilan';
  static String toAdminKehamilan({String? pasienId}) => _query(adminKehamilan, {'pasien_id': pasienId});
  static const adminKehamilanCreate = '/admin/kehamilan/create';
  static String toAdminKehamilanCreate({String? pasienId}) {
    String url = '/admin/kehamilan/create';
    if (pasienId != null) {
      url = '$url?pasien_id=${Uri.encodeComponent(pasienId)}';
    }
    return url;
  }
  static const adminKehamilanShow = '/admin/kehamilan/:id';
  static String toAdminKehamilanShow(String id) => '/admin/kehamilan/${Uri.encodeComponent(id)}';
  static const adminKehamilanEdit = '/admin/kehamilan/:id/edit';
  static String toAdminKehamilanEdit(String id) => '/admin/kehamilan/${Uri.encodeComponent(id)}/edit';
  static const adminKunjungan = '/admin/kunjungan';
  static const adminKunjunganShow = '/admin/kunjungan/:id';
  static String toAdminKunjunganShow(String id) => '/admin/kunjungan/${Uri.encodeComponent(id)}';
  static const adminPemeriksaan = '/admin/pemeriksaan';
  static const adminPemeriksaanShow = '/admin/pemeriksaan/:id';
  static String toAdminPemeriksaanShow(String id) => '/admin/pemeriksaan/${Uri.encodeComponent(id)}';
  static const adminTransaksi = '/admin/transaksi';
  static const adminTransaksiShow = '/admin/transaksi/:id';
  static String toAdminTransaksiShow(String id) => '/admin/transaksi/${Uri.encodeComponent(id)}';
  static const adminPembelianObat = '/admin/pembelian-obat';
  static const adminPembelianObatShow = '/admin/pembelian-obat/:id';
  static String toAdminPembelianObatShow(String id) => '/admin/pembelian-obat/${Uri.encodeComponent(id)}';
  static const adminPenyesuaianStok = '/admin/penyesuaian-stok';
  static const adminPenyesuaianStokShow = '/admin/penyesuaian-stok/:id';
  static String toAdminPenyesuaianStokShow(String id) => '/admin/penyesuaian-stok/${Uri.encodeComponent(id)}';

  // ======== BIDAN ========
  static const bidanDashboard = '/bidan/dashboard';
  static const bidanAntrian = '/bidan/antrian';
  static const bidanAntrianShow = '/bidan/antrian/:id';
  static String toBidanAntrianShow(String id) => '/bidan/antrian/${Uri.encodeComponent(id)}';
  static const bidanRiwayatKunjungan = '/bidan/riwayat-kunjungan';
  static const bidanRiwayatKunjunganShow = '/bidan/riwayat-kunjungan/:id';
  static String toBidanRiwayatKunjunganShow(String id) => '/bidan/riwayat-kunjungan/${Uri.encodeComponent(id)}';
  static const bidanPasien = '/bidan/pasien';
  static const bidanPasienShow = '/bidan/pasien/:id';
  static String toBidanPasienShow(String id) => '/bidan/pasien/${Uri.encodeComponent(id)}';
  static const bidanPasienEdit = '/bidan/pasien/:id/edit';
  static String toBidanPasienEdit(String id) => '/bidan/pasien/${Uri.encodeComponent(id)}/edit';
  static const bidanAlergi = '/bidan/alergi';
  static String toBidanAlergi({String? pasienId}) => _query(bidanAlergi, {'pasien_id': pasienId});
  static const bidanAlergiCreate = '/bidan/alergi/create';
  static String toBidanAlergiCreate({String? pasienId}) => _query(bidanAlergiCreate, {'pasien_id': pasienId});
  static const bidanAlergiShow = '/bidan/alergi/detail';
  static String toBidanAlergiShow(String pasienId, String namaAlergi) => _query(bidanAlergiShow, {'pasien_id': pasienId, 'nama_alergi': namaAlergi});
  static const bidanAlergiEdit = '/bidan/alergi/edit';
  static String toBidanAlergiEdit(String pasienId, String namaAlergi) => _query(bidanAlergiEdit, {'pasien_id': pasienId, 'nama_alergi': namaAlergi});
  static const bidanRiwayatPasien = '/bidan/riwayat-pasien';
  static String toBidanRiwayatPasien({String? pasienId}) => _query(bidanRiwayatPasien, {'pasien_id': pasienId});
  static const bidanKehamilan = '/bidan/kehamilan';
  static String toBidanKehamilan({String? pasienId}) => _query(bidanKehamilan, {'pasien_id': pasienId});
  static const bidanKehamilanCreate = '/bidan/kehamilan/create';
  static String toBidanKehamilanCreate({String? pasienId}) {
    String url = '/bidan/kehamilan/create';
    if (pasienId != null) {
      url = '$url?pasien_id=${Uri.encodeComponent(pasienId)}';
    }
    return url;
  }
  static const bidanKehamilanShow = '/bidan/kehamilan/:id';
  static String toBidanKehamilanShow(String id) => '/bidan/kehamilan/${Uri.encodeComponent(id)}';
  static const bidanKehamilanEdit = '/bidan/kehamilan/:id/edit';
  static String toBidanKehamilanEdit(String id) => '/bidan/kehamilan/${Uri.encodeComponent(id)}/edit';
  static const bidanPemeriksaan = '/bidan/pemeriksaan';
  static const bidanPemeriksaanCreate = '/bidan/pemeriksaan/create';
  static String toBidanPemeriksaanCreate({String? kunjunganId}) {
    String url = '/bidan/pemeriksaan/create';
    if (kunjunganId != null) {
      url = '$url?kunjungan_id=${Uri.encodeComponent(kunjunganId)}';
    }
    return url;
  }
  static const bidanPemeriksaanShow = '/bidan/pemeriksaan/:id';
  static String toBidanPemeriksaanShow(String id) => '/bidan/pemeriksaan/${Uri.encodeComponent(id)}';
  static const bidanPemeriksaanEdit = '/bidan/pemeriksaan/:id/edit';
  static String toBidanPemeriksaanEdit(String id) => '/bidan/pemeriksaan/${Uri.encodeComponent(id)}/edit';
  static const bidanKb = '/bidan/kb';
  static const bidanResep = '/bidan/resep';
  static String toBidanResep({String? pemeriksaanId}) => _query(bidanResep, {'pemeriksaan_id': pemeriksaanId});
  static const bidanResepCreate = '/bidan/resep/create';
  static String toBidanResepCreate({String? pemeriksaanId}) => _query(bidanResepCreate, {'pemeriksaan_id': pemeriksaanId});
  static const bidanResepShow = '/bidan/resep/detail';
  static String toBidanResepShow(String pemeriksaanId, String obatId) => _query(bidanResepShow, {'pemeriksaan_id': pemeriksaanId, 'obat_id': obatId});
  static const bidanResepEdit = '/bidan/resep/edit';
  static String toBidanResepEdit(String pemeriksaanId, String obatId) => _query(bidanResepEdit, {'pemeriksaan_id': pemeriksaanId, 'obat_id': obatId});
  static const bidanImunisasi = '/bidan/imunisasi';
  static String toBidanImunisasi({String? pemeriksaanId}) => _query(bidanImunisasi, {'pemeriksaan_id': pemeriksaanId});
  static const bidanImunisasiCreate = '/bidan/imunisasi/create';
  static String toBidanImunisasiCreate({String? pemeriksaanId}) => _query(bidanImunisasiCreate, {'pemeriksaan_id': pemeriksaanId});
  static const bidanImunisasiShow = '/bidan/imunisasi/detail';
  static String toBidanImunisasiShow(String pemeriksaanId, String jenisImunisasiId) => _query(bidanImunisasiShow, {'pemeriksaan_id': pemeriksaanId, 'jenis_imunisasi_id': jenisImunisasiId});
  static const bidanImunisasiEdit = '/bidan/imunisasi/edit';
  static String toBidanImunisasiEdit(String pemeriksaanId, String jenisImunisasiId) => _query(bidanImunisasiEdit, {'pemeriksaan_id': pemeriksaanId, 'jenis_imunisasi_id': jenisImunisasiId});
  static const bidanKbCreate = '/bidan/kb/create';
  static String toBidanKbCreate({String? pemeriksaanId}) => _query(bidanKbCreate, {'pemeriksaan_id': pemeriksaanId});
  static const bidanKbShow = '/bidan/kb/detail';
  static String toBidanKbShow(String pemeriksaanId) => _query(bidanKbShow, {'pemeriksaan_id': pemeriksaanId});
  static const bidanKbEdit = '/bidan/kb/edit';
  static String toBidanKbEdit(String pemeriksaanId) => _query(bidanKbEdit, {'pemeriksaan_id': pemeriksaanId});
  static const bidanJadwalKontrol = '/bidan/jadwal-kontrol';

  // ======== STAF ========
  static const stafDashboard = '/staf/dashboard';
  static const stafPasien = '/staf/pasien';
  static const stafPasienCreate = '/staf/pasien/create';
  static const stafPasienShow = '/staf/pasien/:id';
  static String toStafPasienShow(String id) => '/staf/pasien/${Uri.encodeComponent(id)}';
  static const stafPasienEdit = '/staf/pasien/:id/edit';
  static String toStafPasienEdit(String id) => '/staf/pasien/${Uri.encodeComponent(id)}/edit';
  static const stafAlergi = '/staf/alergi';
  static String toStafAlergi({String? pasienId}) => _query(stafAlergi, {'pasien_id': pasienId});
  static const stafAlergiCreate = '/staf/alergi/create';
  static String toStafAlergiCreate({String? pasienId}) => _query(stafAlergiCreate, {'pasien_id': pasienId});
  static const stafAlergiShow = '/staf/alergi/detail';
  static String toStafAlergiShow(String pasienId, String namaAlergi) => _query(stafAlergiShow, {'pasien_id': pasienId, 'nama_alergi': namaAlergi});
  static const stafAlergiEdit = '/staf/alergi/edit';
  static String toStafAlergiEdit(String pasienId, String namaAlergi) => _query(stafAlergiEdit, {'pasien_id': pasienId, 'nama_alergi': namaAlergi});
  static const stafRiwayatPasien = '/staf/riwayat-pasien';
  static String toStafRiwayatPasien({String? pasienId}) => _query(stafRiwayatPasien, {'pasien_id': pasienId});
  static const stafKehamilan = '/staf/kehamilan';
  static String toStafKehamilan({String? pasienId}) => _query(stafKehamilan, {'pasien_id': pasienId});
  static const stafKehamilanCreate = '/staf/kehamilan/create';
  static String toStafKehamilanCreate({String? pasienId}) {
    String url = '/staf/kehamilan/create';
    if (pasienId != null) {
      url = '$url?pasien_id=${Uri.encodeComponent(pasienId)}';
    }
    return url;
  }
  static const stafKehamilanShow = '/staf/kehamilan/:id';
  static String toStafKehamilanShow(String id) => '/staf/kehamilan/${Uri.encodeComponent(id)}';
  static const stafKehamilanEdit = '/staf/kehamilan/:id/edit';
  static String toStafKehamilanEdit(String id) => '/staf/kehamilan/${Uri.encodeComponent(id)}/edit';
  static const stafAntrian = '/staf/antrian';
  static const stafKunjungan = '/staf/kunjungan';
  static const stafKunjunganCreate = '/staf/kunjungan/create';
  static String toStafKunjunganCreate({String? pasienId}) {
    String url = '/staf/kunjungan/create';
    if (pasienId != null) {
      url = '$url?pasien_id=${Uri.encodeComponent(pasienId)}';
    }
    return url;
  }
  static const stafKunjunganShow = '/staf/kunjungan/:id';
  static String toStafKunjunganShow(String id) => '/staf/kunjungan/${Uri.encodeComponent(id)}';
  static const stafKunjunganEdit = '/staf/kunjungan/:id/edit';
  static String toStafKunjunganEdit(String id) => '/staf/kunjungan/${Uri.encodeComponent(id)}/edit';
  static const stafKunjunganLayanan = '/staf/kunjungan-layanan';
  static String toStafKunjunganLayanan({String? kunjunganId}) => _query(stafKunjunganLayanan, {'kunjungan_id': kunjunganId});
  static const stafKunjunganLayananCreate = '/staf/kunjungan-layanan/create';
  static String toStafKunjunganLayananCreate({String? kunjunganId}) => _query(stafKunjunganLayananCreate, {'kunjungan_id': kunjunganId});
  static const stafStruk = '/staf/struk';
  static String toStafStruk({String? transaksiId}) => _query(stafStruk, {'transaksi_id': transaksiId});
  static const stafJadwalKontrol = '/staf/jadwal-kontrol';
  static const stafTagihan = '/staf/tagihan';
  static const stafTagihanShow = '/staf/tagihan/:id';
  static String toStafTagihanShow(String id) => '/staf/tagihan/${Uri.encodeComponent(id)}';
  static const stafTransaksi = '/staf/transaksi';
  static const stafTransaksiCreate = '/staf/transaksi/create';
  static String toStafTransaksiCreate({String? kunjunganId}) {
    String url = '/staf/transaksi/create';
    if (kunjunganId != null) {
      url = '$url?kunjungan_id=${Uri.encodeComponent(kunjunganId)}';
    }
    return url;
  }
  static const stafTransaksiShow = '/staf/transaksi/:id';
  static String toStafTransaksiShow(String id) => '/staf/transaksi/${Uri.encodeComponent(id)}';
  static const stafObat = '/staf/obat';
  static const stafObatCreate = '/staf/obat/create';
  static const stafObatStok = '/staf/obat/stok';
  static const stafObatShow = '/staf/obat/:id';
  static String toStafObatShow(String id) => '/staf/obat/${Uri.encodeComponent(id)}';
  static const stafObatEdit = '/staf/obat/:id/edit';
  static String toStafObatEdit(String id) => '/staf/obat/${Uri.encodeComponent(id)}/edit';
  static const stafSupplier = '/staf/supplier';
  static const stafSupplierCreate = '/staf/supplier/create';
  static const stafSupplierShow = '/staf/supplier/:id';
  static String toStafSupplierShow(String id) => '/staf/supplier/${Uri.encodeComponent(id)}';
  static const stafSupplierEdit = '/staf/supplier/:id/edit';
  static String toStafSupplierEdit(String id) => '/staf/supplier/${Uri.encodeComponent(id)}/edit';
  static const stafPembelianObat = '/staf/pembelian-obat';
  static const stafPembelianObatCreate = '/staf/pembelian-obat/create';
  static const stafPembelianObatShow = '/staf/pembelian-obat/:id';
  static String toStafPembelianObatShow(String id) => '/staf/pembelian-obat/${Uri.encodeComponent(id)}';
  static const stafPembelianObatEdit = '/staf/pembelian-obat/:id/edit';
  static String toStafPembelianObatEdit(String id) => '/staf/pembelian-obat/${Uri.encodeComponent(id)}/edit';
  static const stafPenyesuaianStok = '/staf/penyesuaian-stok';
  static const stafPenyesuaianStokCreate = '/staf/penyesuaian-stok/create';
  static String toStafPenyesuaianStokCreate({String? obatId}) {
    String url = '/staf/penyesuaian-stok/create';
    if (obatId != null) {
      url = '$url?obat_id=${Uri.encodeComponent(obatId)}';
    }
    return url;
  }
  static const stafPenyesuaianStokShow = '/staf/penyesuaian-stok/:id';
  static String toStafPenyesuaianStokShow(String id) => '/staf/penyesuaian-stok/${Uri.encodeComponent(id)}';

  // ======== OWNER ========
  static const ownerDashboard = '/owner/dashboard';
  static const ownerLaporan = '/owner/laporan';
  static const ownerLaporanRingkasan = '/owner/laporan/ringkasan';
  static const ownerLaporanEkspor = '/owner/laporan/ekspor';
  static const ownerLaporanKeuanganPendapatanHarian = '/owner/laporan/keuangan/pendapatan-harian';
  static const ownerLaporanKeuanganPendapatanBulanan = '/owner/laporan/keuangan/pendapatan-bulanan';
  static const ownerLaporanKeuanganPendapatanTahunan = '/owner/laporan/keuangan/pendapatan-tahunan';
  static const ownerLaporanKeuanganPerLayanan = '/owner/laporan/keuangan/per-layanan';
  static const ownerLaporanKeuanganPerObat = '/owner/laporan/keuangan/per-obat';
  static const ownerLaporanKeuanganPerMetodeBayar = '/owner/laporan/keuangan/per-metode-bayar';
  static const ownerLaporanKeuanganPerKasir = '/owner/laporan/keuangan/per-kasir';
  static const ownerLaporanKeuanganTransaksi = '/owner/laporan/keuangan/transaksi';
  static const ownerLaporanKeuanganTransaksiBatal = '/owner/laporan/keuangan/transaksi-batal';
  static const ownerLaporanKeuanganPengeluaranPembelian = '/owner/laporan/keuangan/pengeluaran-pembelian';
  static const ownerLaporanKeuanganLabaRugi = '/owner/laporan/keuangan/laba-rugi';
  static const ownerLaporanKunjunganHarian = '/owner/laporan/kunjungan/harian';
  static const ownerLaporanKunjunganBulanan = '/owner/laporan/kunjungan/bulanan';
  static const ownerLaporanKunjunganPerLayanan = '/owner/laporan/kunjungan/per-layanan';
  static const ownerLaporanKunjunganPerStatus = '/owner/laporan/kunjungan/per-status';
  static const ownerLaporanKunjunganJamSibuk = '/owner/laporan/kunjungan/jam-sibuk';
  static const ownerLaporanKunjunganWaktuTunggu = '/owner/laporan/kunjungan/waktu-tunggu';
  static const ownerLaporanPasienBaru = '/owner/laporan/pasien/baru';
  static const ownerLaporanPasienKunjunganUlang = '/owner/laporan/pasien/kunjungan-ulang';
  static const ownerLaporanPasienDemografi = '/owner/laporan/pasien/demografi';
  static const ownerLaporanKlinisImunisasi = '/owner/laporan/klinis/imunisasi';
  static const ownerLaporanKlinisKb = '/owner/laporan/klinis/kb';
  static const ownerLaporanKlinisKehamilan = '/owner/laporan/klinis/kehamilan';
  static const ownerLaporanKlinisDiagnosaTerbanyak = '/owner/laporan/klinis/diagnosa-terbanyak';
  static const ownerLaporanKlinisJadwalKontrol = '/owner/laporan/klinis/jadwal-kontrol';
  static const ownerLaporanKinerjaBidan = '/owner/laporan/kinerja/bidan';
  static const ownerLaporanKinerjaStaf = '/owner/laporan/kinerja/staf';
  static const ownerLaporanObatStok = '/owner/laporan/obat/stok';
  static const ownerLaporanObatStokMenipis = '/owner/laporan/obat/stok-menipis';
  static const ownerLaporanObatTerlaris = '/owner/laporan/obat/terlaris';
  static const ownerLaporanObatPembelian = '/owner/laporan/obat/pembelian';
  static const ownerLaporanObatPerSupplier = '/owner/laporan/obat/per-supplier';
  static const ownerLaporanObatPenyesuaianStok = '/owner/laporan/obat/penyesuaian-stok';

  // ======== STAF ========
  static const stafAntrianLayar = '/staf/antrian/layar';
}