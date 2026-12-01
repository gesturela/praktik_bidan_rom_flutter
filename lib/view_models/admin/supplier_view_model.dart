import '../../models/supplier_model.dart';
import '../../services/admin/supplier_service.dart';
import '../base_view_model.dart';

/// View model supplier (Admin). Dipakai bersama oleh index, create, edit, show.
///
/// Status & error (sedangMemuat, sedangMenyimpan, adaError, error, pesanError,
/// kesalahanUntuk, bersihkanError) diwarisi dari [BaseViewModel].
///
///   index  : muat(), hapus()
///   show   : muatDetail(), hapus()
///   create : simpan()
///   edit   : muatDetail(), ubah()
class SupplierViewModel extends BaseViewModel {
  final SupplierService _service = SupplierService();

  // ---------------------------------------------------------------------------
  // STATE DAFTAR (halaman index)
  // ---------------------------------------------------------------------------

  List<SupplierModel> daftar = [];
  int halamanSekarang = 1;
  int halamanTerakhir = 1;
  int total = 0;

  // ---------------------------------------------------------------------------
  // STATE DETAIL (halaman show & edit)
  // ---------------------------------------------------------------------------

  SupplierModel? detail;

  // ---------------------------------------------------------------------------
  // MEMUAT DATA
  // ---------------------------------------------------------------------------

  /// Memuat satu halaman daftar supplier. [cari] opsional.
  /// true = berhasil. Bila gagal, data lama dipertahankan dan error tersimpan.
  Future<bool> muat({int halaman = 1, String? cari}) {
    return jalankan(() async {
      final hasil = await _service.ambilSemua(halaman: halaman, cari: cari);
      daftar = hasil.data;
      halamanSekarang = hasil.halamanSekarang;
      halamanTerakhir = hasil.halamanTerakhir;
      total = hasil.total;
    });
  }

  /// Memuat satu supplier ke [detail]. Gagal 404 -> error.tidakDitemukan.
  Future<bool> muatDetail(int id) {
    return jalankan(() async {
      detail = await _service.ambil(id);
    });
  }

  // ---------------------------------------------------------------------------
  // MENGIRIM DATA
  // ---------------------------------------------------------------------------

  /// Tambah supplier. Gagal validasi (422) -> kesalahanUntuk('nama_supplier') dst.
  Future<bool> simpan(Map<String, dynamic> data) {
    return kirim(() async {
      await _service.tambah(data);
    });
  }

  /// Ubah supplier. [detail] diperbarui dengan data terbaru dari server.
  Future<bool> ubah(int id, Map<String, dynamic> data) {
    return kirim(() async {
      detail = await _service.ubah(id, data);
    });
  }

  /// Hapus supplier. Gagal 409 -> error.konflik (sudah dipakai pembelian obat).
  Future<bool> hapus(int id) {
    return kirim(() async {
      await _service.hapus(id);

      // Buang dari daftar lokal agar tampilan langsung konsisten.
      daftar = daftar.where((s) => s.id != id).toList();
      if (total > 0) {
        total = total - 1;
      }
      if (detail != null && detail!.id == id) {
        detail = null;
      }
    });
  }
}