import '../../models/detail_pembelian_obat_model.dart';
import '../../models/pembelian_obat_model.dart';
import '../api_client.dart';
import '../api_exception.dart';

// =============================================================================
// SERVICE: PEMBELIAN OBAT (PERAN STAF)
// =============================================================================
//
// Endpoint (lihat routes/api.php, prefix /staf):
//   GET    /staf/pembelian-obat?page=&cari=&dari=&sampai=   index (paginate)
//   POST   /staf/pembelian-obat                             store
//   GET    /staf/pembelian-obat/{id}                        show
//   PUT    /staf/pembelian-obat/{id}                        update
//   DELETE /staf/pembelian-obat/{id}                        destroy (409 bila stok terpakai)
//
// Tabel `detail_pembelian_obat` tidak punya route sendiri: dikirim dan dibaca
// bersama header `pembelian_obat` lewat kunci `detail`.
//
// MODEL
// Hanya memakai model yang sudah ada (PembelianObatModel dan
// DetailPembelianObatModel); tidak ada model baru. Kedua model hanya berisi
// kolom tabel, sedangkan endpoint juga bisa mengirim kolom hasil join /
// agregasi (nama supplier, nama pencatat, total, jumlah item). Data tambahan
// itu dikembalikan apa adanya sebagai `mentah` (Map) agar view model yang
// membacanya.
//
// ASUMSI BENTUK RESPONS (sesuaikan bila controller Laravel berbeda):
//   index : paginate Laravel; tiap baris boleh membawa `nama_supplier`,
//           `nama_pencatat`, `jumlah_item`, `total_harga`.
//           Ringkasan KPI (opsional) di kunci `ringkasan` (root atau `meta`):
//             { jumlah_bulan_ini, nilai_bulan_ini, pembelian_terakhir }
//   show  : {"data": { ...kolom pembelian_obat..., "detail": [ ... ] }}
//           tiap detail: kolom detail_pembelian_obat (+ `nama_obat` bila ada).

/// Hasil index: halaman data + data mentah tiap baris + ringkasan KPI.
typedef HasilDaftarPembelian = ({
  ApiPage<PembelianObatModel> halaman,
  List<Map<String, dynamic>> mentah,
  Map<String, dynamic> ringkasan,
});

/// Hasil show: header + daftar detail + data mentah header.
typedef HasilDetailPembelian = ({
  PembelianObatModel header,
  List<DetailPembelianObatModel> detail,
  Map<String, dynamic> mentah,
});

class PembelianObatService {
  final ApiClient _api = ApiClient();

  static const String _dasar = '/staf/pembelian-obat';

  // ---------------------------------------------------------------------------
  // INDEX
  // ---------------------------------------------------------------------------

  /// Daftar pembelian berhalaman. [cari] mencari no. faktur / nama supplier.
  /// [dari] dan [sampai] memfilter tanggal faktur.
  Future<HasilDaftarPembelian> ambilSemua({
    int halaman = 1,
    String cari = '',
    DateTime? dari,
    DateTime? sampai,
  }) async {
    final Map<String, dynamic> query = {'page': halaman};
    if (cari.trim().isNotEmpty) {
      query['cari'] = cari.trim();
    }
    if (dari != null) {
      query['dari'] = _tanggalApi(dari);
    }
    if (sampai != null) {
      query['sampai'] = _tanggalApi(sampai);
    }

    final dynamic json = await _api.get(_dasar, query: query);
    final Map<String, dynamic> isi = _keMap(json);

    final ApiPage<PembelianObatModel> hasil =
        ApiPage<PembelianObatModel>.fromJson(isi, PembelianObatModel.fromJson);

    // Ringkasan KPI boleh di root atau di dalam 'meta'.
    Map<String, dynamic> ringkasan = _keMap(isi['ringkasan']);
    if (ringkasan.isEmpty) {
      ringkasan = _keMap(_keMap(isi['meta'])['ringkasan']);
    }

    return (
      halaman: hasil,
      mentah: _daftarMap(isi['data']),
      ringkasan: ringkasan,
    );
  }

  // ---------------------------------------------------------------------------
  // SHOW
  // ---------------------------------------------------------------------------

  /// Satu pembelian beserta item obatnya.
  Future<HasilDetailPembelian> ambil(int id) async {
    final dynamic json = await _api.get('$_dasar/$id');
    final Map<String, dynamic> mentah = _keMap(ApiClient.ambilData(json));

    if (mentah.isEmpty) {
      throw const ApiException(
        statusCode: 404,
        pesan: 'Data pembelian tidak ditemukan.',
      );
    }

    final List<DetailPembelianObatModel> detail = [];
    for (final baris in ambilDetailMentah(mentah)) {
      // Pastikan kolom pembelian_id ada (model mewajibkannya).
      final Map<String, dynamic> salinan = Map<String, dynamic>.from(baris);
      salinan.putIfAbsent('pembelian_id', () => mentah['id']);
      detail.add(DetailPembelianObatModel.fromJson(salinan));
    }

    return (
      header: PembelianObatModel.fromJson(mentah),
      detail: detail,
      mentah: mentah,
    );
  }

  // ---------------------------------------------------------------------------
  // STORE / UPDATE / DESTROY
  // ---------------------------------------------------------------------------

  /// Menambah pembelian. [data]: supplier_id, no_faktur, tanggal, catatan,
  /// detail[{obat_id, jumlah, harga_beli}]. `dicatat_oleh` diisi server.
  /// Melempar [ApiException] (422 validasi, dst.).
  Future<void> tambah(Map<String, dynamic> data) async {
    await _api.post(_dasar, data: data);
  }

  /// Mengubah pembelian. `detail` = daftar lengkap item terbaru.
  Future<void> ubah(int id, Map<String, dynamic> data) async {
    await _api.put('$_dasar/$id', data: data);
  }

  /// Menghapus pembelian. 409 bila stok hasil pembelian ini sudah terpakai.
  Future<void> hapus(int id) async {
    await _api.delete('$_dasar/$id');
  }

  // ---------------------------------------------------------------------------
  // FUNGSI BANTU
  // ---------------------------------------------------------------------------

  /// Mengambil daftar item dari data mentah header. Boleh juga dipakai view
  /// model untuk membaca kolom tambahan (mis. `nama_obat`).
  static List<Map<String, dynamic>> ambilDetailMentah(Map<String, dynamic> header) {
    for (final String kunci in const ['detail', 'detail_pembelian_obat', 'items']) {
      final dynamic nilai = header[kunci];
      if (nilai is List) {
        return _daftarMap(nilai);
      }
    }
    return <Map<String, dynamic>>[];
  }

  static List<Map<String, dynamic>> _daftarMap(dynamic nilai) {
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

  static Map<String, dynamic> _keMap(dynamic nilai) {
    if (nilai is Map) {
      return Map<String, dynamic>.from(nilai);
    }
    return <String, dynamic>{};
  }

  /// DateTime -> "2026-12-02".
  static String _tanggalApi(DateTime tgl) {
    final String bulan = tgl.month.toString().padLeft(2, '0');
    final String hari = tgl.day.toString().padLeft(2, '0');
    return '${tgl.year}-$bulan-$hari';
  }
}