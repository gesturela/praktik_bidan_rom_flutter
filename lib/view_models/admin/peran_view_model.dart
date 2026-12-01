import '../../models/peran_model.dart';
import '../../services/admin/peran_service.dart';
import '../base_view_model.dart';

/// View model Peran (Admin). Dipakai oleh views/admin/peran/{index,create,edit,show}.dart
///
///   index   : muat(), hapus()
///   create  : tambah()
///   edit    : muatDetail(), ubah()
///   show    : muatDetail(), hapus()
///
/// Status & error (sedangMemuat, sedangMenyimpan, pesanError, kesalahanUntuk,
/// error) diwarisi dari [BaseViewModel].
class PeranViewModel extends BaseViewModel {
  final PeranService _service = PeranService();

  // ---------------------------------------------------------------------------
  // DATA UNTUK VIEW
  // ---------------------------------------------------------------------------

  /// Isi halaman daftar saat ini (index.dart).
  List<PeranModel> daftar = [];

  /// Info paginasi (index.dart).
  int halamanSekarang = 1;
  int halamanTerakhir = 1;
  int perHalaman = 0;
  int total = 0;

  /// Satu peran untuk halaman edit / show.
  PeranModel? peran;

  /// Penanda permintaan terbaru. Jika pengguna mengetik cepat di kolom cari,
  /// jawaban lama yang datang terlambat diabaikan agar tidak menimpa hasil baru.
  int _urutanMuat = 0;

  // ---------------------------------------------------------------------------
  // MEMUAT DATA
  // ---------------------------------------------------------------------------

  /// Memuat satu halaman daftar peran (opsional dengan kata kunci [cari]).
  Future<bool> muat({int halaman = 1, String? cari}) {
    return jalankan(() async {
      final int saya = ++_urutanMuat;

      final hasil = await _service.ambilSemua(halaman: halaman, cari: cari);
      if (saya != _urutanMuat) return; // sudah ada permintaan yang lebih baru

      daftar = hasil.data;
      halamanSekarang = hasil.halamanSekarang;
      halamanTerakhir = hasil.halamanTerakhir;
      perHalaman = hasil.perHalaman;
      total = hasil.total;
    });
  }

  /// Memuat satu peran berdasarkan [id] (edit.dart, show.dart).
  Future<bool> muatDetail(String id) {
    return jalankan(() async {
      peran = await _service.ambil(id);
    });
  }

  // ---------------------------------------------------------------------------
  // MENGIRIM DATA
  // ---------------------------------------------------------------------------

  /// Tambah peran. [data]: {'nama_peran': ..., 'keterangan': ...}
  /// true = berhasil. Jika gagal 422, lihat kesalahanUntuk('nama_peran').
  Future<bool> tambah(Map<String, dynamic> data) {
    return kirim(() => _service.tambah(data));
  }

  /// Ubah peran. [data]: {'nama_peran': ..., 'keterangan': ...}
  Future<bool> ubah(String id, Map<String, dynamic> data) {
    return kirim(() => _service.ubah(id, data));
  }

  /// Hapus peran. true = berhasil.
  /// Gagal 403 (peran bawaan) / 409 (masih dipakai pengguna): pesan dari server
  /// ada di pesanError.
  ///
  /// Sengaja TIDAK mengubah [daftar] / [peran]: index.dart memuat ulang sendiri
  /// dan show.dart langsung berpindah halaman, sehingga layar tidak berkedip.
  Future<bool> hapus(int id) {
    return kirim(() => _service.hapus(id));
  }
}