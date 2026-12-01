import '../../models/jenis_imunisasi_model.dart';
import '../api_client.dart';

/// Akses API CRUD Jenis Imunisasi (peran Admin).
///
/// Endpoint (routes/api.php, prefix 'admin'):
///   GET    /admin/jenis-imunisasi          daftar berhalaman (paginate Laravel)
///   POST   /admin/jenis-imunisasi          tambah
///   GET    /admin/jenis-imunisasi/{id}     detail
///   PUT    /admin/jenis-imunisasi/{id}     ubah
///   DELETE /admin/jenis-imunisasi/{id}     hapus (409 bila sudah dipakai)
///
/// Semua method melempar [ApiException] bila gagal (diurus ApiClient).
class JenisImunisasiService {
  final ApiClient _api = ApiClient();

  static const String _alamat = '/admin/jenis-imunisasi';

  /// Nama parameter pencarian di query string. SESUAIKAN dengan
  /// JenisImunisasiController::index di backend.
  static const String _kunciCari = 'search';

  /// Daftar berhalaman. [cari] kosong/null = tanpa filter.
  Future<ApiPage<JenisImunisasiModel>> ambilSemua({
    int halaman = 1,
    String? cari,
  }) {
    final Map<String, dynamic> query = {'page': halaman};
    if (cari != null && cari.trim().isNotEmpty) {
      query[_kunciCari] = cari.trim();
    }
    return _api.getPage<JenisImunisasiModel>(
      _alamat,
      JenisImunisasiModel.fromJson,
      query: query,
    );
  }

  /// Satu data berdasarkan id.
  Future<JenisImunisasiModel> ambil(int id) async {
    final dynamic json = await _api.get('$_alamat/$id');
    return _keModel(json);
  }

  /// Tambah data. [data] = {'nama_imunisasi': String, 'harga': int}
  Future<JenisImunisasiModel> tambah(Map<String, dynamic> data) async {
    final dynamic json = await _api.post(_alamat, data: data);
    return _keModel(json);
  }

  /// Ubah data.
  Future<JenisImunisasiModel> ubah(int id, Map<String, dynamic> data) async {
    final dynamic json = await _api.put('$_alamat/$id', data: data);
    return _keModel(json);
  }

  /// Hapus data. Melempar ApiException (konflik == true) bila masih dipakai.
  Future<void> hapus(int id) async {
    await _api.delete('$_alamat/$id');
  }

  /// Membuka pembungkus {"data": {...}} lalu mengubahnya menjadi model.
  JenisImunisasiModel _keModel(dynamic json) {
    final dynamic isi = ApiClient.ambilData(json);
    return JenisImunisasiModel.fromJson(Map<String, dynamic>.from(isi as Map));
  }
}