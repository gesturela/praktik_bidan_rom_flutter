import '../../api_client.dart';

/// Service laporan owner (katalog, ringkasan, ekspor).
///
/// Endpoint (lihat routes/api.php, prefix /owner):
///   GET /laporan            katalog laporan (6 grup)
///   GET /laporan/ringkasan  ringkasan angka utama  (?dari=&sampai=)
///   GET /laporan/ekspor     ?format=pdf|xlsx&jenis=keuangan|kunjungan|klinis|obat&dari=&sampai=
///
/// Katalog & ringkasan BUKAN representasi tabel database, jadi tidak ada
/// model di lib/models yang cocok. Hasilnya dikembalikan sebagai Map / List
/// biasa (bukan model baru). Semua error dilempar sebagai [ApiException]
/// oleh [ApiClient].
class LaporanService {
  final ApiClient _api = ApiClient();

  /// Katalog laporan: daftar grup, tiap grup berupa Map apa adanya dari API.
  ///
  /// Bentuk respons yang diterima:
  ///   {"data": [ {...grup}, ... ]}
  ///   {"data": {"grup": [ {...grup}, ... ]}}
  ///   [ {...grup}, ... ]
  Future<List<Map<String, dynamic>>> ambilKatalog() async {
    final dynamic json = await _api.get('/owner/laporan');
    dynamic isi = ApiClient.ambilData(json);

    // Bila "data" berupa objek, daftar grup ada di dalam kuncinya.
    if (isi is Map) {
      isi = isi['grup'] ?? isi['katalog'] ?? isi['groups'];
    }
    return _keDaftarMap(isi);
  }

  /// Ringkasan laporan (angka-angka utama) sebagai Map apa adanya.
  ///
  /// [dari], [sampai] : periode 'yyyy-MM-dd' (opsional; kosong = bawaan server).
  Future<Map<String, dynamic>> ambilRingkasan({
    String? dari,
    String? sampai,
  }) async {
    final Map<String, dynamic> query = {};
    if (dari != null && dari.isNotEmpty) {
      query['dari'] = dari;
    }
    if (sampai != null && sampai.isNotEmpty) {
      query['sampai'] = sampai;
    }

    final dynamic json = await _api.get(
      '/owner/laporan/ringkasan',
      query: query.isEmpty ? null : query,
    );
    final dynamic isi = ApiClient.ambilData(json);
    if (isi is Map) {
      return Map<String, dynamic>.from(isi);
    }
    return <String, dynamic>{};
  }

  /// Mengunduh file ekspor. Hasilnya byte file (PDF / XLSX).
  ///
  /// [format] : 'pdf' atau 'xlsx'
  /// [jenis]  : 'keuangan' | 'kunjungan' | 'klinis' | 'obat'
  /// [dari], [sampai] : tanggal 'yyyy-MM-dd' (opsional)
  Future<List<int>> ekspor({
    required String format,
    required String jenis,
    String? dari,
    String? sampai,
  }) {
    final Map<String, dynamic> query = {
      'format': format,
      'jenis': jenis,
    };
    if (dari != null && dari.isNotEmpty) {
      query['dari'] = dari;
    }
    if (sampai != null && sampai.isNotEmpty) {
      query['sampai'] = sampai;
    }
    return _api.unduh('/owner/laporan/ekspor', query: query);
  }

  /// Mengubah dynamic menjadi List<Map<String, dynamic>>; item bukan Map dilewati.
  List<Map<String, dynamic>> _keDaftarMap(dynamic nilai) {
    final List<Map<String, dynamic>> hasil = [];
    if (nilai is List) {
      for (final item in nilai) {
        if (item is Map) {
          hasil.add(Map<String, dynamic>.from(item));
        }
      }
    }
    return hasil;
  }
}