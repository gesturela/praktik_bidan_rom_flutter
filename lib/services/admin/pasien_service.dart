import '../../models/pasien_model.dart';
import '../api_client.dart';
import '../api_exception.dart';

/// Service data pasien untuk peran Admin (CRUD penuh).
///
/// Endpoint (lihat routes/api.php, prefix /admin, middleware role.filter:admin):
///   GET    /admin/pasien?page=&per_page=&cari=   daftar berhalaman
///   POST   /admin/pasien                         tambah   (422 validasi)
///   GET    /admin/pasien/{id}                    detail   (404 tidak ada)
///   PUT    /admin/pasien/{id}                    ubah     (422 / 404)
///   DELETE /admin/pasien/{id}                    hapus    (409 bila sudah punya
///                                                 kehamilan / kunjungan)
///
/// Semua method melempar [ApiException] bila gagal (sudah diubah dari
/// DioException oleh ApiClient), sehingga ViewModel cukup menangkap satu jenis error.
///
/// Kunci data tambah / ubah (sesuai kolom tabel `pasien`):
///   nama, tanggal_lahir (yyyy-MM-dd), alamat, no_hp_pribadi,
///   nama_kontak_darurat, hubungan_kontak_darurat, no_hp_kontak_darurat
class PasienService {
  final ApiClient _api = ApiClient();

  static const String _dasar = '/admin/pasien';

  /// Nama parameter query untuk pencarian. Sesuaikan dengan PasienController
  /// di Laravel bila berbeda (mis. 'search' atau 'q').
  static const String _kunciCari = 'cari';

  /// Daftar pasien berhalaman. [cari] mencari nama, alamat, atau No. HP
  /// (diproses server).
  Future<ApiPage<PasienModel>> ambilSemua({
    int halaman = 1,
    int perHalaman = 10,
    String? cari,
  }) {
    final Map<String, dynamic> query = {
      'page': halaman,
      'per_page': perHalaman,
    };
    if (cari != null && cari.trim().isNotEmpty) {
      query[_kunciCari] = cari.trim();
    }

    return _api.getPage<PasienModel>(
      _dasar,
      PasienModel.fromJson,
      query: query,
    );
  }

  /// Satu pasien berdasarkan id.
  Future<PasienModel> ambilSatu(String id) async {
    final dynamic json = await _api.get('$_dasar/${Uri.encodeComponent(id)}');
    return _keModel(json);
  }

  /// Registrasi pasien baru. Mengembalikan data yang tersimpan.
  Future<PasienModel> tambah(Map<String, dynamic> data) async {
    final dynamic json = await _api.post(_dasar, data: data);
    return _keModel(json);
  }

  /// Ubah data pasien. Mengembalikan data terbaru.
  Future<PasienModel> ubah(String id, Map<String, dynamic> data) async {
    final dynamic json =
        await _api.put('$_dasar/${Uri.encodeComponent(id)}', data: data);
    return _keModel(json);
  }

  /// Hapus pasien. Server menjawab 409 bila pasien masih dipakai.
  Future<void> hapus(int id) async {
    await _api.delete('$_dasar/$id');
  }

  /// Membuka pembungkus {"data": {...}} lalu mengubahnya menjadi model.
  PasienModel _keModel(dynamic json) {
    final dynamic isi = ApiClient.ambilData(json);
    if (isi is! Map) {
      throw const ApiException(
        pesan: 'Respons data pasien dari server tidak sesuai. Hubungi administrator.',
      );
    }
    return PasienModel.fromJson(Map<String, dynamic>.from(isi));
  }
}