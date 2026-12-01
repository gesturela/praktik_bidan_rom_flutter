import '../../models/jenis_imunisasi_model.dart';
import '../../services/admin/jenis_imunisasi_service.dart';
import '../base_view_model.dart';

/// View model Jenis Imunisasi (Admin). Dipakai 4 halaman:
///   index  -> muat(), hapus()
///   create -> tambah()
///   edit   -> ambil(), ubah()
///   show   -> ambil(), hapus()
///
/// Status memuat/menyimpan & error (pesanError, kesalahanUntuk('kolom'),
/// error?.validasiGagal / tidakDitemukan / konflik) berasal dari BaseViewModel.
class JenisImunisasiViewModel extends BaseViewModel {
  final JenisImunisasiService _service = JenisImunisasiService();

  // ---------------------------------------------------------------------------
  // DATA (dibaca oleh view)
  // ---------------------------------------------------------------------------

  /// Isi halaman daftar saat ini.
  List<JenisImunisasiModel> daftar = [];

  /// Info paginasi.
  int halamanSekarang = 1;
  int halamanTerakhir = 1;
  int perHalaman = 15;
  int total = 0;

  /// Satu data untuk halaman show / edit.
  JenisImunisasiModel? detail;

  /// Penomor permintaan daftar: hasil permintaan lama (mis. pencarian yang
  /// sudah diganti) dibuang agar tidak menimpa hasil yang lebih baru.
  int _noPermintaan = 0;

  // ---------------------------------------------------------------------------
  // BACA
  // ---------------------------------------------------------------------------

  /// Memuat daftar. true = berhasil.
  Future<bool> muat({int halaman = 1, String? cari}) {
    final int nomor = ++_noPermintaan;

    return jalankan(() async {
      final hasil = await _service.ambilSemua(halaman: halaman, cari: cari);
      if (nomor != _noPermintaan) {
        return; // sudah ada permintaan yang lebih baru
      }
      daftar = hasil.data;
      halamanSekarang = hasil.halamanSekarang;
      halamanTerakhir = hasil.halamanTerakhir;
      perHalaman = hasil.perHalaman;
      total = hasil.total;
    });
  }

  /// Memuat satu data ke [detail].
  Future<bool> ambil(int id) {
    return jalankan(() async {
      detail = await _service.ambil(id);
    });
  }

  // ---------------------------------------------------------------------------
  // TULIS
  // ---------------------------------------------------------------------------

  /// Tambah. [data] = {'nama_imunisasi': String, 'harga': int}
  Future<bool> tambah(Map<String, dynamic> data) {
    return kirim(() async {
      await _service.tambah(data);
    });
  }

  /// Ubah. Setelah berhasil, [detail] diperbarui dengan data dari server.
  Future<bool> ubah(int id, Map<String, dynamic> data) {
    return kirim(() async {
      detail = await _service.ubah(id, data);
    });
  }

  /// Hapus di server. Memuat ulang daftar/halaman tujuan menjadi tugas view.
  /// Gagal 409 (masih dipakai) -> pesanError berisi alasan dari server.
  Future<bool> hapus(int id) {
    return kirim(() async {
      await _service.hapus(id);
    });
  }
}