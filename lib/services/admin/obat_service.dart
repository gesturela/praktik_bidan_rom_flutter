import '../../models/obat_model.dart';
import '../api_client.dart';
import '../api_exception.dart';

/// Service Obat untuk peran Admin.
///
/// Endpoint (lihat routes/api.php, grup admin):
///   GET    /admin/obat           daftar obat
///   POST   /admin/obat           tambah          (422 validasi)
///   GET    /admin/obat/{id}      detail          (404 tidak ada)
///   PUT    /admin/obat/{id}      ubah            (404, 422)
///   DELETE /admin/obat/{id}      hapus           (409 jika sudah dipakai)
///   GET    /admin/obat-stok      daftar obat + stok (hanya baca)
///
/// Semua method melempar [ApiException] bila gagal (diurus ApiClient).
///
/// Kebutuhan ObatModel:
///   - factory ObatModel.fromJson(Map<String, dynamic>)
///   - field: id, namaObat, hargaJual, dan `stok` (hanya terisi dari /obat-stok)
class ObatService {
  final ApiClient _api = ApiClient();

  /// Jumlah data yang diminta per request ke server. Bila server mengabaikan
  /// parameter ini, [_ambilSemua] tetap benar karena menelusuri semua halaman.
  static const int _perHalamanServer = 100;

  /// Pengaman agar perulangan tidak berjalan tanpa henti bila respons aneh.
  static const int _maksHalaman = 50;

  // ---------------------------------------------------------------------------
  // BACA
  // ---------------------------------------------------------------------------

  /// Seluruh obat (semua halaman digabung). Dipakai halaman daftar obat.
  Future<List<ObatModel>> ambilSemua() {
    return _ambilSemua('/admin/obat');
  }

  /// Seluruh obat beserta stoknya. Dipakai halaman stok obat.
  Future<List<ObatModel>> ambilStok() {
    return _ambilSemua('/admin/obat-stok');
  }

  /// Satu obat berdasarkan id.
  Future<ObatModel> ambilDetail(String id) async {
    final dynamic json = await _api.get('/admin/obat/${Uri.encodeComponent(id)}');
    return _bacaModel(json);
  }

  // ---------------------------------------------------------------------------
  // TULIS
  // ---------------------------------------------------------------------------

  /// Menambah obat. [data]: { 'nama_obat': String, 'harga_jual': int }
  Future<ObatModel> tambah(Map<String, dynamic> data) async {
    final dynamic json = await _api.post('/admin/obat', data: data);
    return _bacaModel(json);
  }

  /// Mengubah obat. [data]: { 'nama_obat': String, 'harga_jual': int }
  Future<ObatModel> ubah(String id, Map<String, dynamic> data) async {
    final dynamic json = await _api.put(
      '/admin/obat/${Uri.encodeComponent(id)}',
      data: data,
    );
    return _bacaModel(json);
  }

  /// Menghapus obat. Server menjawab 409 bila obat sudah dipakai
  /// (resep / pembelian / transaksi) -> ApiException.konflik.
  Future<void> hapus(String id) async {
    await _api.delete('/admin/obat/${Uri.encodeComponent(id)}');
  }

  // ---------------------------------------------------------------------------
  // FUNGSI BANTU
  // ---------------------------------------------------------------------------

  /// Mengambil semua halaman dari endpoint daftar, lalu menggabungkannya.
  /// Mendukung dua bentuk respons: berhalaman ({data, meta/current_page, ...})
  /// dan daftar biasa ([ ... ]).
  Future<List<ObatModel>> _ambilSemua(String path) async {
    final List<ObatModel> hasil = [];
    int halaman = 1;

    while (halaman <= _maksHalaman) {
      final dynamic json = await _api.get(
        path,
        query: {'page': halaman, 'per_page': _perHalamanServer},
      );

      // Daftar biasa tanpa pembungkus halaman.
      if (json is List) {
        for (final item in json) {
          hasil.add(ObatModel.fromJson(_keMap(item)));
        }
        break;
      }

      if (json is! Map) {
        throw const ApiException(
          pesan: 'Respons data obat dari server tidak sesuai. Hubungi administrator.',
        );
      }

      final ApiPage<ObatModel> page = ApiPage<ObatModel>.fromJson(
        Map<String, dynamic>.from(json),
        ObatModel.fromJson,
      );
      hasil.addAll(page.data);

      if (!page.adaHalamanBerikutnya) {
        break;
      }
      halaman++;
    }

    return hasil;
  }

  /// Membaca satu objek obat dari respons ({"data": {...}} atau langsung {...}).
  ObatModel _bacaModel(dynamic json) {
    final dynamic isi = ApiClient.ambilData(json);
    if (isi is! Map) {
      throw const ApiException(
        pesan: 'Respons data obat dari server tidak sesuai. Hubungi administrator.',
      );
    }
    return ObatModel.fromJson(Map<String, dynamic>.from(isi));
  }

  /// Mengubah dynamic menjadi Map<String, dynamic>.
  Map<String, dynamic> _keMap(dynamic nilai) {
    if (nilai is Map) {
      return Map<String, dynamic>.from(nilai);
    }
    return <String, dynamic>{};
  }
}