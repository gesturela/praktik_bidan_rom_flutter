import '../../models/kehamilan_model.dart';
import '../../models/kunjungan_layanan_model.dart';
import '../../models/kunjungan_model.dart';
import '../../models/layanan_model.dart';
import '../../models/pasien_model.dart';
import '../api_client.dart';

/// Hasil daftar kunjungan: halaman data + ringkasan jumlah per status.
class KunjunganDaftar {
  final ApiPage<KunjunganModel> halaman;

  /// Contoh: {'menunggu': 5, 'dipanggil': 1, 'diperiksa': 2, 'selesai': 3, 'batal': 0}
  final Map<String, int> ringkasan;

  const KunjunganDaftar({required this.halaman, required this.ringkasan});
}

/// Service Kunjungan untuk peran Staf.
///
/// Endpoint (lihat routes/api.php, grup prefix 'staf'):
///   GET   /staf/kunjungan                    ?page&cari&status&tanggal
///   GET   /staf/kunjungan/{id}
///   POST  /staf/kunjungan                    {pasien_id, kehamilan_id?, tanggal, layanan_ids[]}
///   PUT   /staf/kunjungan/{id}               {tanggal, kehamilan_id}
///   PATCH /staf/kunjungan/{id}/batal
///   GET   /staf/kunjungan-layanan            ?kunjungan_id=
///   GET   /staf/referensi/layanan
///   GET   /staf/pasien                       ?cari&page
///   GET   /staf/pasien/{id}
///   GET   /staf/kehamilan                    ?pasien_id=
///
/// Semua method melempar [ApiException] bila gagal (ditangani BaseViewModel).
class KunjunganService {
  final ApiClient _api = ApiClient();

  static const List<String> _statusRingkasan = [
    'menunggu',
    'dipanggil',
    'diperiksa',
    'selesai',
    'batal',
  ];

  // ---------------------------------------------------------------------------
  // KUNJUNGAN
  // ---------------------------------------------------------------------------

  /// Daftar kunjungan berhalaman.
  ///
  /// Ringkasan diambil dari respons server bila ada (kunci 'ringkasan' di root
  /// atau di 'meta'). Jika server belum mengirimnya, ringkasan dihitung dari
  /// data halaman yang sedang dimuat saja.
  Future<KunjunganDaftar> ambilSemua({
    int page = 1,
    String? cari,
    String? status,
    String? tanggal,
  }) async {
    final Map<String, dynamic> query = {'page': page};
    if (cari != null && cari.isNotEmpty) {
      query['cari'] = cari;
    }
    if (status != null && status.isNotEmpty) {
      query['status'] = status;
    }
    if (tanggal != null && tanggal.isNotEmpty) {
      query['tanggal'] = tanggal;
    }

    final dynamic json = await _api.get('/staf/kunjungan', query: query);
    final Map<String, dynamic> peta = _keMap(json);

    final ApiPage<KunjunganModel> halaman =
        ApiPage<KunjunganModel>.fromJson(peta, KunjunganModel.fromJson);

    Map<String, int>? ringkasan = _bacaRingkasan(peta['ringkasan']);
    if (ringkasan == null && peta['meta'] is Map) {
      ringkasan = _bacaRingkasan((peta['meta'] as Map)['ringkasan']);
    }
    ringkasan ??= _hitungRingkasan(halaman.data);

    return KunjunganDaftar(halaman: halaman, ringkasan: ringkasan);
  }

  /// Detail satu kunjungan.
  Future<KunjunganModel> ambilDetail(String id) async {
    final dynamic json = await _api.get('/staf/kunjungan/${_id(id)}');
    return KunjunganModel.fromJson(_keMap(ApiClient.ambilData(json)));
  }

  /// Mendaftarkan kunjungan baru. no_antrian, status, didaftarkan_oleh diisi server.
  ///
  /// Mengembalikan Map mentah dari 'data' (bukan model) karena respons simpan
  /// bisa tidak selengkap respons detail. Pakai [idDari] / [noAntrianDari].
  Future<Map<String, dynamic>> tambah(Map<String, dynamic> data) async {
    final dynamic json = await _api.post('/staf/kunjungan', data: data);
    return _keMap(ApiClient.ambilData(json));
  }

  /// Mengubah tanggal / kehamilan kunjungan.
  Future<void> ubah(String id, Map<String, dynamic> data) async {
    await _api.put('/staf/kunjungan/${_id(id)}', data: data);
  }

  /// Membatalkan kunjungan (status -> 'batal'). Data tidak dihapus.
  Future<void> batal(String id) async {
    await _api.patch('/staf/kunjungan/${_id(id)}/batal');
  }

  // ---------------------------------------------------------------------------
  // LAYANAN KUNJUNGAN
  // ---------------------------------------------------------------------------

  /// Layanan yang sudah ditambahkan ke satu kunjungan (beserta harga salinan).
  Future<List<KunjunganLayananModel>> ambilLayananKunjungan(
    String kunjunganId,
  ) async {
    final dynamic json = await _api.get(
      '/staf/kunjungan-layanan',
      query: {'kunjungan_id': kunjunganId},
    );
    return _keDaftar(json, KunjunganLayananModel.fromJson);
  }

  // ---------------------------------------------------------------------------
  // REFERENSI UNTUK FORM
  // ---------------------------------------------------------------------------

  /// Daftar layanan bertarif untuk dropdown form kunjungan.
  Future<List<LayananModel>> ambilLayanan() async {
    final dynamic json = await _api.get('/staf/referensi/layanan');
    return _keDaftar(json, LayananModel.fromJson);
  }

  /// Mencari pasien lewat nama / no. HP.
  Future<List<PasienModel>> cariPasien(String kata) async {
    final ApiPage<PasienModel> hasil = await _api.getPage<PasienModel>(
      '/staf/pasien',
      PasienModel.fromJson,
      query: {'cari': kata, 'page': 1},
    );
    return hasil.data;
  }

  /// Satu pasien (untuk umur & no. HP).
  Future<PasienModel> ambilPasien(String id) async {
    final dynamic json = await _api.get('/staf/pasien/${_id(id)}');
    return PasienModel.fromJson(_keMap(ApiClient.ambilData(json)));
  }

  /// Semua kehamilan milik satu pasien (filter "aktif" dilakukan di view).
  Future<List<KehamilanModel>> ambilKehamilanPasien(String pasienId) async {
    final dynamic json = await _api.get(
      '/staf/kehamilan',
      query: {'pasien_id': pasienId},
    );
    return _keDaftar(json, KehamilanModel.fromJson);
  }

  // ---------------------------------------------------------------------------
  // PEMBACA RESPONS SIMPAN
  // ---------------------------------------------------------------------------

  /// id dari respons [tambah], sebagai String (atau null).
  static String? idDari(Map<String, dynamic> data) {
    final dynamic nilai = data['id'];
    return nilai == null ? null : nilai.toString();
  }

  /// no_antrian dari respons [tambah] (atau null).
  static int? noAntrianDari(Map<String, dynamic> data) {
    final dynamic nilai = data['no_antrian'];
    if (nilai is int) {
      return nilai;
    }
    if (nilai is String) {
      return int.tryParse(nilai);
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // FUNGSI BANTU
  // ---------------------------------------------------------------------------

  String _id(String id) => Uri.encodeComponent(id);

  Map<String, dynamic> _keMap(dynamic nilai) {
    if (nilai is Map) {
      return Map<String, dynamic>.from(nilai);
    }
    return <String, dynamic>{};
  }

  /// Mengubah respons daftar menjadi List model. Menerima:
  ///   [ {...} ]  |  {"data": [ {...} ]}  |  {"data": {"data": [ {...} ]}}
  List<T> _keDaftar<T>(
    dynamic json,
    T Function(Map<String, dynamic>) dariJson,
  ) {
    dynamic isi = ApiClient.ambilData(json);
    if (isi is Map && isi['data'] is List) {
      isi = isi['data'];
    }

    final List<T> hasil = [];
    if (isi is List) {
      for (final item in isi) {
        if (item is Map) {
          hasil.add(dariJson(Map<String, dynamic>.from(item)));
        }
      }
    }
    return hasil;
  }

  /// Membaca {'menunggu': 5, ...} dari server (nilai bisa int / String).
  Map<String, int>? _bacaRingkasan(dynamic mentah) {
    if (mentah is! Map) {
      return null;
    }

    final Map<String, int> hasil = {};
    for (final kunci in mentah.keys) {
      final dynamic nilai = mentah[kunci];
      int? angka;
      if (nilai is int) {
        angka = nilai;
      } else if (nilai is String) {
        angka = int.tryParse(nilai);
      }
      if (angka != null) {
        hasil[kunci.toString().toLowerCase()] = angka;
      }
    }
    return hasil;
  }

  /// Cadangan: hitung dari data halaman ini saja.
  Map<String, int> _hitungRingkasan(List<KunjunganModel> daftar) {
    final Map<String, int> hasil = {
      for (final s in _statusRingkasan) s: 0,
    };
    for (final k in daftar) {
      final String s = k.status.toLowerCase();
      hasil[s] = (hasil[s] ?? 0) + 1;
    }
    return hasil;
  }
}