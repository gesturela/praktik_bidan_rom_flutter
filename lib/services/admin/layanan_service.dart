import '../../models/layanan_model.dart';
import '../api_client.dart';
import '../api_exception.dart';

/// Service layanan (peran Admin). Hanya berurusan dengan API:
/// kirim request -> terima JSON -> ubah menjadi [LayananModel].
/// Tidak menyimpan state (itu tugas LayananViewModel).
///
/// Endpoint (lihat routes/api.php):
///   GET    /admin/layanan               daftar berhalaman (?page=&search=)
///   POST   /admin/layanan               tambah
///   GET    /admin/layanan/{id}          detail
///   PUT    /admin/layanan/{id}          ubah
///   DELETE /admin/layanan/{id}          hapus (409 bila sudah dipakai kunjungan)
///   PATCH  /admin/layanan/{id}/aktif    aktif / nonaktif
///
/// Semua method melempar [ApiException] bila gagal (diatur oleh ApiClient).
class LayananService {
  final ApiClient _api = ApiClient();

  static const String _dasar = '/admin/layanan';

  /// Daftar layanan satu halaman.
  /// [cari] dikirim sebagai query `search` (kosong = tanpa pencarian).
  Future<ApiPage<LayananModel>> ambilSemua({
    int halaman = 1,
    String? cari,
  }) {
    final Map<String, dynamic> query = {'page': halaman};
    if (cari != null && cari.trim().isNotEmpty) {
      query['search'] = cari.trim();
    }

    return _api.getPage<LayananModel>(
      _dasar,
      LayananModel.fromJson,
      query: query,
    );
  }

  /// Satu layanan berdasarkan id.
  Future<LayananModel> ambil(int id) async {
    final dynamic json = await _api.get('$_dasar/$id');
    final dynamic isi = ApiClient.ambilData(json);

    if (isi is! Map) {
      throw const ApiException(
        pesan: 'Respons dari server tidak sesuai. Hubungi administrator.',
      );
    }
    return LayananModel.fromJson(Map<String, dynamic>.from(isi));
  }

  /// Tambah layanan. [data]: {nama_layanan, tarif, aktif}.
  Future<void> tambah(Map<String, dynamic> data) async {
    await _api.post(_dasar, data: data);
  }

  /// Ubah layanan. [data]: {nama_layanan, tarif, aktif}.
  Future<void> ubah(int id, Map<String, dynamic> data) async {
    await _api.put('$_dasar/$id', data: data);
  }

  /// Aktifkan / nonaktifkan layanan.
  Future<void> setAktif(int id, bool aktif) async {
    await _api.patch('$_dasar/$id/aktif', data: {'aktif': aktif});
  }

  /// Hapus layanan. Server menjawab 409 bila layanan sudah dipakai.
  Future<void> hapus(int id) async {
    await _api.delete('$_dasar/$id');
  }
}