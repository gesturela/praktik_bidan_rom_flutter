import '../../models/kunjungan_model.dart';
import '../../models/pasien_model.dart';
import '../api_client.dart';
import '../api_exception.dart';

/// Antrian untuk peran Bidan (read-only + panggil).
///
/// Endpoint (lihat routes/api.php, prefix /api/bidan):
///   GET   /bidan/antrian                    daftar antrian (berhalaman)
///   GET   /bidan/antrian/{kunjungan}        detail satu antrian
///   PATCH /bidan/antrian/{kunjungan}/panggil  panggil pasien
///
/// Semua data dibaca lewat [KunjunganModel] yang sudah ada (tidak ada model baru).
/// Jika terjadi error, yang dilempar selalu [ApiException].
class AntrianService {
  final ApiClient _api = ApiClient();

  static const String _dasar = '/bidan/antrian';

  /// Daftar antrian berhalaman.
  ///
  /// [tanggal] : format yyyy-MM-dd. Jika null, server memakai hari ini.
  /// [status]  : menunggu / dipanggil / diperiksa / selesai / batal.
  /// [cari]    : kata kunci (nama pasien / no antrian), jika server mendukung.
  Future<ApiPage<KunjunganModel>> ambilSemua({
    int halaman = 1,
    String? tanggal,
    String? status,
    String? cari,
  }) {
    final Map<String, dynamic> query = {'page': halaman};

    if (tanggal != null && tanggal.isNotEmpty) {
      query['tanggal'] = tanggal;
    }
    if (status != null && status.isNotEmpty) {
      query['status'] = status;
    }
    if (cari != null && cari.isNotEmpty) {
      query['search'] = cari;
    }

    return _api.getPage<KunjunganModel>(
      _dasar,
      KunjunganModel.fromJson,
      query: query,
    );
  }

  /// Detail satu antrian. Melempar [ApiException] 404 jika tidak ditemukan.
  Future<KunjunganModel> ambilSatu(int id) async {
    final dynamic json = await _api.get('$_dasar/$id');
    return _keModel(json);
  }

  /// Memanggil pasien (status menjadi "dipanggil").
  /// Mengembalikan data kunjungan terbaru jika server mengirimnya,
  /// jika tidak mengembalikan null (VM lalu memuat ulang daftar).
  Future<KunjunganModel?> panggil(int id) async {
    final dynamic json = await _api.patch('$_dasar/$id/panggil');
    final dynamic isi = ApiClient.ambilData(json);

    if (isi is Map && isi.containsKey('id')) {
      return KunjunganModel.fromJson(Map<String, dynamic>.from(isi));
    }
    return null;
  }

  /// Data pasien (tabel `pasien`) lewat GET /bidan/pasien/{id}.
  /// KunjunganModel hanya berisi kolom tabel `kunjungan` (pasien_id saja),
  /// jadi nama / tanggal lahir / no. HP / alamat diambil dari PasienModel.
  Future<PasienModel> ambilPasien(int pasienId) async {
    final dynamic json = await _api.get('/bidan/pasien/$pasienId');
    final dynamic isi = ApiClient.ambilData(json);
    if (isi is! Map) {
      throw const ApiException(
        pesan: 'Respons dari server tidak sesuai. Hubungi administrator.',
      );
    }
    return PasienModel.fromJson(Map<String, dynamic>.from(isi));
  }

  /// Mengubah respons {"data": {...}} menjadi model.
  KunjunganModel _keModel(dynamic json) {
    final dynamic isi = ApiClient.ambilData(json);
    if (isi is! Map) {
      throw const ApiException(
        pesan: 'Respons dari server tidak sesuai. Hubungi administrator.',
      );
    }
    return KunjunganModel.fromJson(Map<String, dynamic>.from(isi));
  }
}