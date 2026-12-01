import '../../services/api_client.dart';
import '../../services/staf/tagihan_service.dart';
import '../base_view_model.dart';

/// View model tagihan (peran Staf). Read-only.
///
/// Dipakai oleh:
///   views/staf/tagihan/index.dart  -> daftar, halamanSekarang, halamanTerakhir,
///                                     total, muat()
///   views/staf/tagihan/show.dart   -> tagihan, muatDetail()
///
/// Status loading / error (sedangMemuat, adaError, pesanError, error) berasal
/// dari [BaseViewModel]. Tagihan tidak punya model sendiri (lihat
/// tagihan_service.dart), jadi datanya berupa Map JSON.
class StafTagihanViewModel extends BaseViewModel {
  final TagihanService _service = TagihanService();

  // ---------------------------------------------------------------------------
  // DATA (dibaca oleh view)
  // ---------------------------------------------------------------------------

  /// Isi halaman daftar yang sedang dibuka.
  List<Map<String, dynamic>> daftar = [];

  /// Halaman yang sedang dibuka (mulai dari 1).
  int halamanSekarang = 1;

  /// Halaman terakhir menurut server.
  int halamanTerakhir = 1;

  /// Total tagihan di server (semua halaman).
  int total = 0;

  /// Satu tagihan yang dibuka di halaman detail. Null sebelum dimuat / gagal.
  Map<String, dynamic>? tagihan;

  // ---------------------------------------------------------------------------
  // DAFTAR
  // ---------------------------------------------------------------------------

  /// Memuat satu halaman daftar tagihan.
  /// [cari] : nama pasien / no. antrian (null = tanpa filter).
  /// Mengembalikan true jika berhasil. Bila gagal, isi daftar sebelumnya
  /// dipertahankan dan error tersedia di [pesanError].
  Future<bool> muat({int halaman = 1, String? cari}) {
    return jalankan(() async {
      final ApiPage<Map<String, dynamic>> hasil = await _service.ambilSemua(
        halaman: halaman,
        cari: cari,
      );

      daftar = hasil.data;
      halamanSekarang = hasil.halamanSekarang;
      halamanTerakhir = hasil.halamanTerakhir;
      total = hasil.total;
    });
  }

  // ---------------------------------------------------------------------------
  // DETAIL
  // ---------------------------------------------------------------------------

  /// Memuat satu tagihan. [id] adalah id kunjungan.
  /// Data lama dikosongkan lebih dulu agar halaman tidak menampilkan tagihan
  /// milik id sebelumnya selama memuat / jika gagal (mis. 404).
  Future<bool> muatDetail(String id) {
    tagihan = null;

    return jalankan(() async {
      tagihan = await _service.ambilSatu(id);
    });
  }
}