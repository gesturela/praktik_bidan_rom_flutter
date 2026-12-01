import '../../models/detail_transaksi_model.dart';
import '../../models/transaksi_model.dart';
import '../api_client.dart';

/// Ringkasan angka untuk 4 kartu KPI di halaman daftar transaksi.
class RingkasanTransaksi {
  final int jumlahLunas;
  final int jumlahBatal;
  final num totalPendapatan; // hanya transaksi berstatus 'lunas'

  const RingkasanTransaksi({
    required this.jumlahLunas,
    required this.jumlahBatal,
    required this.totalPendapatan,
  });
}

/// Hasil daftar transaksi: halaman data + ringkasan.
class HasilDaftarTransaksi {
  final ApiPage<TransaksiModel> halaman;
  final RingkasanTransaksi ringkasan;

  const HasilDaftarTransaksi({required this.halaman, required this.ringkasan});
}

/// Hasil satu transaksi: header + baris detail_transaksi.
class HasilDetailTransaksi {
  final TransaksiModel transaksi;
  final List<DetailTransaksiModel> item;

  const HasilDetailTransaksi({required this.transaksi, required this.item});
}

/// Akses API transaksi untuk peran Admin (HANYA BACA).
///
/// Endpoint (routes/api.php, prefix /admin, role.filter:admin):
///   GET /admin/transaksi        -> index  (?page=&search=&status=&metode_bayar=)
///   GET /admin/transaksi/{id}   -> show   ({"data": {..., "detail": [...]}})
///
/// Admin tidak punya store / update / destroy / batal untuk transaksi.
class TransaksiService {
  final ApiClient _api = ApiClient();

  static const String _dasar = '/admin/transaksi';

  /// Mengambil satu halaman daftar transaksi + ringkasan KPI.
  ///
  /// Ringkasan dibaca dari kunci 'ringkasan' di respons bila server
  /// mengirimnya (disarankan, supaya angka mencakup SEMUA data sesuai filter,
  /// bukan hanya halaman ini):
  ///   {
  ///     "data": [...], "meta": {...},
  ///     "ringkasan": { "jumlah_lunas": 12, "jumlah_batal": 1, "total_pendapatan": "3500000.00" }
  ///   }
  /// Jika tidak ada, ringkasan dihitung dari data halaman yang sedang tampil.
  Future<HasilDaftarTransaksi> ambilSemua({
    Map<String, dynamic>? query,
  }) async {
    final dynamic json = await _api.get(_dasar, query: query);
    final Map<String, dynamic> isi = _keMap(json);

    final ApiPage<TransaksiModel> halaman =
        ApiPage<TransaksiModel>.fromJson(isi, TransaksiModel.fromJson);

    return HasilDaftarTransaksi(
      halaman: halaman,
      ringkasan: _bacaRingkasan(isi, halaman),
    );
  }

  /// Mengambil satu transaksi beserta rincian itemnya.
  /// Melempar ApiException (404 bila tidak ditemukan).
  Future<HasilDetailTransaksi> ambilSatu(String id) async {
    final dynamic json =
        await _api.get('$_dasar/${Uri.encodeComponent(id)}');
    final Map<String, dynamic> data = _keMap(ApiClient.ambilData(json));

    final List<DetailTransaksiModel> item = [];
    final dynamic mentah = data['detail'];
    if (mentah is List) {
      for (final baris in mentah) {
        item.add(DetailTransaksiModel.fromJson(_keMap(baris)));
      }
    }

    return HasilDetailTransaksi(
      transaksi: TransaksiModel.fromJson(data),
      item: item,
    );
  }

  // ---------------------------------------------------------------------------
  // FUNGSI BANTU
  // ---------------------------------------------------------------------------

  RingkasanTransaksi _bacaRingkasan(
    Map<String, dynamic> isi,
    ApiPage<TransaksiModel> halaman,
  ) {
    // Boleh di root atau di dalam 'meta'.
    dynamic mentah = isi['ringkasan'];
    if (mentah == null && isi['meta'] is Map) {
      mentah = (isi['meta'] as Map)['ringkasan'];
    }

    if (mentah is Map) {
      final Map<String, dynamic> r = Map<String, dynamic>.from(mentah);
      return RingkasanTransaksi(
        jumlahLunas: _keInt(r['jumlah_lunas']),
        jumlahBatal: _keInt(r['jumlah_batal']),
        totalPendapatan: _keNum(r['total_pendapatan']),
      );
    }

    // Cadangan: hitung dari data halaman ini.
    int lunas = 0;
    int batal = 0;
    num pendapatan = 0;
    for (final t in halaman.data) {
      if (t.status == 'lunas') {
        lunas++;
        pendapatan += t.total;
      } else if (t.status == 'batal') {
        batal++;
      }
    }
    return RingkasanTransaksi(
      jumlahLunas: lunas,
      jumlahBatal: batal,
      totalPendapatan: pendapatan,
    );
  }

  /// Laravel mengirim decimal sebagai String ("150000.00"), jadi dikonversi aman.
  num _keNum(dynamic nilai) {
    if (nilai is num) {
      return nilai;
    }
    if (nilai is String) {
      return num.tryParse(nilai) ?? 0;
    }
    return 0;
  }

  int _keInt(dynamic nilai) => _keNum(nilai).toInt();

  Map<String, dynamic> _keMap(dynamic nilai) {
    if (nilai is Map) {
      return Map<String, dynamic>.from(nilai);
    }
    return <String, dynamic>{};
  }
}