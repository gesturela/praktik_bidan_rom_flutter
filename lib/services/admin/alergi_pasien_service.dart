import '../../models/alergi_pasien_model.dart';
import '../api_client.dart';
import '../api_exception.dart';

/// Service alergi pasien untuk peran Admin (CRUD penuh).
///
/// Alergi memakai kunci gabungan (pasien_id, nama_alergi) sehingga TIDAK ada
/// rute bersarang. Induknya dikirim lewat query / body (lihat routes/api.php):
///
///   GET    /admin/alergi?pasien_id=&cari=&page=&per_page=   daftar berhalaman
///   POST   /admin/alergi                                    tambah (body: pasien_id, nama_alergi, keterangan)
///   GET    /admin/alergi/detail?pasien_id=&nama_alergi=     detail   (404 tidak ada)
///   PUT    /admin/alergi/detail?pasien_id=&nama_alergi=     ubah     (body: keterangan)
///   DELETE /admin/alergi/detail?pasien_id=&nama_alergi=     hapus
///
/// Semua method melempar [ApiException] bila gagal (422 validasi, 404 tidak ada,
/// 409 alergi ganda), sehingga ViewModel cukup menangkap satu jenis error.
class AlergiPasienService {
  final ApiClient _api = ApiClient();

  static const String _dasar = '/admin/alergi';
  static const String _detail = '/admin/alergi/detail';

  /// Nama parameter query untuk pencarian. Sesuaikan dengan
  /// AlergiPasienController di Laravel bila berbeda.
  static const String _kunciCari = 'cari';

  /// Cache nama pasien (id -> nama). Nama berasal dari join di server dan
  /// bukan kolom tabel alergi_pasien, jadi tidak disimpan di model. Diperbarui
  /// setiap kali data alergi diparse.
  static final Map<int, String> _namaPasien = {};

  /// Nama pasien untuk ditampilkan, atau null bila belum pernah dikirim server.
  static String? namaPasienDari(int pasienId) => _namaPasien[pasienId];

  /// Mengubah JSON menjadi model sambil mencatat `nama_pasien`.
  static AlergiPasienModel _parse(Map<String, dynamic> json) {
    final AlergiPasienModel model = AlergiPasienModel.fromJson(json);
    final String nama = (json['nama_pasien'] ?? '').toString().trim();
    if (nama.isNotEmpty) {
      _namaPasien[model.pasienId] = nama;
    }
    return model;
  }

  /// Daftar alergi berhalaman. [pasienId] membatasi pada satu pasien,
  /// [cari] mencari nama alergi / keterangan (diproses server).
  Future<ApiPage<AlergiPasienModel>> ambilSemua({
    int halaman = 1,
    int perHalaman = 10,
    String? cari,
    String? pasienId,
  }) {
    final Map<String, dynamic> query = {
      'page': halaman,
      'per_page': perHalaman,
    };
    if (cari != null && cari.trim().isNotEmpty) {
      query[_kunciCari] = cari.trim();
    }
    if (pasienId != null && pasienId.trim().isNotEmpty) {
      query['pasien_id'] = pasienId.trim();
    }

    return _api.getPage<AlergiPasienModel>(
      _dasar,
      _parse,
      query: query,
    );
  }

  /// Satu alergi berdasarkan kunci gabungan.
  Future<AlergiPasienModel> ambilSatu(String pasienId, String namaAlergi) async {
    final dynamic json = await _api.get(
      _detail,
      query: {'pasien_id': pasienId, 'nama_alergi': namaAlergi},
    );
    return _keModel(json);
  }

  /// Tambah alergi. Kunci data: pasien_id, nama_alergi, keterangan.
  Future<AlergiPasienModel> tambah(Map<String, dynamic> data) async {
    final dynamic json = await _api.post(_dasar, data: data);
    return _keModel(json);
  }

  /// Ubah alergi (keterangan). Kunci gabungan dikirim lewat query.
  Future<AlergiPasienModel> ubah(
    String pasienId,
    String namaAlergi,
    Map<String, dynamic> data,
  ) async {
    final dynamic json = await _api.put(
      _urlDetail(pasienId, namaAlergi),
      data: data,
    );
    return _keModel(json);
  }

  /// Hapus alergi berdasarkan kunci gabungan.
  Future<void> hapus(String pasienId, String namaAlergi) async {
    await _api.delete(_urlDetail(pasienId, namaAlergi));
  }

  // ---------------------------------------------------------------------------
  // FUNGSI BANTU
  // ---------------------------------------------------------------------------

  /// ApiClient.put / delete belum menerima parameter query, jadi query
  /// ditempel ke path. Uri meng-encode spasi & karakter khusus pada nama alergi
  /// (mis. "Udang / seafood").
  String _urlDetail(String pasienId, String namaAlergi) {
    return Uri(
      path: _detail,
      queryParameters: {'pasien_id': pasienId, 'nama_alergi': namaAlergi},
    ).toString();
  }

  /// Membuka pembungkus {"data": {...}} lalu mengubahnya menjadi model.
  AlergiPasienModel _keModel(dynamic json) {
    final dynamic isi = ApiClient.ambilData(json);
    if (isi is! Map) {
      throw const ApiException(
        pesan: 'Respons data alergi dari server tidak sesuai. Hubungi administrator.',
      );
    }
    return _parse(Map<String, dynamic>.from(isi));
  }
}