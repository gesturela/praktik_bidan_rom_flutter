import '../../models/layanan_model.dart';
import '../../services/admin/layanan_service.dart';
import '../base_view_model.dart';

/// View model layanan (Admin). Dipakai oleh views/admin/layanan:
/// index, create, edit, dan show (masing-masing membuat instance sendiri).
///
/// Pola pemakaian:
///   MEMUAT data  -> jalankan()  -> vm.sedangMemuat
///   MENGIRIM data -> kirim()    -> vm.sedangMenyimpan
/// Error ada di vm.error / vm.pesanError / vm.kesalahanUntuk('kolom').
class LayananViewModel extends BaseViewModel {
  final LayananService _service = LayananService();

  // ---------------------------------------------------------------------------
  // DATA UNTUK VIEW
  // ---------------------------------------------------------------------------

  /// Isi halaman daftar yang sedang tampil (index.dart).
  List<LayananModel> daftar = [];

  /// Info halaman (paginasi).
  int halamanSekarang = 1;
  int halamanTerakhir = 1;
  int total = 0;

  /// Satu layanan untuk halaman show.dart dan edit.dart.
  LayananModel? detail;

  // ---------------------------------------------------------------------------
  // MEMUAT
  // ---------------------------------------------------------------------------

  /// Memuat satu halaman daftar. [cari] = kata kunci pencarian nama layanan.
  /// Bila gagal, daftar dikosongkan agar view menampilkan keadaan error
  /// (dengan tombol "Coba Lagi") dan tidak menampilkan data basi.
  Future<void> muat({int halaman = 1, String? cari}) async {
    final bool berhasil = await jalankan(() async {
      final hasil = await _service.ambilSemua(halaman: halaman, cari: cari);
      daftar = hasil.data;
      halamanSekarang = hasil.halamanSekarang;
      halamanTerakhir = hasil.halamanTerakhir;
      total = hasil.total;
    });

    if (!berhasil) {
      daftar = [];
      halamanSekarang = 1;
      halamanTerakhir = 1;
      total = 0;
      notifyListeners();
    }
  }

  /// Memuat satu layanan. Bila gagal karena 404 (mis. sudah dihapus pengguna
  /// lain), detail dikosongkan agar view menampilkan "tidak ditemukan".
  /// Untuk error lain, data lama tetap tampil.
  Future<void> muatDetail(int id) async {
    final bool berhasil = await jalankan(() async {
      detail = await _service.ambil(id);
    });

    if (!berhasil && error?.tidakDitemukan == true) {
      detail = null;
      notifyListeners();
    }
  }

  // ---------------------------------------------------------------------------
  // MENGIRIM  (true = berhasil, false = gagal; rincian ada di vm.error)
  // ---------------------------------------------------------------------------

  /// Tambah layanan baru. [data]: {nama_layanan, tarif, aktif}.
  Future<bool> simpan(Map<String, dynamic> data) {
    return kirim(() => _service.tambah(data));
  }

  /// Ubah layanan. [data]: {nama_layanan, tarif, aktif}.
  Future<bool> perbarui(int id, Map<String, dynamic> data) {
    return kirim(() => _service.ubah(id, data));
  }

  /// Aktifkan / nonaktifkan layanan.
  Future<bool> setAktif(int id, bool aktif) {
    return kirim(() => _service.setAktif(id, aktif));
  }

  /// Hapus layanan. Gagal dengan error.konflik == true bila sudah dipakai.
  Future<bool> hapus(int id) {
    return kirim(() => _service.hapus(id));
  }
}