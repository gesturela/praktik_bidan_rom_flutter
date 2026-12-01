import '../api_client.dart';
import '../api_exception.dart';

/// Service tagihan (peran Staf). Read-only.
///
/// Endpoint (lihat routes/api.php, grup `staf`):
///   GET /staf/tagihan             -> daftar tagihan (berhalaman)   ?page=&cari=
///   GET /staf/tagihan/{kunjungan} -> satu tagihan (id = id kunjungan)
///
/// Tagihan = kunjungan yang menunggu pembayaran. Tidak ada tabel / model
/// `tagihan` di database; yang ada hanya `kunjungan`, `kunjungan_layanan`,
/// `transaksi` dan `detail_transaksi`. Server menggabungkannya menjadi satu
/// JSON per kunjungan (id, no_antrian, nama_pasien, tanggal, status, total,
/// transaksi_id, rincian[]). Karena itu service ini TIDAK membuat model baru
/// dan TIDAK mengubah model yang ada: isi JSON diteruskan apa adanya sebagai
/// Map, sesuai kontrak view (staf/tagihan/index.dart & show.dart).
///
/// Melempar [ApiException] bila gagal (401, 403, 404, 422, jaringan, dst.).
class TagihanService {
  final ApiClient _api = ApiClient();

  static const String _alamat = '/staf/tagihan';

  /// Daftar tagihan berhalaman.
  ///
  /// [halaman] : nomor halaman (mulai 1).
  /// [cari]    : nama pasien / no. antrian. Null atau kosong = tanpa filter.
  Future<ApiPage<Map<String, dynamic>>> ambilSemua({
    int halaman = 1,
    String? cari,
  }) {
    final Map<String, dynamic> query = {'page': halaman};

    if (cari != null && cari.trim().isNotEmpty) {
      query['cari'] = cari.trim();
    }

    return _api.getPage<Map<String, dynamic>>(
      _alamat,
      (Map<String, dynamic> item) => item,
      query: query,
    );
  }

  /// Satu tagihan. [id] adalah id kunjungan.
  Future<Map<String, dynamic>> ambilSatu(String id) async {
    final dynamic json = await _api.get('$_alamat/${Uri.encodeComponent(id)}');

    // Laravel API Resource: {"data": {...}}
    final dynamic isi = ApiClient.ambilData(json);

    if (isi is! Map) {
      throw const ApiException(
        pesan: 'Respons tagihan dari server tidak sesuai. Hubungi administrator.',
      );
    }
    return Map<String, dynamic>.from(isi);
  }
}