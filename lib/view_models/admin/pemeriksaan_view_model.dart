import '../../services/admin/pemeriksaan_service.dart';
import '../base_view_model.dart';

/// View model pemeriksaan (Admin, hanya baca).
/// Dipakai oleh views/admin/pemeriksaan/index.dart dan show.dart.
class PemeriksaanViewModel extends BaseViewModel {
  final PemeriksaanService _service = PemeriksaanService();

  // ---- Daftar (index) -------------------------------------------------------
  List<PemeriksaanAdmin> daftar = [];
  int halamanSekarang = 1;
  int halamanTerakhir = 1;
  int total = 0;

  // ---- Detail (show) --------------------------------------------------------
  PemeriksaanAdmin? detail;

  // Penanda permintaan terbaru. Jawaban permintaan lama (misal saat pengguna
  // mengetik cepat atau pindah halaman) dibuang agar tidak menimpa yang baru.
  int _nomorDaftar = 0;
  int _nomorDetail = 0;

  /// Memuat satu halaman daftar. Bila gagal, data lama tetap dipertahankan
  /// dan error tersedia lewat adaError / pesanError.
  Future<void> muat({int halaman = 1, String? cari}) async {
    final int nomor = ++_nomorDaftar;

    await jalankan(() async {
      final hasil = await _service.ambilSemua(halaman: halaman, cari: cari);
      if (nomor != _nomorDaftar) {
        return; // sudah ada permintaan yang lebih baru
      }
      daftar = hasil.data;
      halamanSekarang = hasil.halamanSekarang;
      halamanTerakhir = hasil.halamanTerakhir;
      total = hasil.total;
    });
  }

  /// Memuat satu pemeriksaan. Detail lama dipertahankan saat memuat ulang
  /// id yang sama (tanpa berkedip); id berbeda mengosongkannya dulu.
  Future<void> muatDetail(String id) async {
    final int nomor = ++_nomorDetail;

    if (detail != null && detail!.pemeriksaan.id.toString() != id) {
      detail = null;
    }

    await jalankan(() async {
      final hasil = await _service.ambilSatu(id);
      if (nomor != _nomorDetail) {
        return;
      }
      detail = hasil;
    });
  }
}