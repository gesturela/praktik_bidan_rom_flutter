import '../api_client.dart';
import '../api_exception.dart';

/// Akses API pemeriksaan untuk peran Bidan.
///
/// Endpoint (routes/api.php, prefix /bidan):
///   GET   /bidan/pemeriksaan               daftar berhalaman
///   GET   /bidan/pemeriksaan/{id}          satu pemeriksaan
///   POST  /bidan/pemeriksaan               tambah
///   PUT   /bidan/pemeriksaan/{id}          ubah
///   PATCH /bidan/pemeriksaan/{id}/selesai  tandai selesai
///   GET   /bidan/antrian                   sumber pilihan kunjungan (halaman Tambah)
///
/// Service ini TIDAK membuat model. Setiap baris dikembalikan sebagai Map
/// datar apa adanya dari API (kolom tabel `pemeriksaan` + hasil JOIN:
/// nama_pasien, tanggal_kunjungan, no_antrian, status_kunjungan). View model
/// yang mengubahnya menjadi PemeriksaanModel / KunjunganModel yang sudah ada.
class PemeriksaanService {
  final ApiClient _api = ApiClient();

  static const String _dasar = '/bidan/pemeriksaan';

  Future<ApiPage<Map<String, dynamic>>> ambilSemua({
    int halaman = 1,
    int perHalaman = 15,
    String? cari,
    String? status,
  }) {
    final Map<String, dynamic> query = {
      'page': halaman,
      'per_page': perHalaman,
    };
    if (cari != null && cari.trim().isNotEmpty) {
      query['search'] = cari.trim();
    }
    if (status != null && status.isNotEmpty) {
      query['status'] = status;
    }

    return _api.getPage<Map<String, dynamic>>(
      _dasar,
      (json) => json,
      query: query,
    );
  }

  Future<Map<String, dynamic>> ambil(String id) async {
    final dynamic json = await _api.get('$_dasar/${Uri.encodeComponent(id)}');
    return _barisDari(json);
  }

  /// Kunjungan yang boleh dibuatkan pemeriksaan: status dipanggil / diperiksa.
  /// (Kunjungan yang sudah punya pemeriksaan ditolak server dengan 422.)
  Future<List<Map<String, dynamic>>> kunjunganTersedia() async {
    final hasil = await _api.getPage<Map<String, dynamic>>(
      '/bidan/antrian',
      (json) => json,
      query: {'per_page': 100},
    );

    final List<Map<String, dynamic>> daftar = [];
    for (final baris in hasil.data) {
      final String status = (baris['status'] ?? '').toString().toLowerCase();
      if (status == 'dipanggil' || status == 'diperiksa') {
        daftar.add(baris);
      }
    }
    return daftar;
  }

  Future<Map<String, dynamic>> tambah(Map<String, dynamic> data) async {
    final dynamic json = await _api.post(_dasar, data: data);
    return _barisDari(json);
  }

  Future<Map<String, dynamic>> ubah(String id, Map<String, dynamic> data) async {
    final dynamic json =
        await _api.put('$_dasar/${Uri.encodeComponent(id)}', data: data);
    return _barisDari(json);
  }

  Future<void> selesai(String id) async {
    await _api.patch('$_dasar/${Uri.encodeComponent(id)}/selesai');
  }

  /// Mengambil objek di dalam {"data": {...}}.
  Map<String, dynamic> _barisDari(dynamic json) {
    final dynamic isi = ApiClient.ambilData(json);
    if (isi is! Map) {
      throw const ApiException(
        pesan: 'Respons dari server tidak sesuai. Hubungi administrator.',
      );
    }
    return Map<String, dynamic>.from(isi);
  }
}