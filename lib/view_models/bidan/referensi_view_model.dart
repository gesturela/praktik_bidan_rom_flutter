import '../../models/obat_model.dart';
import '../../services/bidan/referensi_service.dart';
import '../base_view_model.dart';

/// Data referensi untuk dropdown di halaman Bidan (read-only).
///
/// Saat ini: daftar obat. Hanya memakai ObatModel yang sudah ada.
///
///   context.read<BidanReferensiViewModel>().muatObat();
///   final nama = BidanReferensiViewModel.namaObatDari(5);
class BidanReferensiViewModel extends BaseViewModel {
  final BidanReferensiService _service = BidanReferensiService();

  List<ObatModel> _obat = [];

  /// Daftar obat untuk dropdown.
  List<ObatModel> get obat => _obat;

  // ---------------------------------------------------------------------------
  // CACHE NAMA OBAT (dipakai bersama oleh semua halaman Resep)
  // ---------------------------------------------------------------------------
  // ResepObatModel hanya menyimpan obatId, jadi nama obat dicari dari sini.
  // Static agar tetap ada saat pindah halaman.
  static final Map<int, String> _namaObat = {};

  /// Nama obat berdasarkan id. Bila belum dimuat: "Obat #id".
  static String namaObatDari(int obatId) {
    return _namaObat[obatId] ?? 'Obat #$obatId';
  }

  /// Mengambil daftar obat dari server. true = berhasil.
  Future<bool> muatObat() {
    return jalankan(() async {
      final List<ObatModel> hasil = await _service.obat();
      _obat = hasil;

      _namaObat.clear();
      for (final o in hasil) {
        _namaObat[o.id] = o.namaObat;
      }
    });
  }
}