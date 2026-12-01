import '../../models/kunjungan_model.dart';
import '../../models/metode_kb_model.dart';
import '../../models/pasien_model.dart';
import '../../models/pelayanan_kb_model.dart';
import '../../models/pemeriksaan_model.dart';
import '../api_client.dart';
import '../api_exception.dart';

// =============================================================================
// SERVICE: PELAYANAN KB (BIDAN)
// =============================================================================
//
// Satu-satunya tempat yang memanggil API untuk modul KB bidan.
// TIDAK membuat / mengubah model: hanya memakai fromJson milik
//   PelayananKbModel, MetodeKbModel, PemeriksaanModel.
//
// Endpoint (lihat routes/api.php, prefix /bidan, role.filter:bidan):
//   GET    /bidan/kb                          daftar semua pelayanan (paginate)
//   POST   /bidan/kb                          tambah   (body: pemeriksaan_id,
//                                                       metode_kb_id, harga, catatan)
//   GET    /bidan/kb/detail?pemeriksaan_id=   detail
//   PUT    /bidan/kb/detail?pemeriksaan_id=   ubah     (body: metode_kb_id, harga, catatan)
//   DELETE /bidan/kb/detail?pemeriksaan_id=   hapus
//   GET    /bidan/referensi/metode-kb         dropdown metode KB
//   GET    /bidan/pemeriksaan                 sumber dropdown pemeriksaan
//   GET    /bidan/antrian, /bidan/riwayat-kunjungan, /bidan/pasien
//                                             hanya untuk mencari NAMA PASIEN
//
// NAMA PASIEN: tabel pelayanan_kb hanya menyimpan pemeriksaan_id, sedangkan model
// memang hanya berisi kolom tabel (tanpa namaPasien / namaMetode). Nama dicari lewat
// rantai relasi yang ada di database memakai model yang sudah ada:
//   pelayanan_kb.pemeriksaan_id -> pemeriksaan.kunjungan_id
//                               -> kunjungan.pasien_id -> pasien.nama
// Nama metode didapat dari metode_kb.id -> metode_kb.nama_metode.
//
// Aturan: 1 pemeriksaan = 1 data KB (primary key gabungan lewat query, bukan URL).
// Semua error dilempar sebagai ApiException oleh ApiClient.

class KbService {
  final ApiClient _api = ApiClient();

  static const String _dasar = '/bidan/kb';
  static const String _detail = '/bidan/kb/detail';

  /// Nama parameter pencarian di API. UBAH di sini bila backend memakai nama lain
  /// (mis. 'q' atau 'cari').
  static const String _kunciCari = 'search';

  /// Ukuran halaman saat mengambil SEMUA data untuk dropdown.
  static const int _perHalamanBesar = 100;

  /// Batas pengaman jumlah halaman yang diambil sekaligus.
  static const int _maksHalaman = 50;

  // ---------------------------------------------------------------------------
  // CRUD
  // ---------------------------------------------------------------------------

  /// Daftar pelayanan KB (berhalaman). [cari] mencari nama pasien / metode.
  Future<ApiPage<PelayananKbModel>> ambilSemua({
    int halaman = 1,
    String? cari,
  }) {
    final Map<String, dynamic> query = {'page': halaman};
    if (cari != null && cari.trim().isNotEmpty) {
      query[_kunciCari] = cari.trim();
    }
    return _api.getPage<PelayananKbModel>(
      _dasar,
      PelayananKbModel.fromJson,
      query: query,
    );
  }

  /// Satu data KB berdasarkan pemeriksaan. Melempar ApiException 404 bila tidak ada.
  Future<PelayananKbModel> ambilDetail(String pemeriksaanId) async {
    final dynamic json = await _api.get(
      _detail,
      query: {'pemeriksaan_id': pemeriksaanId},
    );
    return PelayananKbModel.fromJson(_keMap(ApiClient.ambilData(json)));
  }

  /// Tambah. [data]: pemeriksaan_id, metode_kb_id, harga, catatan.
  /// Gagal: 422 validasi, 409/422 bila pemeriksaan sudah punya KB.
  /// Isi respons tidak dibaca: halaman memuat ulang datanya sendiri.
  Future<void> tambah(Map<String, dynamic> data) async {
    await _api.post(_dasar, data: data);
  }

  /// Ubah. [data]: metode_kb_id, harga, catatan. (pemeriksaan_id = kunci,
  /// dikirim lewat query dan tidak dapat diubah.)
  Future<void> ubah(String pemeriksaanId, Map<String, dynamic> data) async {
    await _api.put(_alamatDetail(pemeriksaanId), data: data);
  }

  /// Hapus data KB milik satu pemeriksaan.
  Future<void> hapus(String pemeriksaanId) async {
    await _api.delete(_alamatDetail(pemeriksaanId));
  }

  // ---------------------------------------------------------------------------
  // REFERENSI FORM
  // ---------------------------------------------------------------------------

  /// Semua metode KB untuk dropdown.
  Future<List<MetodeKbModel>> ambilMetode() async {
    final dynamic json = await _api.get('/bidan/referensi/metode-kb');
    final List<MetodeKbModel> hasil = [];
    for (final Map<String, dynamic> item in _keDaftarMap(json)) {
      hasil.add(MetodeKbModel.fromJson(item));
    }
    return hasil;
  }

  /// Pemeriksaan yang BELUM punya data KB (sumber dropdown form tambah).
  ///
  /// API belum punya endpoint khusus, jadi disaring di sini:
  /// semua pemeriksaan dikurangi pemeriksaan yang sudah ada di daftar KB.
  Future<List<PemeriksaanModel>> ambilPemeriksaanTanpaKb() async {
    final List<PelayananKbModel> sudahAda = await _ambilSemuaHalaman<PelayananKbModel>(
      _dasar,
      PelayananKbModel.fromJson,
    );
    final Set<String> idSudahAda = {
      for (final PelayananKbModel k in sudahAda) '${k.pemeriksaanId}',
    };

    final List<PemeriksaanModel> semua = await _ambilSemuaHalaman<PemeriksaanModel>(
      '/bidan/pemeriksaan',
      PemeriksaanModel.fromJson,
    );

    final List<PemeriksaanModel> hasil = [];
    for (final PemeriksaanModel p in semua) {
      if (!idSudahAda.contains('${p.id}')) {
        hasil.add(p);
      }
    }
    return hasil;
  }

  /// Peta  pemeriksaan_id -> nama pasien  (kunci & nilai berupa String).
  ///
  /// Hanya memakai model yang sudah ada:
  ///   PemeriksaanModel.id / .kunjunganId
  ///   KunjunganModel.id   / .pasienId
  ///   PasienModel.id      / .nama
  /// Sumber yang gagal dimuat dilewati (nama hanya pelengkap tampilan), jadi
  /// pemeriksaan yang namanya tidak ketemu tidak ada di peta.
  Future<Map<String, String>> ambilNamaPasien() async {
    final List<PemeriksaanModel> pemeriksaan = await _cobaSemua<PemeriksaanModel>(
      '/bidan/pemeriksaan',
      PemeriksaanModel.fromJson,
    );
    final List<KunjunganModel> kunjunganAktif = await _cobaSemua<KunjunganModel>(
      '/bidan/antrian',
      KunjunganModel.fromJson,
    );
    final List<KunjunganModel> kunjunganLama = await _cobaSemua<KunjunganModel>(
      '/bidan/riwayat-kunjungan',
      KunjunganModel.fromJson,
    );
    final List<PasienModel> pasien = await _cobaSemua<PasienModel>(
      '/bidan/pasien',
      PasienModel.fromJson,
    );

    // pasien.id -> nama
    final Map<String, String> namaPasien = {};
    for (final PasienModel p in pasien) {
      namaPasien['${p.id}'] = '${p.nama}';
    }

    // kunjungan.id -> pasien.id (gabungan antrian + riwayat)
    final Map<String, String> pasienKunjungan = {};
    for (final KunjunganModel k in [...kunjunganLama, ...kunjunganAktif]) {
      pasienKunjungan['${k.id}'] = '${k.pasienId}';
    }

    // pemeriksaan.id -> nama pasien
    final Map<String, String> hasil = {};
    for (final PemeriksaanModel p in pemeriksaan) {
      final String? idPasien = pasienKunjungan['${p.kunjunganId}'];
      final String? nama = idPasien == null ? null : namaPasien[idPasien];
      if (nama != null && nama.trim().isNotEmpty) {
        hasil['${p.id}'] = nama.trim();
      }
    }
    return hasil;
  }

  // ---------------------------------------------------------------------------
  // FUNGSI BANTU
  // ---------------------------------------------------------------------------

  /// Seperti _ambilSemuaHalaman, tetapi bila gagal mengembalikan list kosong.
  Future<List<T>> _cobaSemua<T>(
    String path,
    T Function(Map<String, dynamic>) dariJson,
  ) async {
    try {
      return await _ambilSemuaHalaman<T>(path, dariJson);
    } on ApiException {
      return <T>[];
    }
  }

  /// '/bidan/kb/detail?pemeriksaan_id=5' (ApiClient.put/delete tidak punya
  /// parameter query, jadi query ditempel di alamat).
  String _alamatDetail(String pemeriksaanId) {
    return Uri(
      path: _detail,
      queryParameters: {'pemeriksaan_id': pemeriksaanId},
    ).toString();
  }

  /// Mengambil semua halaman suatu daftar berhalaman menjadi satu list.
  Future<List<T>> _ambilSemuaHalaman<T>(
    String path,
    T Function(Map<String, dynamic>) dariJson,
  ) async {
    final List<T> hasil = [];
    int halaman = 1;

    while (halaman <= _maksHalaman) {
      final ApiPage<T> isi = await _api.getPage<T>(
        path,
        dariJson,
        query: {'page': halaman, 'per_page': _perHalamanBesar},
      );
      hasil.addAll(isi.data);
      if (!isi.adaHalamanBerikutnya) {
        break;
      }
      halaman = halaman + 1;
    }
    return hasil;
  }

  /// Respons daftar bisa berupa [..] atau {"data": [..]}. Dua-duanya diterima.
  List<Map<String, dynamic>> _keDaftarMap(dynamic json) {
    final dynamic isi = ApiClient.ambilData(json);
    final List<Map<String, dynamic>> hasil = [];
    if (isi is List) {
      for (final dynamic item in isi) {
        if (item is Map) {
          hasil.add(Map<String, dynamic>.from(item));
        }
      }
    }
    return hasil;
  }

  Map<String, dynamic> _keMap(dynamic nilai) {
    if (nilai is Map) {
      return Map<String, dynamic>.from(nilai);
    }
    return <String, dynamic>{};
  }
}