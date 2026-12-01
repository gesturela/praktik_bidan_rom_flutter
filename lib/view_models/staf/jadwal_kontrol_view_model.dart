import '../../services/api_client.dart';
import '../../services/api_exception.dart';
import '../../services/staf/jadwal_kontrol_service.dart';
import '../base_view_model.dart';

/// Rentang tanggal kontrol (null = tanpa batas di sisi itu).
class _Rentang {
  final DateTime? dari;
  final DateTime? sampai;
  const _Rentang({this.dari, this.sampai});
}

/// View model halaman Jadwal Kontrol (Staf), hanya-baca.
///
/// Kontrak lengkap ada di komentar atas views/staf/jadwal_kontrol/index.dart.
///
/// Filter status:
///   'semua'      : tanpa batas tanggal
///   'terlambat'  : tanggal kontrol  < hari ini
///   'hari_ini'   : tanggal kontrol == hari ini
///   'mendatang'  : tanggal kontrol  > hari ini
class JadwalKontrolViewModel extends BaseViewModel {
  final JadwalKontrolService _service = JadwalKontrolService();

  // ---------------------------------------------------------------------------
  // DATA
  // ---------------------------------------------------------------------------

  List<JadwalKontrol> daftar = [];
  int total = 0;
  int halamanSekarang = 1;
  int halamanTerakhir = 1;

  bool get adaHalamanBerikutnya => halamanSekarang < halamanTerakhir;

  // Kartu KPI (tidak terpengaruh pencarian / filter).
  int jumlahTerlambat = 0;
  int jumlahHariIni = 0;
  int jumlahMingguIni = 0; // 1..7 hari ke depan

  // Filter aktif.
  String kataCari = '';
  String filterStatus = 'semua';

  static const List<String> _statusSah = [
    'semua',
    'terlambat',
    'hari_ini',
    'mendatang',
  ];

  /// Penanda permintaan terbaru. Jika pengguna mengetik / mengganti filter
  /// cepat-cepat, jawaban permintaan lama dibuang agar tidak menimpa yang baru.
  int _nomorPermintaan = 0;

  // ---------------------------------------------------------------------------
  // MEMUAT DATA
  // ---------------------------------------------------------------------------

  /// Memuat satu halaman sesuai kataCari & filterStatus, sekaligus
  /// menyegarkan angka KPI. Mengembalikan true jika daftar berhasil dimuat.
  Future<bool> muat({int halaman = 1}) async {
    final int nomor = ++_nomorPermintaan;
    final _Rentang rentang = _rentangDariStatus(filterStatus);

    // KPI dijalankan paralel dengan daftar; gagalnya KPI tidak
    // menggagalkan halaman (angka lama dipertahankan).
    final Future<void> muatKpi = _muatKpi(nomor);

    final bool berhasil = await jalankan(() async {
      final ApiPage<JadwalKontrol> hasil = await _service.ambilHalaman(
        halaman: halaman,
        kataCari: kataCari,
        dari: rentang.dari,
        sampai: rentang.sampai,
      );

      if (nomor != _nomorPermintaan) {
        return; // sudah ada permintaan yang lebih baru
      }

      daftar = hasil.data;
      total = hasil.total;
      halamanSekarang = hasil.halamanSekarang;
      halamanTerakhir = hasil.halamanTerakhir;
    });

    await muatKpi;
    return berhasil;
  }

  /// Pencarian: simpan kata, kembali ke halaman 1.
  Future<void> cariData(String kata) async {
    kataCari = kata.trim();
    await muat(halaman: 1);
  }

  /// Ganti filter status, kembali ke halaman 1.
  Future<void> ubahFilter(String status) async {
    filterStatus = _statusSah.contains(status) ? status : 'semua';
    await muat(halaman: 1);
  }

  /// Hapus pencarian dan filter, lalu muat ulang.
  Future<void> resetFilter() async {
    kataCari = '';
    filterStatus = 'semua';
    await muat(halaman: 1);
  }

  // ---------------------------------------------------------------------------
  // KPI
  // ---------------------------------------------------------------------------

  Future<void> _muatKpi(int nomor) async {
    try {
      final _Rentang terlambat = _rentangDariStatus('terlambat');
      final _Rentang hariIni = _rentangDariStatus('hari_ini');
      final _Rentang mingguIni = _rentangMingguIni();

      final List<int> hasil = await Future.wait<int>([
        _service.hitung(dari: terlambat.dari, sampai: terlambat.sampai),
        _service.hitung(dari: hariIni.dari, sampai: hariIni.sampai),
        _service.hitung(dari: mingguIni.dari, sampai: mingguIni.sampai),
      ]);

      if (nomor != _nomorPermintaan) {
        return;
      }

      jumlahTerlambat = hasil[0];
      jumlahHariIni = hasil[1];
      jumlahMingguIni = hasil[2];
      notifyListeners();
    } on ApiException {
      // Diabaikan: angka KPI lama tetap tampil.
    } catch (_) {
      // Respons tidak sesuai bentuk yang diharapkan: abaikan juga.
    }
  }

  // ---------------------------------------------------------------------------
  // RENTANG TANGGAL
  // ---------------------------------------------------------------------------

  DateTime _hariIni() {
    final DateTime sekarang = DateTime.now();
    return DateTime(sekarang.year, sekarang.month, sekarang.day);
  }

  DateTime _geser(DateTime tanggal, int hari) {
    return DateTime(tanggal.year, tanggal.month, tanggal.day + hari);
  }

  _Rentang _rentangDariStatus(String status) {
    final DateTime hariIni = _hariIni();

    if (status == 'terlambat') {
      return _Rentang(sampai: _geser(hariIni, -1));
    }
    if (status == 'hari_ini') {
      return _Rentang(dari: hariIni, sampai: hariIni);
    }
    if (status == 'mendatang') {
      return _Rentang(dari: _geser(hariIni, 1));
    }
    return const _Rentang();
  }

  /// 1..7 hari ke depan (besok sampai 7 hari lagi).
  _Rentang _rentangMingguIni() {
    final DateTime hariIni = _hariIni();
    return _Rentang(dari: _geser(hariIni, 1), sampai: _geser(hariIni, 7));
  }
}