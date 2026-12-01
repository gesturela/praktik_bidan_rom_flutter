import '../../models/pemeriksaan_model.dart';
import '../api_client.dart';
import '../api_exception.dart';

/// Satu pemeriksaan + data pendamping hasil JOIN di API.
///
/// [PemeriksaanModel] tetap murni representasi tabel `pemeriksaan`; kolom dari
/// tabel lain (kunjungan, pasien, pengguna) dibawa terpisah di sini.
class PemeriksaanAdmin {
  final PemeriksaanModel pemeriksaan;
  final String? pasienId;
  final String? namaPasien;
  final String? namaBidan;
  final String? noAntrian;
  final DateTime? tanggalKunjungan;

  const PemeriksaanAdmin({
    required this.pemeriksaan,
    this.pasienId,
    this.namaPasien,
    this.namaBidan,
    this.noAntrian,
    this.tanggalKunjungan,
  });

  factory PemeriksaanAdmin.fromJson(Map<String, dynamic> json) {
    final dynamic tanggal = json['tanggal_kunjungan'];
    return PemeriksaanAdmin(
      pemeriksaan: PemeriksaanModel.fromJson(json),
      pasienId: json['pasien_id']?.toString(),
      namaPasien: json['nama_pasien']?.toString(),
      namaBidan: json['nama_bidan']?.toString(),
      noAntrian: json['no_antrian']?.toString(),
      tanggalKunjungan:
          tanggal == null ? null : DateTime.tryParse(tanggal.toString()),
    );
  }
}

/// Akses API data pemeriksaan untuk peran Admin (hanya baca).
///
/// Endpoint (lihat routes/api.php, prefix /admin):
///   GET /admin/pemeriksaan        daftar berhalaman (?page=&per_page=&search=)
///   GET /admin/pemeriksaan/{id}   satu pemeriksaan
///
/// Semua method melempar [ApiException] bila gagal (bukan DioException).
class PemeriksaanService {
  final ApiClient _api = ApiClient();

  static const String _dasar = '/admin/pemeriksaan';

  /// Daftar pemeriksaan satu halaman.
  /// [cari] dikirim sebagai parameter `search` bila tidak kosong.
  Future<ApiPage<PemeriksaanAdmin>> ambilSemua({
    int halaman = 1,
    int perHalaman = 15,
    String? cari,
  }) {
    final Map<String, dynamic> query = {
      'page': halaman,
      'per_page': perHalaman,
    };
    if (cari != null && cari.trim().isNotEmpty) {
      query['search'] = cari.trim();
    }

    return _api.getPage<PemeriksaanAdmin>(
      _dasar,
      PemeriksaanAdmin.fromJson,
      query: query,
    );
  }

  /// Satu pemeriksaan (beserta data pendamping) berdasarkan id.
  Future<PemeriksaanAdmin> ambilSatu(String id) async {
    final dynamic json = await _api.get('$_dasar/${Uri.encodeComponent(id)}');

    // API Resource membungkus objek sebagai {"data": {...}}.
    final dynamic isi = ApiClient.ambilData(json);
    if (isi is! Map) {
      throw const ApiException(
        pesan: 'Respons dari server tidak sesuai. Hubungi administrator.',
      );
    }
    return PemeriksaanAdmin.fromJson(Map<String, dynamic>.from(isi));
  }
}