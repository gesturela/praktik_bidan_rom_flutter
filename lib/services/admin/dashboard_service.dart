import '../api_client.dart';

// =============================================================================
// MODEL DATA DASHBOARD
// =============================================================================
// Model dashboard tidak sama dengan tabel mana pun (hasil gabungan beberapa
// tabel), jadi didefinisikan di sini, bukan di folder models/.
// View memakainya lewat export di admin/dashboard_view_model.dart.

/// Satu irisan data proporsi (untuk pie chart). Contoh: Tunai = 12.
class ItemProporsi {
  final String label;
  final double nilai;

  const ItemProporsi(this.label, this.nilai);
}

/// Satu baris "Kunjungan Terbaru".
class KunjunganRingkas {
  final String id;
  final int noAntrian;
  final String namaPasien;

  /// menunggu | dipanggil | diperiksa | selesai | batal
  final String status;
  final DateTime? tanggal;

  const KunjunganRingkas({
    required this.id,
    required this.noAntrian,
    required this.namaPasien,
    required this.status,
    this.tanggal,
  });

  factory KunjunganRingkas.dariJson(Map<String, dynamic> json) {
    return KunjunganRingkas(
      id: _keTeks(json['id']),
      noAntrian: _keInt(json['no_antrian']),
      namaPasien: _keTeks(json['nama_pasien'], cadangan: '-'),
      status: _keTeks(json['status']).toLowerCase(),
      tanggal: DateTime.tryParse(_keTeks(json['tanggal'])),
    );
  }
}

/// Satu baris "Stok Obat Menipis".
class StokMenipisItem {
  final String id;
  final String namaObat;
  final int stok;

  const StokMenipisItem({
    required this.id,
    required this.namaObat,
    required this.stok,
  });

  factory StokMenipisItem.dariJson(Map<String, dynamic> json) {
    return StokMenipisItem(
      id: _keTeks(json['id']),
      namaObat: _keTeks(json['nama_obat'], cadangan: '-'),
      stok: _keInt(json['stok']),
    );
  }
}

/// Seluruh data halaman dashboard admin. Semua nilai punya bawaan (0 / kosong)
/// sehingga view tidak perlu memeriksa null.
class AdminDashboardData {
  // ---- KPI
  final int totalPasien;
  final int penggunaAktif;
  final int obatStokMenipis;
  final int kunjunganHariIni;
  final int antrianAktif;
  final int pasienBaruBulanIni;
  final int kehamilanAktif;
  final double pendapatanHariIni;

  // ---- Grafik (labelHari sama panjang dengan kunjunganHarian & pendapatanHarian)
  final List<String> labelHari;
  final List<double> kunjunganHarian;
  final List<double> pendapatanHarian;
  final List<ItemProporsi> metodeBayar;
  final List<ItemProporsi> statusKunjungan;

  // ---- Daftar
  final List<KunjunganRingkas> kunjunganTerbaru;
  final List<StokMenipisItem> stokMenipis;

  const AdminDashboardData({
    this.totalPasien = 0,
    this.penggunaAktif = 0,
    this.obatStokMenipis = 0,
    this.kunjunganHariIni = 0,
    this.antrianAktif = 0,
    this.pasienBaruBulanIni = 0,
    this.kehamilanAktif = 0,
    this.pendapatanHariIni = 0,
    this.labelHari = const [],
    this.kunjunganHarian = const [],
    this.pendapatanHarian = const [],
    this.metodeBayar = const [],
    this.statusKunjungan = const [],
    this.kunjunganTerbaru = const [],
    this.stokMenipis = const [],
  });

  /// Bentuk JSON yang diharapkan (isi `data` dari GET /admin/dashboard).
  /// Kunci boleh diletakkan di root, atau dikelompokkan di "ringkasan" / "grafik".
  ///
  /// {
  ///   "ringkasan": {
  ///     "total_pasien": 120, "pengguna_aktif": 6, "obat_stok_menipis": 3,
  ///     "kunjungan_hari_ini": 14, "antrian_aktif": 4,
  ///     "pasien_baru_bulan_ini": 9, "kehamilan_aktif": 11,
  ///     "pendapatan_hari_ini": 1250000
  ///   },
  ///   "grafik": {
  ///     "label_hari": ["2026-11-15", ..., "2026-11-21"],
  ///     "kunjungan_harian": [3, 5, 4, 6, 2, 7, 14],
  ///     "pendapatan_harian": [150000, 200000, ...],
  ///     "metode_bayar": [{"label": "tunai", "jumlah": 12}, ...],
  ///     "status_kunjungan": [{"label": "selesai", "jumlah": 30}, ...]
  ///   },
  ///   "kunjungan_terbaru": [
  ///     {"id": 1, "no_antrian": 3, "nama_pasien": "...", "status": "menunggu",
  ///      "tanggal": "2026-11-21"}
  ///   ],
  ///   "stok_menipis": [{"id": 5, "nama_obat": "Paracetamol", "stok": 2}]
  /// }
  ///
  /// "metode_bayar" / "status_kunjungan" boleh juga berupa peta
  /// {"tunai": 12, "qris": 8}. Angka desimal dalam bentuk teks ("150000.00")
  /// ikut dibaca.
  factory AdminDashboardData.dariJson(Map<String, dynamic> json) {
    // Gabungkan kelompok "ringkasan" & "grafik" ke satu peta pencarian.
    final Map<String, dynamic> s = {};
    for (final kelompok in ['ringkasan', 'grafik']) {
      final dynamic isi = json[kelompok];
      if (isi is Map) {
        s.addAll(Map<String, dynamic>.from(isi));
      }
    }
    s.addAll(json); // kunci di root didahulukan

    final List<KunjunganRingkas> kunjungan = [];
    for (final item in _keDaftarMap(s['kunjungan_terbaru'])) {
      kunjungan.add(KunjunganRingkas.dariJson(item));
    }

    final List<StokMenipisItem> stok = [];
    for (final item in _keDaftarMap(s['stok_menipis'])) {
      stok.add(StokMenipisItem.dariJson(item));
    }

    final List<String> label = [];
    for (final item in _keDaftar(s['label_hari'])) {
      label.add(_labelTanggal(_keTeks(item)));
    }

    return AdminDashboardData(
      totalPasien: _keInt(s['total_pasien']),
      penggunaAktif: _keInt(s['pengguna_aktif']),
      obatStokMenipis: _keInt(s['obat_stok_menipis']),
      kunjunganHariIni: _keInt(s['kunjungan_hari_ini']),
      antrianAktif: _keInt(s['antrian_aktif']),
      pasienBaruBulanIni: _keInt(s['pasien_baru_bulan_ini']),
      kehamilanAktif: _keInt(s['kehamilan_aktif']),
      pendapatanHariIni: _keDouble(s['pendapatan_hari_ini']),
      labelHari: label,
      kunjunganHarian: _keDaftarDouble(s['kunjungan_harian']),
      pendapatanHarian: _keDaftarDouble(s['pendapatan_harian']),
      metodeBayar: _keProporsi(s['metode_bayar']),
      statusKunjungan: _keProporsi(s['status_kunjungan']),
      kunjunganTerbaru: kunjungan,
      stokMenipis: stok,
    );
  }
}

// =============================================================================
// SERVICE
// =============================================================================

/// Dashboard admin.
///
/// Endpoint (routes/api.php):  GET /admin/dashboard   (wajib token, peran admin)
class DashboardService {
  final ApiClient _api = ApiClient();

  /// Mengambil seluruh data dashboard. Melempar [ApiException] bila gagal.
  Future<AdminDashboardData> ambil() async {
    final dynamic json = await _api.get('/admin/dashboard');
    final dynamic isi = ApiClient.ambilData(json);

    if (isi is! Map) {
      return const AdminDashboardData();
    }
    return AdminDashboardData.dariJson(Map<String, dynamic>.from(isi));
  }
}

// =============================================================================
// FUNGSI BANTU PENGUBAH TIPE (toleran terhadap null / String / num)
// =============================================================================

const List<String> _bulanPendek = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

String _keTeks(dynamic nilai, {String cadangan = ''}) {
  if (nilai == null) {
    return cadangan;
  }
  final String teks = nilai.toString();
  return teks.isEmpty ? cadangan : teks;
}

int _keInt(dynamic nilai) {
  return _keDouble(nilai).round();
}

double _keDouble(dynamic nilai) {
  if (nilai is num) {
    return nilai.toDouble();
  }
  if (nilai is String) {
    return double.tryParse(nilai) ?? 0;
  }
  return 0;
}

List<dynamic> _keDaftar(dynamic nilai) {
  if (nilai is List) {
    return nilai;
  }
  return <dynamic>[];
}

List<double> _keDaftarDouble(dynamic nilai) {
  final List<double> hasil = [];
  for (final item in _keDaftar(nilai)) {
    hasil.add(_keDouble(item));
  }
  return hasil;
}

List<Map<String, dynamic>> _keDaftarMap(dynamic nilai) {
  final List<Map<String, dynamic>> hasil = [];
  for (final item in _keDaftar(nilai)) {
    if (item is Map) {
      hasil.add(Map<String, dynamic>.from(item));
    }
  }
  return hasil;
}

/// "2026-11-21" -> "21 Nov". Teks lain dikembalikan apa adanya.
String _labelTanggal(String teks) {
  final DateTime? t = DateTime.tryParse(teks);
  if (t == null || !RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(teks)) {
    return teks;
  }
  return '${t.day} ${_bulanPendek[t.month - 1]}';
}

/// "qris" -> "QRIS", "tunai" -> "Tunai", "belum_bayar" -> "Belum bayar".
String _rapikanLabel(String teks) {
  if (teks.isEmpty) {
    return '-';
  }
  if (teks.toLowerCase() == 'qris') {
    return 'QRIS';
  }
  final String biasa = teks.replaceAll('_', ' ');
  return biasa[0].toUpperCase() + biasa.substring(1);
}

/// Membaca data proporsi dari List [{label, jumlah}] atau Map {label: jumlah}.
List<ItemProporsi> _keProporsi(dynamic nilai) {
  final List<ItemProporsi> hasil = [];

  if (nilai is Map) {
    nilai.forEach((kunci, isi) {
      hasil.add(ItemProporsi(_rapikanLabel(kunci.toString()), _keDouble(isi)));
    });
  } else if (nilai is List) {
    for (final item in nilai) {
      if (item is Map) {
        final dynamic label = item['label'] ?? item['nama'];
        final dynamic jumlah = item['jumlah'] ?? item['nilai'] ?? item['total'];
        hasil.add(ItemProporsi(_rapikanLabel(_keTeks(label)), _keDouble(jumlah)));
      }
    }
  }

  return hasil;
}