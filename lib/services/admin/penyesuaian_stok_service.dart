import '../../models/penyesuaian_stok_model.dart';
import '../api_client.dart';

/// Service Penyesuaian Stok untuk peran ADMIN (read-only).
///
/// Endpoint (routes/api.php, grup admin):
///   GET /admin/penyesuaian-stok         -> index (berhalaman)
///   GET /admin/penyesuaian-stok/{id}    -> show
///
/// Admin hanya mengawasi: log audit stok tidak punya store/update/destroy
/// di sisi admin, jadi service ini sengaja tanpa method tulis.
///
/// Error yang dilempar selalu [ApiException] (ditangani BaseViewModel).
class PenyesuaianStokService {
  final ApiClient _api = ApiClient();

  static const String _path = '/admin/penyesuaian-stok';

  /// Daftar berhalaman.
  ///   [halaman] : nomor halaman (mulai 1)
  ///   [cari]    : kata kunci (nama obat / alasan) - diproses server
  ///   [obatId]  : filter satu obat (opsional)
  Future<ApiPage<PenyesuaianStokModel>> ambilSemua({
    int halaman = 1,
    String? cari,
    String? obatId,
  }) {
    final Map<String, dynamic> query = {'page': halaman};

    if (cari != null && cari.trim().isNotEmpty) {
      query['search'] = cari.trim();
    }
    if (obatId != null && obatId.isNotEmpty) {
      query['obat_id'] = obatId;
    }

    return _api.getPage<PenyesuaianStokModel>(
      _path,
      PenyesuaianStokModel.fromJson,
      query: query,
    );
  }

  /// Satu data berdasarkan id. Server membalas 404 bila tidak ada.
  Future<PenyesuaianStokModel> ambilSatu(String id) async {
    final dynamic json = await _api.get('$_path/${Uri.encodeComponent(id)}');
    final dynamic isi = ApiClient.ambilData(json);

    return PenyesuaianStokModel.fromJson(
      Map<String, dynamic>.from(isi as Map),
    );
  }
}