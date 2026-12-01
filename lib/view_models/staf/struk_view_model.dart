import '../../services/staf/struk_service.dart';
import '../base_view_model.dart';

/// View model halaman Struk (staf): views/staf/struk/index.dart.
///
/// Halaman ini hanya-baca (tanpa tambah / ubah / hapus), jadi hanya memakai
/// jalankan() dari BaseViewModel (sedangMemuat, adaError, pesanError).
///
/// Contoh di view:
///   final vm = StrukViewModel();
///   vm.muat('12');
///   if (vm.sedangMemuat) ...
///   vm.struk?.transaksi   // TransaksiModel
///   vm.struk?.detail      // List<DetailTransaksiModel>
class StrukViewModel extends BaseViewModel {
  final StrukService _service = StrukService();

  /// Hasil terakhir. Null bila belum dimuat atau gagal.
  StrukResult? struk;

  /// ID transaksi yang sedang / terakhir dimuat (untuk muatUlang).
  String? _transaksiId;

  /// Memuat struk satu transaksi (GET /staf/struk?transaksi_id=).
  Future<bool> muat(String transaksiId) {
    _transaksiId = transaksiId;
    struk = null; // hindari menampilkan struk transaksi sebelumnya

    return jalankan(() async {
      struk = await _service.ambil(transaksiId);
    });
  }

  /// Mengulang pemuatan (tombol "Coba Lagi").
  Future<bool> muatUlang() {
    final String? id = _transaksiId;
    if (id == null || id.isEmpty) {
      return Future.value(false);
    }
    return muat(id);
  }
}