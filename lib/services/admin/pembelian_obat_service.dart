import '../../models/detail_pembelian_obat_model.dart';
import '../../models/pembelian_obat_model.dart';
import '../api_client.dart';
import '../api_exception.dart';

// =============================================================================
// FUNGSI BANTU
// =============================================================================

/// Laravel sering mengirim decimal sebagai teks ("1500000.00"); ditangani di sini.
double? _keDouble(dynamic nilai) {
  if (nilai is num) {
    return nilai.toDouble();
  }
  if (nilai is String) {
    return double.tryParse(nilai);
  }
  return null;
}

/// Teks apa adanya, atau null bila nilainya null.
String? _keTeks(dynamic nilai) => nilai?.toString();

/// Mengubah dynamic menjadi Map<String, dynamic>.
Map<String, dynamic> _keMap(dynamic nilai) {
  if (nilai is Map) {
    return Map<String, dynamic>.from(nilai);
  }
  return <String, dynamic>{};
}

// =============================================================================
// KELAS TAMPILAN (membungkus model tabel + kolom tambahan dari API)
// =============================================================================
//
// PembelianObatModel & DetailPembelianObatModel adalah cerminan tabel database
// dan TIDAK diubah. Kolom hasil join / hitungan dari API (nama supplier, nama
// pencatat, total, nama obat) dibawa oleh dua kelas di bawah ini.

/// Satu faktur pembelian untuk ditampilkan.
/// Kolom tabel dibaca lewat [pembelian]; sisanya dari join/hitungan di API.
class PembelianObatTampil {
  final PembelianObatModel pembelian;

  final String? namaSupplier; // join supplier
  final String? noHpSupplier; // join supplier (hanya di show)
  final String? alamatSupplier; // join supplier (hanya di show)
  final String? namaPencatat; // join pengguna (dicatat_oleh)
  final double? total; // SUM(jumlah x harga_beli) dari detail

  const PembelianObatTampil({
    required this.pembelian,
    this.namaSupplier,
    this.noHpSupplier,
    this.alamatSupplier,
    this.namaPencatat,
    this.total,
  });

  // Jalan pintas ke kolom tabel agar view tidak perlu menulis `.pembelian.`
  int get id => pembelian.id;
  String? get noFaktur => pembelian.noFaktur;
  DateTime get tanggal => pembelian.tanggal;
  String? get catatan => pembelian.catatan;

  /// Dipakai ApiPage.fromJson dan ambilSatu().
  factory PembelianObatTampil.dariJson(Map<String, dynamic> json) {
    return PembelianObatTampil(
      pembelian: PembelianObatModel.fromJson(json),
      namaSupplier: _keTeks(json['nama_supplier']),
      noHpSupplier: _keTeks(json['no_hp_supplier']),
      alamatSupplier: _keTeks(json['alamat_supplier']),
      namaPencatat: _keTeks(json['nama_pencatat']),
      total: _keDouble(json['total']),
    );
  }
}

/// Satu baris obat pada faktur (detail_pembelian_obat + nama obat).
class ObatDibeli {
  final DetailPembelianObatModel detail;

  final String? namaObat; // join obat

  const ObatDibeli({required this.detail, this.namaObat});

  // Jalan pintas ke kolom tabel.
  num get jumlah => detail.jumlah;
  num get hargaBeli => detail.hargaBeli;

  factory ObatDibeli.dariJson(Map<String, dynamic> json) {
    return ObatDibeli(
      detail: DetailPembelianObatModel.fromJson(json),
      namaObat: _keTeks(json['nama_obat']),
    );
  }
}

// =============================================================================
// HASIL SERVICE
// =============================================================================

/// Angka ringkasan untuk kartu KPI di halaman index.
/// Setiap nilai null = API tidak mengirimnya (view model akan menghitung
/// perkiraan dari data halaman yang sedang dimuat).
class RingkasanPembelian {
  final int? jumlahBulanIni;
  final double? totalNilai;
  final double? nilaiTertinggi;

  const RingkasanPembelian({
    this.jumlahBulanIni,
    this.totalNilai,
    this.nilaiTertinggi,
  });
}

/// Hasil daftar: satu halaman data + ringkasan KPI.
class DaftarPembelianObat {
  final ApiPage<PembelianObatTampil> halaman;
  final RingkasanPembelian ringkasan;

  const DaftarPembelianObat({
    required this.halaman,
    required this.ringkasan,
  });
}

/// Hasil detail: header faktur + baris obat yang dibeli.
class RincianPembelianObat {
  final PembelianObatTampil pembelian;
  final List<ObatDibeli> item;

  const RincianPembelianObat({
    required this.pembelian,
    required this.item,
  });
}

// =============================================================================
// SERVICE
// =============================================================================

/// Pembelian obat untuk peran Admin (READ-ONLY: index & show).
///
/// Endpoint (lihat routes/api.php):
///   GET /admin/pembelian-obat?page=1&search=...   daftar berhalaman
///   GET /admin/pembelian-obat/{id}                satu faktur + detailnya
///
/// ---------------------------------------------------------------------------
/// BENTUK JSON (sesuai Admin\PembelianObatController)
/// ---------------------------------------------------------------------------
/// Index (paginate):
///   {
///     "data": [ { id, supplier_id, dicatat_oleh, no_faktur, tanggal, catatan,
///                 nama_supplier, nama_pencatat, total }, ... ],
///     "current_page", "last_page", "per_page", "total",
///     "ringkasan": { jumlah_bulan_ini, total_nilai, nilai_tertinggi }
///   }
///
/// Show:
///   {
///     "data": { ...kolom yang sama..., no_hp_supplier, alamat_supplier,
///               "detail": [ { pembelian_id, obat_id, nama_obat, jumlah, harga_beli } ] }
///   }
class PembelianObatService {
  final ApiClient _api = ApiClient();

  static const String _path = '/admin/pembelian-obat';

  /// Nama parameter pencarian di API. Ubah di sini bila controller memakai nama lain.
  static const String _paramCari = 'search';

  /// Mengambil satu halaman daftar pembelian. Melempar [ApiException] bila gagal.
  Future<DaftarPembelianObat> ambilSemua({
    int halaman = 1,
    String? cari,
  }) async {
    final Map<String, dynamic> query = {'page': halaman};
    final String kata = (cari ?? '').trim();
    if (kata.isNotEmpty) {
      query[_paramCari] = kata;
    }

    final dynamic json = await _api.get(_path, query: query);
    if (json is! Map) {
      throw const ApiException(
        pesan: 'Respons daftar pembelian dari server tidak sesuai. '
            'Hubungi administrator.',
      );
    }

    final Map<String, dynamic> isi = _keMap(json);

    return DaftarPembelianObat(
      halaman: ApiPage<PembelianObatTampil>.fromJson(
        isi,
        PembelianObatTampil.dariJson,
      ),
      ringkasan: _bacaRingkasan(isi),
    );
  }

  /// Mengambil satu faktur beserta detail obatnya.
  /// Melempar [ApiException] (404 bila faktur tidak ada).
  Future<RincianPembelianObat> ambilSatu(int id) async {
    final dynamic json = await _api.get('$_path/$id');
    final Map<String, dynamic> isi = _keMap(ApiClient.ambilData(json));

    if (isi.isEmpty) {
      throw const ApiException(
        pesan: 'Respons detail pembelian dari server tidak sesuai. '
            'Hubungi administrator.',
      );
    }

    // Detail dikirim bersama header (tabel detail_pembelian_obat tidak punya route).
    final dynamic mentah = isi['detail'] ?? isi['detail_pembelian_obat'];
    final List<ObatDibeli> item = [];
    if (mentah is List) {
      for (final baris in mentah) {
        if (baris is Map) {
          item.add(ObatDibeli.dariJson(Map<String, dynamic>.from(baris)));
        }
      }
    }

    return RincianPembelianObat(
      pembelian: PembelianObatTampil.dariJson(isi),
      item: item,
    );
  }

  // ---------------------------------------------------------------------------
  // FUNGSI BANTU
  // ---------------------------------------------------------------------------

  /// Membaca blok 'ringkasan' (di root atau di dalam 'meta'). Boleh tidak ada.
  RingkasanPembelian _bacaRingkasan(Map<String, dynamic> isi) {
    dynamic mentah = isi['ringkasan'];
    if (mentah == null && isi['meta'] is Map) {
      mentah = (isi['meta'] as Map)['ringkasan'];
    }
    if (mentah is! Map) {
      return const RingkasanPembelian();
    }

    final Map<String, dynamic> r = _keMap(mentah);
    final double? bulanIni = _keDouble(r['jumlah_bulan_ini']);

    return RingkasanPembelian(
      jumlahBulanIni: bulanIni?.round(),
      totalNilai: _keDouble(r['total_nilai']),
      nilaiTertinggi: _keDouble(r['nilai_tertinggi']),
    );
  }
}