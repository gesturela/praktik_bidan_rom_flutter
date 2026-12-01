import '../../models/obat_model.dart';
import '../../models/supplier_model.dart';
import '../api_client.dart';

// =============================================================================
// SERVICE: REFERENSI DROPDOWN (PERAN STAF)
// =============================================================================
//
// Endpoint (read-only, tanpa halaman; lihat routes/api.php, prefix /staf):
//   GET /staf/referensi/supplier   untuk form pembelian obat
//   GET /staf/referensi/obat       untuk form pembelian & penyesuaian stok
//
// MODEL
// Hanya memakai SupplierModel dan ObatModel yang sudah ada (tidak diubah,
// tidak ada model baru), dibuat lewat `fromJson` milik model masing-masing.
//
// Bentuk respons yang diterima: {"data": [ ... ]} atau langsung [ ... ].

class ReferensiService {
  final ApiClient _api = ApiClient();

  static const String _dasar = '/staf/referensi';

  /// Semua supplier untuk dropdown.
  Future<List<SupplierModel>> ambilSupplier() async {
    final dynamic json = await _api.get('$_dasar/supplier');
    final List<SupplierModel> hasil = [];
    for (final baris in _daftarMap(ApiClient.ambilData(json))) {
      hasil.add(SupplierModel.fromJson(baris));
    }
    return hasil;
  }

  /// Semua obat untuk dropdown.
  Future<List<ObatModel>> ambilObat() async {
    final dynamic json = await _api.get('$_dasar/obat');
    final List<ObatModel> hasil = [];
    for (final baris in _daftarMap(ApiClient.ambilData(json))) {
      hasil.add(ObatModel.fromJson(baris));
    }
    return hasil;
  }

  static List<Map<String, dynamic>> _daftarMap(dynamic nilai) {
    final List<Map<String, dynamic>> hasil = [];
    if (nilai is List) {
      for (final item in nilai) {
        if (item is Map) {
          hasil.add(Map<String, dynamic>.from(item));
        }
      }
    }
    return hasil;
  }
}