import '../../models/jenis_imunisasi_model.dart';
import '../../models/pemberian_imunisasi_model.dart';
import '../api_client.dart';

/// Akses API Pemberian Imunisasi (peran Bidan).
///
/// Endpoint (lihat routes/api.php, grup bidan):
///   GET    /bidan/imunisasi?pemeriksaan_id=&page=&search=   daftar berhalaman
///   POST   /bidan/imunisasi                                 tambah
///                                                           (body: pemeriksaan_id, jenis_imunisasi_id, dosis_ke, harga)
///   GET    /bidan/imunisasi/detail?pemeriksaan_id=&jenis_imunisasi_id=   satu data
///   PUT    /bidan/imunisasi/detail?pemeriksaan_id=&jenis_imunisasi_id=   ubah (body: dosis_ke, harga)
///   DELETE /bidan/imunisasi/detail?pemeriksaan_id=&jenis_imunisasi_id=   hapus
///   GET    /bidan/referensi/jenis-imunisasi                 dropdown jenis
///   GET    /bidan/pemeriksaan                               dropdown pemeriksaan
///
/// Tabel pemberian_imunisasi memakai key gabungan (pemeriksaan_id,
/// jenis_imunisasi_id), jadi keduanya dikirim lewat query, bukan lewat URL.
///
/// Semua method melempar [ApiException] bila gagal (diurus ApiClient).
class BidanImunisasiService {
  final ApiClient _api = ApiClient();

  static const String _dasar = '/bidan/imunisasi';
  static const String _detail = '/bidan/imunisasi/detail';

  /// Nama parameter pencarian di API. Ubah di sini bila controller memakai nama lain.
  static const String _kunciCari = 'search';

  // ---------------------------------------------------------------------------
  // CRUD
  // ---------------------------------------------------------------------------

  /// Daftar berhalaman. [pemeriksaanId] opsional (filter), [cari] opsional.
  Future<ApiPage<PemberianImunisasiModel>> ambilHalaman({
    int halaman = 1,
    String? cari,
    String? pemeriksaanId,
  }) {
    final Map<String, dynamic> query = {'page': halaman};
    if (cari != null && cari.isNotEmpty) {
      query[_kunciCari] = cari;
    }
    if (pemeriksaanId != null && pemeriksaanId.isNotEmpty) {
      query['pemeriksaan_id'] = pemeriksaanId;
    }

    return _api.getPage<PemberianImunisasiModel>(
      _dasar,
      _buatModel,
      query: query,
    );
  }

  /// Satu data berdasarkan key gabungan.
  Future<PemberianImunisasiModel> ambilSatu(
    String pemeriksaanId,
    String jenisImunisasiId,
  ) async {
    final dynamic json = await _api.get(
      _detail,
      query: {
        'pemeriksaan_id': pemeriksaanId,
        'jenis_imunisasi_id': jenisImunisasiId,
      },
    );
    return _buatModel(_keMap(ApiClient.ambilData(json)));
  }

  /// Tambah data baru.
  Future<void> tambah(Map<String, dynamic> data) async {
    await _api.post(_dasar, data: data);
  }

  /// Ubah dosis_ke / harga. Key gabungan dikirim lewat query.
  Future<void> ubah(
    String pemeriksaanId,
    String jenisImunisasiId,
    Map<String, dynamic> data,
  ) async {
    await _api.put(_urlDetail(pemeriksaanId, jenisImunisasiId), data: data);
  }

  /// Hapus data. Server boleh menjawab 409 bila sudah dipakai transaksi.
  Future<void> hapus(String pemeriksaanId, String jenisImunisasiId) async {
    await _api.delete(_urlDetail(pemeriksaanId, jenisImunisasiId));
  }

  // ---------------------------------------------------------------------------
  // REFERENSI (dropdown di form tambah)
  // ---------------------------------------------------------------------------

  /// Daftar jenis imunisasi (id, nama_imunisasi, harga).
  Future<List<JenisImunisasiModel>> ambilJenis() async {
    final dynamic json = await _api.get('/bidan/referensi/jenis-imunisasi');

    final List<JenisImunisasiModel> hasil = [];
    for (final item in _keDaftar(ApiClient.ambilData(json))) {
      hasil.add(JenisImunisasiModel.fromJson(_keMap(item)));
    }
    return hasil;
  }

  /// Daftar pemeriksaan sebagai Map mentah. View model hanya membaca
  /// 'id' dan teks penjelas untuk label dropdown (bukan model baru).
  Future<List<Map<String, dynamic>>> ambilPemeriksaan() async {
    final dynamic json = await _api.get(
      '/bidan/pemeriksaan',
      query: {'per_page': 100},
    );

    final List<Map<String, dynamic>> hasil = [];
    for (final item in _keDaftar(ApiClient.ambilData(json))) {
      hasil.add(_keMap(item));
    }
    return hasil;
  }

  // ---------------------------------------------------------------------------
  // FUNGSI BANTU
  // ---------------------------------------------------------------------------

  /// ApiClient.put/delete tidak punya parameter query, jadi query
  /// dirangkai ke path. Uri meng-encode nilainya dengan benar.
  String _urlDetail(String pemeriksaanId, String jenisImunisasiId) {
    return Uri(
      path: _detail,
      queryParameters: {
        'pemeriksaan_id': pemeriksaanId,
        'jenis_imunisasi_id': jenisImunisasiId,
      },
    ).toString();
  }

  /// Membuat model dari JSON, lalu mencatat kolom tambahan hasil join
  /// (nama_pasien, nama_imunisasi, tanggal) yang tidak ada di tabel
  /// pemberian_imunisasi. Model tidak diubah; lihat extension di bawah.
  PemberianImunisasiModel _buatModel(Map<String, dynamic> json) {
    final PemberianImunisasiModel model = PemberianImunisasiModel.fromJson(json);
    _infoTambahan[model] = {
      'nama_pasien': json['nama_pasien'],
      'nama_imunisasi': json['nama_imunisasi'],
      'tanggal': json['tanggal'],
    };
    return model;
  }

  Map<String, dynamic> _keMap(dynamic nilai) {
    if (nilai is Map) {
      return Map<String, dynamic>.from(nilai);
    }
    return <String, dynamic>{};
  }

  List<dynamic> _keDaftar(dynamic nilai) {
    if (nilai is List) {
      return nilai;
    }
    return <dynamic>[];
  }
}

// =============================================================================
// KOLOM TAMBAHAN UNTUK TAMPILAN
// =============================================================================

/// Penyimpanan kolom tambahan per object model (kunci = object-nya sendiri).
final Expando<Map<String, dynamic>> _infoTambahan = Expando('infoTambahan');

/// Menambah getter tampilan pada PemberianImunisasiModel TANPA mengubah model.
/// Tabel pemberian_imunisasi hanya menyimpan id, dosis, dan harga; nama pasien,
/// nama imunisasi, dan tanggal berasal dari tabel lain (join di API) dan
/// dibaca dari JSON saat model dibuat oleh [BidanImunisasiService].
extension InfoPemberianImunisasi on PemberianImunisasiModel {
  String get namaPasien => _teks('nama_pasien');
  String get namaImunisasi => _teks('nama_imunisasi');

  /// Tanggal kunjungan. Null jika tidak ada / tidak bisa dibaca.
  DateTime? get tanggal {
    final dynamic nilai = _infoTambahan[this]?['tanggal'];
    if (nilai is String) {
      return DateTime.tryParse(nilai);
    }
    return null;
  }

  String _teks(String kunci) {
    final dynamic nilai = _infoTambahan[this]?[kunci];
    if (nilai is String && nilai.isNotEmpty) {
      return nilai;
    }
    return '-';
  }
}