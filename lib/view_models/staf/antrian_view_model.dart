import '../../services/staf/antrian_service.dart';
import '../base_view_model.dart';

// View hanya mengimpor file ini, jadi AntrianItem diteruskan dari sini.
export '../../services/staf/antrian_service.dart' show AntrianItem;

/// View model Antrian (peran Staf).
///
/// Dipakai dua halaman:
///  - views/staf/antrian/index.dart        -> muat(), filter, paginasi, KPI
///  - views/staf/antrian/layar/index.dart  -> muatLayar(), daftarLayar
class AntrianViewModel extends BaseViewModel {
  final AntrianService _service = AntrianService();

  // ---------------------------------------------------------------------------
  // DATA HALAMAN ANTRIAN
  // ---------------------------------------------------------------------------
  List<AntrianItem> daftar = [];

  // KPI
  int jumlahTotal = 0;
  int jumlahMenunggu = 0;
  int jumlahDilayani = 0; // dipanggil + diperiksa
  int jumlahSelesai = 0;

  // Paginasi
  int halamanSekarang = 1;
  int halamanTerakhir = 1;
  int total = 0;

  // Filter aktif
  String cari = '';
  String? status; // null = semua status
  DateTime tanggal = _hariIni();

  /// Penanda permintaan terbaru. Jawaban permintaan lama (mis. pengguna masih
  /// mengetik / berganti filter) diabaikan agar tidak menimpa data terbaru.
  int _nomorPermintaan = 0;

  static DateTime _hariIni() {
    final DateTime sekarang = DateTime.now();
    return DateTime(sekarang.year, sekarang.month, sekarang.day);
  }

  // ---------------------------------------------------------------------------
  // AKSI HALAMAN ANTRIAN
  // ---------------------------------------------------------------------------

  /// Memuat ulang daftar sesuai filter & halaman saat ini.
  Future<void> muat() async {
    final int nomor = ++_nomorPermintaan;

    await jalankan(() async {
      final AntrianHasil hasil = await _service.ambilDaftar(
        halaman: halamanSekarang,
        tanggal: tanggal,
        status: status,
        cari: cari,
      );

      if (nomor != _nomorPermintaan) {
        return; // sudah ada permintaan yang lebih baru
      }

      daftar = hasil.halaman.data;
      halamanSekarang = hasil.halaman.halamanSekarang;
      halamanTerakhir = hasil.halaman.halamanTerakhir;
      total = hasil.halaman.total;

      _isiKpi(hasil);
    });
  }

  Future<void> keHalaman(int halaman) async {
    if (halaman < 1 || halaman > halamanTerakhir || halaman == halamanSekarang) {
      return;
    }
    halamanSekarang = halaman;
    await muat();
  }

  Future<void> ubahCari(String teks) async {
    if (teks == cari) {
      return;
    }
    cari = teks;
    halamanSekarang = 1;
    await muat();
  }

  Future<void> ubahStatus(String? statusBaru) async {
    if (statusBaru == status) {
      return;
    }
    status = statusBaru;
    halamanSekarang = 1;
    await muat();
  }

  Future<void> ubahTanggal(DateTime tanggalBaru) async {
    tanggal = DateTime(tanggalBaru.year, tanggalBaru.month, tanggalBaru.day);
    halamanSekarang = 1;
    await muat();
  }

  /// Mengisi kartu KPI. Bila server mengirim 'ringkasan' dipakai apa adanya
  /// (angka seluruh hari itu). Bila tidak, dihitung dari halaman yang
  /// sedang dimuat, dan total memakai total paginasi.
  void _isiKpi(AntrianHasil hasil) {
    final AntrianRingkasan? r = hasil.ringkasan;
    if (r != null) {
      jumlahTotal = r.total;
      jumlahMenunggu = r.menunggu;
      jumlahDilayani = r.dilayani;
      jumlahSelesai = r.selesai;
      return;
    }

    int menunggu = 0;
    int dilayani = 0;
    int selesai = 0;
    for (final item in daftar) {
      if (item.status == 'menunggu') {
        menunggu++;
      } else if (item.status == 'dipanggil' || item.status == 'diperiksa') {
        dilayani++;
      } else if (item.status == 'selesai') {
        selesai++;
      }
    }
    jumlahTotal = total;
    jumlahMenunggu = menunggu;
    jumlahDilayani = dilayani;
    jumlahSelesai = selesai;
  }

  // ---------------------------------------------------------------------------
  // LAYAR MONITOR
  // ---------------------------------------------------------------------------

  /// Semua kunjungan hari ini (tanpa paginasi, tidak terpengaruh filter).
  List<AntrianItem> daftarLayar = [];

  /// null = belum pernah berhasil dimuat.
  DateTime? terakhirDiperbarui;

  /// Dipanggil berkala oleh layar. Bila gagal, daftarLayar lama tetap
  /// ditampilkan (view memakai adaError untuk penanda "terputus").
  Future<void> muatLayar() async {
    await jalankan(() async {
      daftarLayar = await _service.ambilLayar();
      terakhirDiperbarui = DateTime.now();
    });
  }
}