import '../../models/kunjungan_model.dart';
import '../../models/pasien_model.dart';
import '../../services/api_client.dart';
import '../../services/api_exception.dart';
import '../../services/bidan/antrian_service.dart';
import '../base_view_model.dart';

/// View model Antrian (peran Bidan): daftar, detail, dan panggil pasien.
///
/// Contoh di view:
///   final vm = context.read<AntrianViewModel>();
///   vm.muat();                          // saat halaman dibuka
///   vm.ubahStatus('menunggu');          // filter status
///   vm.halamanBerikutnya();             // paginasi
///   final ok = await vm.panggil(id);    // tombol Panggil
class AntrianViewModel extends BaseViewModel {
  final AntrianService _service = AntrianService();

  // ---- Data daftar
  List<KunjunganModel> daftar = [];
  int halamanSekarang = 1;
  int halamanTerakhir = 1;
  int perHalaman = 0;
  int total = 0;

  // ---- Data detail
  KunjunganModel? detail;

  // ---- Data pasien (dari tabel `pasien`), kunci = pasien_id.
  // KunjunganModel tidak membawa nama pasien, jadi diambil terpisah.
  final Map<int, PasienModel> _pasien = {};

  // ---- Ringkasan untuk kartu KPI (jumlah per status pada tanggal filter)
  int jumlahSemua = 0;
  int jumlahMenunggu = 0;
  int jumlahDilayani = 0; // status 'diperiksa'
  int jumlahSelesai = 0;

  // ---- Filter aktif
  String? filterTanggal; // yyyy-MM-dd, null = hari ini (ditentukan server)
  String? filterStatus; // null = semua status
  String kataCari = '';

  // ---------------------------------------------------------------------------
  // STATUS TURUNAN
  // ---------------------------------------------------------------------------

  bool get adaHalamanBerikutnya => halamanSekarang < halamanTerakhir;
  bool get adaHalamanSebelumnya => halamanSekarang > 1;
  bool get kosong => daftar.isEmpty;

  // ---------------------------------------------------------------------------
  // MEMUAT DATA
  // ---------------------------------------------------------------------------

  /// Memuat daftar antrian. [halaman] default halaman 1.
  /// Mengembalikan true jika berhasil.
  Future<bool> muat({int halaman = 1}) async {
    final bool berhasil = await jalankan(() async {
      final ApiPage<KunjunganModel> hasil = await _service.ambilSemua(
        halaman: halaman,
        tanggal: filterTanggal,
        status: filterStatus,
        cari: kataCari,
      );
      _isiDaftar(hasil);
      await _muatPasien(hasil.data.map((k) => k.pasienId));
    });

    // Ringkasan hanya dimuat ulang saat tidak ada filter status / kata cari
    // (muat awal, tarik-untuk-segarkan, reset filter).
    if (berhasil && filterStatus == null && kataCari.isEmpty) {
      await muatRingkasan();
    }
    return berhasil;
  }

  /// Menerapkan filter dari view lalu memuat [halaman].
  /// Kata kosong / status null = tanpa filter.
  Future<bool> terapkanFilter({String? cari, String? status, int halaman = 1}) {
    kataCari = (cari ?? '').trim();
    filterStatus = status;
    return muat(halaman: halaman);
  }

  /// Data pasien dari cache, atau null jika belum / gagal dimuat.
  PasienModel? pasienDari(int pasienId) => _pasien[pasienId];

  /// Menghitung jumlah antrian per status (membaca `total` dari paginasi).
  /// Gagal -> diabaikan, angka lama dipertahankan.
  Future<void> muatRingkasan() async {
    try {
      final hasil = await Future.wait([
        _service.ambilSemua(tanggal: filterTanggal),
        _service.ambilSemua(tanggal: filterTanggal, status: 'menunggu'),
        _service.ambilSemua(tanggal: filterTanggal, status: 'diperiksa'),
        _service.ambilSemua(tanggal: filterTanggal, status: 'selesai'),
      ]);
      jumlahSemua = hasil[0].total;
      jumlahMenunggu = hasil[1].total;
      jumlahDilayani = hasil[2].total;
      jumlahSelesai = hasil[3].total;
      notifyListeners();
    } on ApiException {
      // Kartu KPI tidak kritis; daftar tetap tampil.
    }
  }

  /// Mengambil data pasien yang belum ada di cache (paralel).
  /// Kegagalan satu pasien tidak menggagalkan daftar (nama tampil "tanpa nama").
  Future<void> _muatPasien(Iterable<int> daftarId) async {
    final Set<int> perlu = daftarId.where((id) => !_pasien.containsKey(id)).toSet();
    await Future.wait(perlu.map((id) async {
      try {
        _pasien[id] = await _service.ambilPasien(id);
      } on ApiException {
        // dilewati
      }
    }));
  }

  /// Memuat ulang halaman yang sedang dibuka (pull-to-refresh / setelah aksi).
  Future<bool> muatUlang() {
    return muat(halaman: halamanSekarang);
  }

  Future<bool> halamanBerikutnya() async {
    if (!adaHalamanBerikutnya) {
      return false;
    }
    return muat(halaman: halamanSekarang + 1);
  }

  Future<bool> halamanSebelumnya() async {
    if (!adaHalamanSebelumnya) {
      return false;
    }
    return muat(halaman: halamanSekarang - 1);
  }

  /// Memuat detail satu antrian ke [detail].
  Future<bool> muatDetail(int id) {
    return jalankan(() async {
      final KunjunganModel hasil = await _service.ambilSatu(id);
      detail = hasil;
      await _muatPasien([hasil.pasienId]);
    });
  }

  /// Dipanggil saat halaman detail ditutup.
  void bersihkanDetail() {
    detail = null;
  }

  // ---------------------------------------------------------------------------
  // FILTER
  // ---------------------------------------------------------------------------

  /// Mengganti tanggal (yyyy-MM-dd) lalu memuat ulang dari halaman 1.
  Future<bool> ubahTanggal(String? tanggal) {
    filterTanggal = tanggal;
    return muat();
  }

  /// Mengganti status (null = semua) lalu memuat ulang dari halaman 1.
  Future<bool> ubahStatus(String? status) {
    filterStatus = status;
    return muat();
  }

  /// Mengganti kata pencarian lalu memuat ulang dari halaman 1.
  Future<bool> cari(String kata) {
    kataCari = kata.trim();
    return muat();
  }

  /// Mengembalikan semua filter ke bawaan.
  Future<bool> resetFilter() {
    filterTanggal = null;
    filterStatus = null;
    kataCari = '';
    return muat();
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  /// Memanggil pasien. Setelah berhasil, daftar dimuat ulang agar status
  /// terbaru tampil. Mengembalikan true jika pemanggilan berhasil.
  Future<bool> panggil(int id) async {
    final bool berhasil = await kirim(() async {
      final KunjunganModel? baru = await _service.panggil(id);
      if (baru != null && detail != null) {
        detail = baru;
      }
    });

    if (berhasil) {
      await muatUlang();
      await muatRingkasan();
    }
    return berhasil;
  }

  // ---------------------------------------------------------------------------
  // FUNGSI BANTU
  // ---------------------------------------------------------------------------

  void _isiDaftar(ApiPage<KunjunganModel> hasil) {
    daftar = hasil.data;
    halamanSekarang = hasil.halamanSekarang;
    halamanTerakhir = hasil.halamanTerakhir;
    perHalaman = hasil.perHalaman;
    total = hasil.total;
  }
}