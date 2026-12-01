import '../api_client.dart';

// =============================================================================
// MODEL DATA DASHBOARD OWNER (hasil GET /owner/dashboard?periode=7|30)
// =============================================================================
//
// Bentuk JSON yang diharapkan dari Owner\DashboardController::index
// (sesuaikan kunci di fromJson bila controller Anda berbeda):
//
// {
//   "data": {
//     "pendapatan_hari_ini": 1250000,
//     "perubahan_pendapatan": 12.5,          // persen vs kemarin, boleh null
//     "kunjungan_hari_ini": 18,
//     "kunjungan_selesai": 11,
//     "pasien_baru_bulan_ini": 23,
//     "jumlah_obat_menipis": 4,
//     "tren_pendapatan":  [{"label": "25 Nov", "nilai": 900000}, ...],
//     "tren_kunjungan":   [{"label": "25 Nov", "nilai": 14}, ...],
//     "kunjungan_per_layanan": [{"label": "Pemeriksaan Umum", "nilai": 40}, ...],
//     "metode_bayar":          [{"label": "Tunai", "nilai": 30}, ...],
//     "transaksi_terbaru": [{"no_transaksi": "TRX-001", "nama_pasien": "Siti",
//                            "metode_bayar": "tunai", "status": "lunas",
//                            "total": 150000, "waktu_bayar": "2026-12-01 10:15:00"}],
//     "obat_menipis": [{"nama_obat": "Paracetamol", "stok": 3, "satuan": "strip"}]
//   }
// }

/// Satu pasangan nama + angka (untuk pie chart).
class OwnerKategori {
  final String label;
  final double nilai;

  const OwnerKategori(this.label, this.nilai);
}

class OwnerTransaksiTerbaru {
  final String noTransaksi;
  final String namaPasien;
  final String metodeBayar; // tunai / transfer / qris
  final String status; // lunas / batal
  final double total;
  final DateTime? waktuBayar;

  const OwnerTransaksiTerbaru({
    required this.noTransaksi,
    required this.namaPasien,
    required this.metodeBayar,
    required this.status,
    required this.total,
    this.waktuBayar,
  });

  factory OwnerTransaksiTerbaru.fromJson(Map<String, dynamic> j) {
    return OwnerTransaksiTerbaru(
      noTransaksi: _teks(j['no_transaksi']),
      namaPasien: _teks(j['nama_pasien']),
      metodeBayar: _teks(j['metode_bayar']).toLowerCase(),
      status: _teks(j['status']).toLowerCase(),
      total: _desimal(j['total']),
      waktuBayar: DateTime.tryParse(_teks(j['waktu_bayar']).replaceFirst(' ', 'T')),
    );
  }
}

class OwnerObatMenipis {
  final String namaObat;
  final int stok;
  final String satuan;

  const OwnerObatMenipis({
    required this.namaObat,
    required this.stok,
    this.satuan = '',
  });

  factory OwnerObatMenipis.fromJson(Map<String, dynamic> j) {
    return OwnerObatMenipis(
      namaObat: _teks(j['nama_obat']),
      stok: _bulat(j['stok']),
      satuan: _teks(j['satuan']),
    );
  }
}

class OwnerDashboardData {
  final double pendapatanHariIni;
  final double? perubahanPendapatan; // persen vs kemarin
  final int kunjunganHariIni;
  final int kunjunganSelesai;
  final int pasienBaruBulanIni;
  final int jumlahObatMenipis;

  final List<String> trenLabel;
  final List<double> trenPendapatan;
  final List<String> kunjunganLabel;
  final List<double> kunjunganNilai;

  final List<OwnerKategori> kunjunganPerLayanan;
  final List<OwnerKategori> metodeBayar;
  final List<OwnerTransaksiTerbaru> transaksiTerbaru;
  final List<OwnerObatMenipis> obatMenipis;

  const OwnerDashboardData({
    this.pendapatanHariIni = 0,
    this.perubahanPendapatan,
    this.kunjunganHariIni = 0,
    this.kunjunganSelesai = 0,
    this.pasienBaruBulanIni = 0,
    this.jumlahObatMenipis = 0,
    this.trenLabel = const [],
    this.trenPendapatan = const [],
    this.kunjunganLabel = const [],
    this.kunjunganNilai = const [],
    this.kunjunganPerLayanan = const [],
    this.metodeBayar = const [],
    this.transaksiTerbaru = const [],
    this.obatMenipis = const [],
  });

  factory OwnerDashboardData.fromJson(Map<String, dynamic> j) {
    final tren = _daftarMap(j['tren_pendapatan']);
    final kunjungan = _daftarMap(j['tren_kunjungan']);

    return OwnerDashboardData(
      pendapatanHariIni: _desimal(j['pendapatan_hari_ini']),
      perubahanPendapatan: j['perubahan_pendapatan'] == null
          ? null
          : _desimal(j['perubahan_pendapatan']),
      kunjunganHariIni: _bulat(j['kunjungan_hari_ini']),
      kunjunganSelesai: _bulat(j['kunjungan_selesai']),
      pasienBaruBulanIni: _bulat(j['pasien_baru_bulan_ini']),
      jumlahObatMenipis: _bulat(j['jumlah_obat_menipis']),
      trenLabel: [for (final m in tren) _teks(m['label'])],
      trenPendapatan: [for (final m in tren) _desimal(m['nilai'])],
      kunjunganLabel: [for (final m in kunjungan) _teks(m['label'])],
      kunjunganNilai: [for (final m in kunjungan) _desimal(m['nilai'])],
      kunjunganPerLayanan: [
        for (final m in _daftarMap(j['kunjungan_per_layanan']))
          OwnerKategori(_teks(m['label']), _desimal(m['nilai'])),
      ],
      metodeBayar: [
        for (final m in _daftarMap(j['metode_bayar']))
          OwnerKategori(_teks(m['label']), _desimal(m['nilai'])),
      ],
      transaksiTerbaru: [
        for (final m in _daftarMap(j['transaksi_terbaru']))
          OwnerTransaksiTerbaru.fromJson(m),
      ],
      obatMenipis: [
        for (final m in _daftarMap(j['obat_menipis']))
          OwnerObatMenipis.fromJson(m),
      ],
    );
  }
}

// ---- Fungsi bantu parsing (tahan terhadap null / tipe tidak terduga)

String _teks(dynamic v) => v == null ? '' : v.toString();

double _desimal(dynamic v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? 0;
  return 0;
}

int _bulat(dynamic v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? 0;
  return 0;
}

List<Map<String, dynamic>> _daftarMap(dynamic v) {
  final List<Map<String, dynamic>> hasil = [];
  if (v is List) {
    for (final item in v) {
      if (item is Map) {
        hasil.add(Map<String, dynamic>.from(item));
      }
    }
  }
  return hasil;
}

// =============================================================================
// SERVICE
// =============================================================================

class OwnerDashboardService {
  final ApiClient _api = ApiClient();

  /// [periode] = jumlah hari untuk grafik tren (7 atau 30).
  /// Melempar [ApiException] bila gagal.
  Future<OwnerDashboardData> ambil({int periode = 7}) async {
    final dynamic json = await _api.get(
      '/owner/dashboard',
      query: {'periode': periode},
    );

    final dynamic isi = ApiClient.ambilData(json);
    final Map<String, dynamic> peta =
        isi is Map ? Map<String, dynamic>.from(isi) : <String, dynamic>{};

    return OwnerDashboardData.fromJson(peta);
  }
}