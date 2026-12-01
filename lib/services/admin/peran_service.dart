import '../../models/peran_model.dart';
import '../api_client.dart';

/// Service CRUD Peran (khusus Admin).
///
/// Endpoint (lihat routes/api.php -> Route::apiResource('peran', ...)):
///   GET    /admin/peran          daftar berhalaman (?page=&search=)
///   POST   /admin/peran          tambah
///   GET    /admin/peran/{id}     detail
///   PUT    /admin/peran/{id}     ubah
///   DELETE /admin/peran/{id}     hapus
///
/// Semua method melempar [ApiException] bila gagal (sudah ditangani ApiClient):
///   403  peran bawaan (admin/bidan/staf/owner) tidak boleh dihapus / diganti nama
///   409  peran masih dipakai pengguna -> tidak bisa dihapus
///   422  input tidak lolos validasi (lihat ApiException.kesalahanUntuk)
class PeranService {
  final ApiClient _api = ApiClient();

  static const String _path = '/admin/peran';

  /// Nama parameter pencarian di API. Ubah di sini bila PeranController
  /// memakai nama lain (mis. 'cari' atau 'q').
  static const String _paramCari = 'search';

  /// Daftar peran berhalaman.
  Future<ApiPage<PeranModel>> ambilSemua({int halaman = 1, String? cari}) {
    final Map<String, dynamic> query = {'page': halaman};
    if (cari != null && cari.trim().isNotEmpty) {
      query[_paramCari] = cari.trim();
    }
    return _api.getPage<PeranModel>(_path, PeranModel.fromJson, query: query);
  }

  /// Satu peran berdasarkan id.
  Future<PeranModel> ambil(String id) async {
    final dynamic json = await _api.get('$_path/${Uri.encodeComponent(id)}');
    final dynamic isi = ApiClient.ambilData(json);
    return PeranModel.fromJson(Map<String, dynamic>.from(isi as Map));
  }

  /// Tambah peran baru. [data]: {'nama_peran': ..., 'keterangan': ...}
  Future<void> tambah(Map<String, dynamic> data) async {
    await _api.post(_path, data: data);
  }

  /// Ubah peran. [data]: {'nama_peran': ..., 'keterangan': ...}
  Future<void> ubah(String id, Map<String, dynamic> data) async {
    await _api.put('$_path/${Uri.encodeComponent(id)}', data: data);
  }

  /// Hapus peran.
  Future<void> hapus(int id) async {
    await _api.delete('$_path/$id');
  }
}