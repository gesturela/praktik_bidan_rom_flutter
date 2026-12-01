import '../../models/metode_kb_model.dart';
import '../api_client.dart';

/// Service CRUD Metode KB untuk peran Admin.
///
/// Endpoint (lihat routes/api.php, grup admin):
///   GET    /admin/metode-kb          daftar berhalaman (?page=&search=)
///   POST   /admin/metode-kb          tambah
///   GET    /admin/metode-kb/{id}     detail
///   PUT    /admin/metode-kb/{id}     ubah
///   DELETE /admin/metode-kb/{id}     hapus (409 bila masih dipakai)
///
/// Semua method melempar [ApiException] bila gagal (sudah diubah oleh ApiClient),
/// jadi view model cukup memakai jalankan() / kirim() dari BaseViewModel.
///
/// Syarat MetodeKbModel: ada factory `MetodeKbModel.fromJson(Map<String, dynamic>)`
/// dengan field id, namaMetode, harga.
class MetodeKbService {
  final ApiClient _api = ApiClient();

  static const String _dasar = '/admin/metode-kb';

  /// Daftar berhalaman. [cari] dikirim sebagai query `search`
  /// (ubah nama kuncinya di sini bila controller Laravel memakai nama lain).
  Future<ApiPage<MetodeKbModel>> ambilSemua({
    int halaman = 1,
    String cari = '',
  }) {
    final Map<String, dynamic> query = {'page': halaman};
    if (cari.trim().isNotEmpty) {
      query['search'] = cari.trim();
    }
    return _api.getPage<MetodeKbModel>(
      _dasar,
      MetodeKbModel.fromJson,
      query: query,
    );
  }

  /// Satu data berdasarkan id.
  Future<MetodeKbModel> ambil(String id) async {
    final dynamic json = await _api.get('$_dasar/${Uri.encodeComponent(id)}');
    return _keModel(json);
  }

  /// Tambah data. [data]: {'nama_metode': String, 'harga': int}
  Future<MetodeKbModel> tambah(Map<String, dynamic> data) async {
    final dynamic json = await _api.post(_dasar, data: data);
    return _keModel(json);
  }

  /// Ubah data. [data]: {'nama_metode': String, 'harga': int}
  Future<MetodeKbModel> ubah(String id, Map<String, dynamic> data) async {
    final dynamic json =
        await _api.put('$_dasar/${Uri.encodeComponent(id)}', data: data);
    return _keModel(json);
  }

  /// Hapus data. Server menjawab 409 bila metode sudah dipakai
  /// (transaksi / pelayanan KB).
  Future<void> hapus(int id) async {
    await _api.delete('$_dasar/$id');
  }

  /// Membuka pembungkus {"data": {...}} lalu mengubahnya menjadi model.
  MetodeKbModel _keModel(dynamic json) {
    final dynamic isi = ApiClient.ambilData(json);
    return MetodeKbModel.fromJson(Map<String, dynamic>.from(isi as Map));
  }
}