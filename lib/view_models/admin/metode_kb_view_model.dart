import '../../models/metode_kb_model.dart';
import '../../services/admin/metode_kb_service.dart';
import '../base_view_model.dart';

/// View model Metode KB (Admin). Dipakai oleh views/admin/metode_kb/*.
///
///   index.dart  -> muat(), hapus()
///   create.dart -> tambah()
///   edit.dart   -> muatDetail(), ubah()
///   show.dart   -> muatDetail(), hapus()
///
/// Status loading dan error berasal dari BaseViewModel:
///   sedangMemuat, sedangMenyimpan, pesanError, error, kesalahanUntuk('kolom').
class MetodeKbViewModel extends BaseViewModel {
  final MetodeKbService _service = MetodeKbService();

  // ---------------------------------------------------------------------------
  // DATA (dibaca oleh view)
  // ---------------------------------------------------------------------------

  /// Isi halaman daftar yang sedang tampil.
  List<MetodeKbModel> daftar = [];

  /// Data untuk halaman detail / ubah.
  MetodeKbModel? detail;

  // Info paginasi
  int halamanSekarang = 1;
  int halamanTerakhir = 1;
  int perHalaman = 0;
  int total = 0;

  /// Penanda permintaan terbaru. Jawaban permintaan lama (mis. pencarian yang
  /// diketik cepat) dibuang supaya tidak menimpa hasil yang lebih baru.
  int _nomorPermintaan = 0;

  // ---------------------------------------------------------------------------
  // MEMUAT
  // ---------------------------------------------------------------------------

  /// Memuat satu halaman daftar. true = berhasil.
  Future<bool> muat({int halaman = 1, String cari = ''}) {
    final int nomor = ++_nomorPermintaan;

    return jalankan(() async {
      final hasil = await _service.ambilSemua(halaman: halaman, cari: cari);

      if (nomor != _nomorPermintaan) {
        return; // sudah ada permintaan yang lebih baru
      }
      daftar = hasil.data;
      halamanSekarang = hasil.halamanSekarang;
      halamanTerakhir = hasil.halamanTerakhir;
      perHalaman = hasil.perHalaman;
      total = hasil.total;
    });
  }

  /// Memuat satu data untuk halaman detail / ubah. true = berhasil.
  Future<bool> muatDetail(String id) {
    // Data milik id lain dibuang agar halaman menampilkan skeleton, bukan data lama.
    if (detail != null && detail!.id.toString() != id) {
      detail = null;
    }

    return jalankan(() async {
      detail = await _service.ambil(id);
    });
  }

  // ---------------------------------------------------------------------------
  // MENGIRIM
  // ---------------------------------------------------------------------------

  /// Tambah data. [data]: {'nama_metode': String, 'harga': int}. true = berhasil.
  Future<bool> tambah(Map<String, dynamic> data) {
    return kirim(() async {
      await _service.tambah(data);
    });
  }

  /// Ubah data. [data]: {'nama_metode': String, 'harga': int}. true = berhasil.
  Future<bool> ubah(String id, Map<String, dynamic> data) {
    return kirim(() async {
      detail = await _service.ubah(id, data);
    });
  }

  /// Hapus data. false + pesanError bila ditolak (409: masih dipakai).
  Future<bool> hapus(int id) {
    return kirim(() async {
      await _service.hapus(id);

      // Sinkronkan data lokal; daftar dimuat ulang oleh view bila perlu.
      daftar = daftar.where((item) => item.id != id).toList();
      if (total > 0) {
        total = total - 1;
      }
      if (detail != null && detail!.id == id) {
        detail = null;
      }
    });
  }
}