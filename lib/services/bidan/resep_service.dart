import '../../models/resep_obat_model.dart';
import '../api_client.dart';
import '../api_exception.dart';

/// Service Resep Obat untuk peran Bidan.
///
/// Endpoint (lihat routes/api.php, prefix /api/bidan, role bidan):
///   GET    /bidan/resep?pemeriksaan_id=&page=&search=     daftar berhalaman
///   POST   /bidan/resep                                   tambah
///          body: pemeriksaan_id, obat_id, dosis, jumlah, harga_satuan
///   GET    /bidan/resep/detail?pemeriksaan_id=&obat_id=   satu resep
///   PUT    /bidan/resep/detail?pemeriksaan_id=&obat_id=   ubah
///          body: dosis, jumlah, harga_satuan
///   DELETE /bidan/resep/detail?pemeriksaan_id=&obat_id=   hapus
///
/// Tabel resep_obat memakai key gabungan (pemeriksaan_id, obat_id), dan parent
/// TIDAK ada di URL: dikirim lewat query (GET/DELETE) atau body (POST/PUT).
///
/// Semua method melempar [ApiException] bila gagal:
///   404 resep tidak ada, 409 konflik, 422 validasi gagal.
class BidanResepService {
  final ApiClient _api = ApiClient();

  static const String _dasar = '/bidan/resep';
  static const String _detail = '/bidan/resep/detail';

  /// Daftar resep berhalaman.
  /// [pemeriksaanId] : hanya resep milik pemeriksaan ini (boleh kosong).
  /// [cari]          : kata kunci (boleh kosong).
  Future<ApiPage<ResepObatModel>> ambilSemua({
    String? pemeriksaanId,
    int halaman = 1,
    String? cari,
  }) {
    final Map<String, dynamic> query = {'page': halaman};

    if (pemeriksaanId != null && pemeriksaanId.isNotEmpty) {
      query['pemeriksaan_id'] = pemeriksaanId;
    }
    if (cari != null && cari.trim().isNotEmpty) {
      query['search'] = cari.trim();
    }

    return _api.getPage<ResepObatModel>(
      _dasar,
      ResepObatModel.fromJson,
      query: query,
    );
  }

  /// Satu resep berdasarkan key gabungan.
  Future<ResepObatModel> ambilSatu(String pemeriksaanId, String obatId) async {
    final dynamic json = await _api.get(
      _detail,
      query: {'pemeriksaan_id': pemeriksaanId, 'obat_id': obatId},
    );
    return _keModel(json);
  }

  /// Tambah resep. [data]: pemeriksaan_id, obat_id, dosis, jumlah, harga_satuan.
  Future<ResepObatModel> tambah(Map<String, dynamic> data) async {
    final dynamic json = await _api.post(_dasar, data: data);
    return _keModel(json);
  }

  /// Ubah resep. [data]: dosis, jumlah, harga_satuan.
  /// Key gabungan (pemeriksaan_id, obat_id) tidak boleh diubah, jadi hanya
  /// dikirim lewat query.
  Future<ResepObatModel> ubah(
    String pemeriksaanId,
    String obatId,
    Map<String, dynamic> data,
  ) async {
    final dynamic json = await _api.put(
      '$_detail?pemeriksaan_id=${Uri.encodeQueryComponent(pemeriksaanId)}'
      '&obat_id=${Uri.encodeQueryComponent(obatId)}',
      data: data,
    );
    return _keModel(json);
  }

  /// Hapus resep.
  Future<void> hapus(String pemeriksaanId, String obatId) async {
    await _api.delete(
      '$_detail?pemeriksaan_id=${Uri.encodeQueryComponent(pemeriksaanId)}'
      '&obat_id=${Uri.encodeQueryComponent(obatId)}',
    );
  }

  // ---------------------------------------------------------------------------
  // FUNGSI BANTU
  // ---------------------------------------------------------------------------

  /// Mengubah respons API ({"data": {...}} atau langsung {...}) menjadi model.
  ResepObatModel _keModel(dynamic json) {
    final dynamic isi = ApiClient.ambilData(json);
    if (isi is! Map) {
      throw const ApiException(
        pesan: 'Respons resep dari server tidak sesuai. Hubungi administrator.',
      );
    }
    return ResepObatModel.fromJson(Map<String, dynamic>.from(isi));
  }
}