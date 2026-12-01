import '../../models/detail_transaksi_model.dart';
import '../../models/transaksi_model.dart';
import '../api_client.dart';
import '../api_exception.dart';

/// Hasil GET /staf/transaksi/{id}: header + rincian dibaca sekaligus
/// (detail_transaksi tidak punya route sendiri).
///
/// Hanya pembungkus hasil (seperti LoginResult di auth_service.dart),
/// BUKAN model baru: isinya tetap TransaksiModel & DetailTransaksiModel.
class TransaksiDetailResult {
  final TransaksiModel transaksi;
  final List<DetailTransaksiModel> rincian;
  final String? namaPasien;
  final String? namaKasir;

  const TransaksiDetailResult({
    required this.transaksi,
    required this.rincian,
    this.namaPasien,
    this.namaKasir,
  });
}

/// Service transaksi & tagihan (peran Staf).
///
/// Endpoint (routes/api.php, prefix /staf):
///   GET   /transaksi               index   (paginate; ?page=&cari=&status=&metode_bayar=)
///   POST  /transaksi               store   (body: kunjungan_id, metode_bayar, catatan?)
///   GET   /transaksi/{id}          show    (header + rincian)
///   PATCH /transaksi/{id}/batal    batal
///   GET   /tagihan                 tagihan menunggu pembayaran (kunjungan belum dibayar)
///
/// Tanpa edit / hapus: transaksi hanya bisa dibatalkan.
/// Semua error dilempar sebagai [ApiException].
class StafTransaksiService {
  final ApiClient _api = ApiClient();

  // ---------------------------------------------------------------------------
  // DAFTAR
  // ---------------------------------------------------------------------------

  /// Daftar transaksi berhalaman, sudah berupa [TransaksiModel].
  Future<ApiPage<TransaksiModel>> ambilSemua({
    int halaman = 1,
    String? cari,
    String? status,
    String? metodeBayar,
  }) {
    final Map<String, dynamic> query = {'page': halaman};
    if (cari != null && cari.isNotEmpty) {
      query['cari'] = cari;
    }
    if (status != null && status.isNotEmpty) {
      query['status'] = status;
    }
    if (metodeBayar != null && metodeBayar.isNotEmpty) {
      query['metode_bayar'] = metodeBayar;
    }

    return _api.getPage<TransaksiModel>(
      '/staf/transaksi',
      TransaksiModel.fromJson,
      query: query,
    );
  }

  // ---------------------------------------------------------------------------
  // DETAIL
  // ---------------------------------------------------------------------------

  /// Detail satu transaksi beserta rincian item.
  ///
  /// Bentuk respons yang dibaca (kunci cadangan ikut ditangani):
  ///   { "data": { ...kolom transaksi...,
  ///               "nama_pasien": "...", "nama_kasir": "...",
  ///               "rincian": [ ...kolom detail_transaksi... ] } }
  /// Rincian juga dicari di kunci 'detail_transaksi' / 'detail'.
  Future<TransaksiDetailResult> ambilDetail(String id) async {
    final dynamic json = await _api.get('/staf/transaksi/${Uri.encodeComponent(id)}');
    final Map<String, dynamic> isi = _keMap(ApiClient.ambilData(json));

    if (isi.isEmpty) {
      throw const ApiException(
        statusCode: 404,
        pesan: 'Transaksi tidak ditemukan.',
      );
    }

    // Rincian
    final List<DetailTransaksiModel> rincian = [];
    dynamic mentah = isi['rincian'] ?? isi['detail_transaksi'] ?? isi['detail'];
    if (mentah is List) {
      for (final item in mentah) {
        if (item is Map) {
          rincian.add(DetailTransaksiModel.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }

    return TransaksiDetailResult(
      transaksi: TransaksiModel.fromJson(isi),
      rincian: rincian,
      namaPasien: _bacaNamaPasien(isi),
      namaKasir: _bacaNamaKasir(isi),
    );
  }

  // ---------------------------------------------------------------------------
  // TAGIHAN
  // ---------------------------------------------------------------------------

  /// Tagihan yang menunggu pembayaran. Tidak ada model untuk tagihan, jadi
  /// dikembalikan sebagai JSON mentah (dibaca view create.dart).
  /// Mendukung respons berhalaman ({"data": [...]}) maupun daftar langsung.
  Future<List<Map<String, dynamic>>> ambilTagihan() async {
    final dynamic json = await _api.get(
      '/staf/tagihan',
      query: {'per_page': 100},
    );

    dynamic daftar = json;
    if (json is Map && json.containsKey('data')) {
      daftar = json['data'];
    }

    final List<Map<String, dynamic>> hasil = [];
    if (daftar is List) {
      for (final item in daftar) {
        if (item is Map) {
          hasil.add(Map<String, dynamic>.from(item));
        }
      }
    }
    return hasil;
  }

  // ---------------------------------------------------------------------------
  // TULIS
  // ---------------------------------------------------------------------------

  /// Catat pembayaran. [data]: { kunjungan_id, metode_bayar, catatan? }.
  /// dicatat_oleh diambil server dari token; total dihitung server.
  Future<TransaksiModel> simpan(Map<String, dynamic> data) async {
    final dynamic json = await _api.post('/staf/transaksi', data: data);
    return TransaksiModel.fromJson(_keMap(ApiClient.ambilData(json)));
  }

  /// Batalkan transaksi (lunas -> batal). Tidak bisa diurungkan.
  Future<void> batalkan(Object id) async {
    await _api.patch('/staf/transaksi/${Uri.encodeComponent(id.toString())}/batal');
  }

  // ---------------------------------------------------------------------------
  // FUNGSI BANTU
  // ---------------------------------------------------------------------------

  String? _bacaNamaPasien(Map<String, dynamic> isi) {
    if (isi['nama_pasien'] is String) {
      return isi['nama_pasien'] as String;
    }
    final dynamic kunjungan = isi['kunjungan'];
    if (kunjungan is Map && kunjungan['pasien'] is Map) {
      final dynamic nama = (kunjungan['pasien'] as Map)['nama'];
      if (nama is String) {
        return nama;
      }
    }
    return null;
  }

  String? _bacaNamaKasir(Map<String, dynamic> isi) {
    if (isi['nama_kasir'] is String) {
      return isi['nama_kasir'] as String;
    }
    final dynamic kasir = isi['kasir'] ?? isi['pengguna'];
    if (kasir is Map && kasir['nama'] is String) {
      return kasir['nama'] as String;
    }
    return null;
  }

  Map<String, dynamic> _keMap(dynamic nilai) {
    if (nilai is Map) {
      return Map<String, dynamic>.from(nilai);
    }
    return <String, dynamic>{};
  }
}