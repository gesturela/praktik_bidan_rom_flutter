import '../../models/obat_model.dart';
import '../../models/penyesuaian_stok_model.dart';
import '../api_client.dart';
import '../api_exception.dart';

/// Service Penyesuaian Stok untuk peran STAF.
///
/// Endpoint (lihat routes/api.php, grup role.filter:staf, prefix /staf):
///   GET   /staf/penyesuaian-stok          daftar berhalaman  (?page=&search=)
///   GET   /staf/penyesuaian-stok/{id}     detail
///   POST  /staf/penyesuaian-stok          tambah  {obat_id, jumlah, alasan}
///   GET   /staf/referensi/obat            daftar obat untuk dropdown form
///
/// Tidak ada update / delete: penyesuaian stok adalah log audit.
///
/// Hanya memakai model yang sudah ada (PenyesuaianStokModel, ObatModel).
/// Semua error dilempar sebagai [ApiException] oleh ApiClient.
class StafPenyesuaianStokService {
  final ApiClient _api = ApiClient();

  static const String _alamat = '/staf/penyesuaian-stok';
  static const String _alamatReferensiObat = '/staf/referensi/obat';

  // ---------------------------------------------------------------------------
  // DAFTAR
  // ---------------------------------------------------------------------------

  /// Mengambil satu halaman penyesuaian stok.
  /// [cari] dikirim sebagai query `search` (kosong = tanpa pencarian).
  Future<ApiPage<PenyesuaianStokModel>> ambilSemua({
    int halaman = 1,
    String? cari,
  }) {
    final Map<String, dynamic> query = {'page': halaman};
    if (cari != null && cari.trim().isNotEmpty) {
      query['search'] = cari.trim();
    }

    return _api.getPage<PenyesuaianStokModel>(
      _alamat,
      PenyesuaianStokModel.fromJson,
      query: query,
    );
  }

  // ---------------------------------------------------------------------------
  // DETAIL
  // ---------------------------------------------------------------------------

  /// Mengambil satu penyesuaian stok. Melempar ApiException 404 bila tidak ada.
  Future<PenyesuaianStokModel> ambilSatu(String id) async {
    final dynamic json = await _api.get('$_alamat/${Uri.encodeComponent(id)}');
    final dynamic isi = ApiClient.ambilData(json);

    if (isi is! Map) {
      throw const ApiException(
        pesan: 'Respons dari server tidak sesuai. Hubungi administrator.',
      );
    }
    return PenyesuaianStokModel.fromJson(Map<String, dynamic>.from(isi));
  }

  // ---------------------------------------------------------------------------
  // TAMBAH
  // ---------------------------------------------------------------------------

  /// Menyimpan penyesuaian baru.
  /// [data] berisi: obat_id (int), jumlah (int bertanda), alasan (String).
  /// dicatat_oleh dan waktu diisi server.
  /// Melempar ApiException 422 bila validasi gagal (lihat kesalahanField).
  Future<void> tambah(Map<String, dynamic> data) async {
    await _api.post(_alamat, data: data);
  }

  // ---------------------------------------------------------------------------
  // REFERENSI
  // ---------------------------------------------------------------------------

  /// Daftar obat untuk dropdown (tanpa paginasi).
  Future<List<ObatModel>> ambilObat() async {
    final dynamic json = await _api.get(_alamatReferensiObat);
    final dynamic isi = ApiClient.ambilData(json);

    final List<ObatModel> hasil = [];
    if (isi is List) {
      for (final item in isi) {
        if (item is Map) {
          hasil.add(ObatModel.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }
    return hasil;
  }
}