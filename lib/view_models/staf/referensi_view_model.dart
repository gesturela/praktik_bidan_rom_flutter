import '../../models/obat_model.dart';
import '../../models/supplier_model.dart';
import '../../services/staf/referensi_service.dart';
import '../base_view_model.dart';

// =============================================================================
// VIEW MODEL: REFERENSI DROPDOWN (PERAN STAF)
// =============================================================================
//
// Dipakai oleh views/staf/pembelian_obat/{create,edit}.dart untuk mengisi
// dropdown supplier dan obat.
//
//   daftarSupplier : List<SupplierModel>
//   daftarObat     : List<ObatModel>
//   muatSupplier() / muatObat()
//
// Hanya memakai SupplierModel dan ObatModel yang sudah ada.

class ReferensiViewModel extends BaseViewModel {
  final ReferensiService _service = ReferensiService();

  List<SupplierModel> _daftarSupplier = [];
  List<ObatModel> _daftarObat = [];

  List<SupplierModel> get daftarSupplier => _daftarSupplier;
  List<ObatModel> get daftarObat => _daftarObat;

  /// Memuat daftar supplier. Gagal -> [pesanError] terisi, daftar lama tetap.
  Future<void> muatSupplier() async {
    await jalankan(() async {
      _daftarSupplier = await _service.ambilSupplier();
    });
  }

  /// Memuat daftar obat. Gagal -> [pesanError] terisi, daftar lama tetap.
  Future<void> muatObat() async {
    await jalankan(() async {
      _daftarObat = await _service.ambilObat();
    });
  }
}