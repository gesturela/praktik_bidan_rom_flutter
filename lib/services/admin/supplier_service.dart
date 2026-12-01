import '../../models/supplier_model.dart';
import '../api_client.dart';

/// Service CRUD supplier untuk peran Admin.
///
/// Endpoint (lihat routes/api.php, `Route::apiResource('supplier', ...)`
/// di dalam grup `admin`):
///   GET    /admin/supplier          daftar berhalaman (+ pencarian)
///   GET    /admin/supplier/{id}     detail
///   POST   /admin/supplier          tambah
///   PUT    /admin/supplier/{id}     ubah
///   DELETE /admin/supplier/{id}     hapus (409 bila sudah dipakai pembelian obat)
///
/// Semua method melempar [ApiException] bila gagal (sudah dikonversi oleh
/// ApiClient), sehingga view model cukup menangkap satu jenis error.
///
/// Data yang dikirim (tabel `supplier`):
///   { "nama_supplier": String (maks 150), "no_hp": String? (maks 20), "alamat": String? }
class SupplierService {
  final ApiClient _api = ApiClient();

  static const String _dasar = '/admin/supplier';

  /// Nama parameter pencarian di API.
  /// Sesuaikan bila SupplierController membacanya dengan nama lain (mis. 'cari').
  static const String _paramCari = 'search';

  /// Daftar supplier berhalaman. [cari] mencocokkan nama, no. HP, atau alamat
  /// (sesuai implementasi controller).
  Future<ApiPage<SupplierModel>> ambilSemua({
    int halaman = 1,
    String? cari,
  }) {
    final Map<String, dynamic> query = {'page': halaman};
    if (cari != null && cari.trim().isNotEmpty) {
      query[_paramCari] = cari.trim();
    }
    return _api.getPage<SupplierModel>(
      _dasar,
      SupplierModel.fromJson,
      query: query,
    );
  }

  /// Detail satu supplier. Respons berbentuk {"data": {...}}.
  Future<SupplierModel> ambil(int id) async {
    final dynamic json = await _api.get('$_dasar/$id');
    final dynamic isi = ApiClient.ambilData(json);
    return SupplierModel.fromJson(Map<String, dynamic>.from(isi as Map));
  }

  /// Tambah supplier baru. Mengembalikan data yang tersimpan.
  Future<SupplierModel> tambah(Map<String, dynamic> data) async {
    final dynamic json = await _api.post(_dasar, data: data);
    final dynamic isi = ApiClient.ambilData(json);
    return SupplierModel.fromJson(Map<String, dynamic>.from(isi as Map));
  }

  /// Ubah supplier. Mengembalikan data terbaru.
  Future<SupplierModel> ubah(int id, Map<String, dynamic> data) async {
    final dynamic json = await _api.put('$_dasar/$id', data: data);
    final dynamic isi = ApiClient.ambilData(json);
    return SupplierModel.fromJson(Map<String, dynamic>.from(isi as Map));
  }

  /// Hapus supplier. 409 bila sudah dipakai pada pembelian obat.
  Future<void> hapus(int id) async {
    await _api.delete('$_dasar/$id');
  }
}