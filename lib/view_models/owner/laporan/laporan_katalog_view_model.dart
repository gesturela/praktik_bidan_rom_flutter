import '../../../services/owner/laporan/laporan_service.dart';
import '../../base_view_model.dart';

/// View model katalog laporan owner (halaman views/owner/laporan/index.dart).
///
/// Memuat GET /owner/laporan lewat [LaporanService]. Data disimpan apa adanya
/// sebagai daftar Map (tidak ada model tabel yang cocok untuk katalog).
///
/// Pemakaian di view:
///   Consumer<LaporanKatalogViewModel>(
///     builder: (_, vm, __) {
///       // vm.grup, vm.sedangMemuat, vm.pesanError, vm.muat
///     },
///   )
class LaporanKatalogViewModel extends BaseViewModel {
  final LaporanService _service = LaporanService();

  List<Map<String, dynamic>> _grup = [];

  /// Daftar grup laporan (tidak bisa diubah dari luar).
  List<Map<String, dynamic>> get grup => List.unmodifiable(_grup);

  /// true bila sudah selesai memuat dan tidak ada grup sama sekali.
  bool get kosong => !sedangMemuat && !adaError && _grup.isEmpty;

  /// Memuat katalog. Aman dipanggil berulang (juga untuk "Coba Lagi").
  Future<void> muat() async {
    await jalankan(() async {
      _grup = await _service.ambilKatalog();
    });
  }

  /// Alias yang lebih jelas untuk tarik-untuk-segarkan.
  Future<void> muatUlang() => muat();
}