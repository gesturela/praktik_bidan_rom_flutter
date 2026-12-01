import '../../models/kehamilan_model.dart';
import '../../models/pasien_model.dart';
import '../api_client.dart';

/// Ringkasan jumlah kehamilan untuk kartu KPI di halaman index.
class RingkasanKehamilan {
  final int semua;
  final int aktif; // belum ada tanggal berakhir
  final int selesai; // sudah ada tanggal berakhir
  final int segeraLahir; // aktif dan HPL <= 30 hari (termasuk yang lewat HPL)

  const RingkasanKehamilan({
    required this.semua,
    required this.aktif,
    required this.selesai,
    required this.segeraLahir,
  });
}

/// Akses API kehamilan untuk peran Admin.
///
/// Endpoint (lihat routes/api.php, grup admin):
///   GET    /admin/kehamilan                 ?page= &per_page= &search= &status= &pasien_id=
///   POST   /admin/kehamilan                 body: pasien_id, hpht, kehamilan_ke, tanggal_berakhir?
///   GET    /admin/kehamilan/{id}
///   PUT    /admin/kehamilan/{id}            body: hpht, kehamilan_ke, tanggal_berakhir (boleh null)
///   DELETE /admin/kehamilan/{id}            409 bila sudah dipakai kunjungan
///   GET    /admin/pasien                    ?search= &per_page=   (untuk memilih pasien)
///   GET    /admin/pasien/{id}
///
/// Parameter yang harus didukung backend (controller index kehamilan):
///   status = 'aktif'   -> whereNull('tanggal_berakhir')
///   status = 'selesai' -> whereNotNull('tanggal_berakhir')
///   search = nama pasien (lewat relasi pasien)
///   Respons menyertakan 'nama_pasien' (dari JOIN di controller). Nama dibaca
///   service dan disimpan di view model; KehamilanModel tidak diubah.
///
/// Semua error dilempar sebagai [ApiException] oleh ApiClient.
class KehamilanService {
  final ApiClient _api = ApiClient();

  static const String _dasar = '/admin/kehamilan';

  // ---------------------------------------------------------------------------
  // CRUD KEHAMILAN
  // ---------------------------------------------------------------------------

  /// Daftar berhalaman. Parameter null / kosong tidak dikirim.
  ///
  /// [namaPasien] (opsional) diisi pasangan pasien_id -> nama dari JSON
  /// ('nama_pasien'), karena KehamilanModel hanya berisi kolom tabel.
  Future<ApiPage<KehamilanModel>> ambilSemua({
    int halaman = 1,
    int perHalaman = 15,
    String? cari,
    String? status,
    String? pasienId,
    Map<int, String>? namaPasien,
  }) {
    final Map<String, dynamic> query = {
      'page': halaman,
      'per_page': perHalaman,
    };
    if (cari != null && cari.isNotEmpty) {
      query['search'] = cari;
    }
    if (status != null && status.isNotEmpty) {
      query['status'] = status;
    }
    if (pasienId != null && pasienId.isNotEmpty) {
      query['pasien_id'] = pasienId;
    }

    return _api.getPage<KehamilanModel>(
      _dasar,
      (json) {
        _catatNama(json, namaPasien);
        return KehamilanModel.fromJson(json);
      },
      query: query,
    );
  }

  Future<KehamilanModel> ambil(int id, {Map<int, String>? namaPasien}) async {
    final dynamic json = await _api.get('$_dasar/$id');
    final Map<String, dynamic> isi = _keMap(ApiClient.ambilData(json));
    _catatNama(isi, namaPasien);
    return KehamilanModel.fromJson(isi);
  }

  /// Tambah. Hasilnya tidak dipakai: setelah berhasil, halaman kembali ke daftar.
  Future<void> tambah(Map<String, dynamic> data) async {
    await _api.post(_dasar, data: data);
  }

  Future<void> ubah(int id, Map<String, dynamic> data) async {
    await _api.put('$_dasar/$id', data: data);
  }

  Future<void> hapus(int id) async {
    await _api.delete('$_dasar/$id');
  }

  // ---------------------------------------------------------------------------
  // RINGKASAN (KPI)
  // ---------------------------------------------------------------------------

  /// Menghitung ringkasan lewat beberapa request ringan (per_page = 1 hanya
  /// untuk membaca 'total'). "Segera lahir" dihitung dari maksimal 100 kehamilan
  /// aktif; bila backend nanti menyediakan endpoint ringkasan, ganti isi method ini.
  Future<RingkasanKehamilan> ambilRingkasan({String? pasienId}) async {
    final List<Object> hasil = await Future.wait<Object>([
      ambilSemua(perHalaman: 1, pasienId: pasienId),
      ambilSemua(perHalaman: 1, status: 'aktif', pasienId: pasienId),
      ambilSemua(perHalaman: 1, status: 'selesai', pasienId: pasienId),
      ambilSemua(perHalaman: 100, status: 'aktif', pasienId: pasienId),
    ]);

    final ApiPage<KehamilanModel> semua = hasil[0] as ApiPage<KehamilanModel>;
    final ApiPage<KehamilanModel> aktif = hasil[1] as ApiPage<KehamilanModel>;
    final ApiPage<KehamilanModel> selesai = hasil[2] as ApiPage<KehamilanModel>;
    final ApiPage<KehamilanModel> contohAktif = hasil[3] as ApiPage<KehamilanModel>;

    final DateTime sekarang = DateTime.now();
    final DateTime hariIni = DateTime(sekarang.year, sekarang.month, sekarang.day);

    int segera = 0;
    for (final KehamilanModel k in contohAktif.data) {
      final DateTime hpl = DateTime(k.hpht.year, k.hpht.month, k.hpht.day + 280);
      if (hpl.difference(hariIni).inDays <= 30) {
        segera++;
      }
    }

    return RingkasanKehamilan(
      semua: semua.total,
      aktif: aktif.total,
      selesai: selesai.total,
      segeraLahir: segera,
    );
  }

  // ---------------------------------------------------------------------------
  // PASIEN (untuk pilihan di form create)
  // ---------------------------------------------------------------------------

  Future<List<PasienModel>> cariPasien(String kata) async {
    final Map<String, dynamic> query = {'per_page': 20};
    if (kata.isNotEmpty) {
      query['search'] = kata;
    }
    final ApiPage<PasienModel> hasil =
        await _api.getPage<PasienModel>('/admin/pasien', PasienModel.fromJson, query: query);
    return hasil.data;
  }

  Future<PasienModel> ambilPasien(int id) async {
    final dynamic json = await _api.get('/admin/pasien/$id');
    return PasienModel.fromJson(_keMap(ApiClient.ambilData(json)));
  }

  // ---------------------------------------------------------------------------
  // FUNGSI BANTU
  // ---------------------------------------------------------------------------

  /// Mencatat 'nama_pasien' dari JSON ke [penampung] (jika ada).
  void _catatNama(Map<String, dynamic> json, Map<int, String>? penampung) {
    if (penampung == null) {
      return;
    }
    final dynamic nama = json['nama_pasien'];
    final int? id = int.tryParse('${json['pasien_id']}');
    if (nama is String && nama.isNotEmpty && id != null) {
      penampung[id] = nama;
    }
  }

  Map<String, dynamic> _keMap(dynamic nilai) {
    if (nilai is Map) {
      return Map<String, dynamic>.from(nilai);
    }
    return <String, dynamic>{};
  }
}