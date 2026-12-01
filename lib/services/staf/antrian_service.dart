import '../api_client.dart';

// =============================================================================
// DATA ANTRIAN
// =============================================================================

/// Satu baris antrian = satu kunjungan (tabel `kunjungan`) + data singkat
/// pasien (tabel `pasien`).
///
/// Dipakai oleh views/staf/antrian/index.dart dan antrian/layar/index.dart.
/// View mengimpornya lewat antrian_view_model.dart (yang me-re-export class ini).
class AntrianItem {
  final String id; // kunjungan.id
  final int noAntrian; // kunjungan.no_antrian
  final String namaPasien; // pasien.nama
  final String? noHp; // pasien.no_hp_pribadi
  final DateTime tanggal; // kunjungan.tanggal
  final String status; // menunggu|dipanggil|diperiksa|selesai|batal
  final DateTime? waktuDipanggil; // kunjungan.waktu_dipanggil
  final DateTime? waktuSelesai; // kunjungan.waktu_selesai

  const AntrianItem({
    required this.id,
    required this.noAntrian,
    required this.namaPasien,
    required this.noHp,
    required this.tanggal,
    required this.status,
    required this.waktuDipanggil,
    required this.waktuSelesai,
  });

  /// Mendukung dua bentuk respons:
  ///  - datar  : {id, no_antrian, nama_pasien, no_hp_pasien, ...}
  ///  - bersarang: {id, no_antrian, pasien: {nama, no_hp_pribadi}, ...}
  factory AntrianItem.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic> pasien = <String, dynamic>{};
    if (json['pasien'] is Map) {
      pasien = Map<String, dynamic>.from(json['pasien'] as Map);
    }

    final String nama = _teks(json['nama_pasien']) ?? _teks(pasien['nama']) ?? '-';
    final String? noHp = _teks(json['no_hp_pribadi']) ??
        _teks(json['no_hp_pasien']) ??
        _teks(pasien['no_hp_pribadi']);

    return AntrianItem(
      id: (json['id'] ?? '').toString(),
      noAntrian: _int(json['no_antrian']),
      namaPasien: nama,
      noHp: noHp,
      tanggal: _waktu(json['tanggal']) ?? DateTime.now(),
      status: (_teks(json['status']) ?? 'menunggu').toLowerCase(),
      waktuDipanggil: _waktu(json['waktu_dipanggil']),
      waktuSelesai: _waktu(json['waktu_selesai']),
    );
  }

  static String? _teks(dynamic nilai) {
    if (nilai == null) {
      return null;
    }
    final String s = nilai.toString().trim();
    return s.isEmpty ? null : s;
  }

  static int _int(dynamic nilai) {
    if (nilai is int) {
      return nilai;
    }
    if (nilai is num) {
      return nilai.toInt();
    }
    return int.tryParse(nilai?.toString() ?? '') ?? 0;
  }

  static DateTime? _waktu(dynamic nilai) {
    if (nilai == null) {
      return null;
    }
    final DateTime? hasil = DateTime.tryParse(nilai.toString());
    if (hasil == null) {
      return null;
    }
    return hasil.isUtc ? hasil.toLocal() : hasil;
  }
}

/// Ringkasan angka untuk kartu KPI. Null bila server tidak mengirimnya.
class AntrianRingkasan {
  final int total;
  final int menunggu;
  final int dilayani; // dipanggil + diperiksa
  final int selesai;

  const AntrianRingkasan({
    required this.total,
    required this.menunggu,
    required this.dilayani,
    required this.selesai,
  });

  static AntrianRingkasan? dariJson(dynamic mentah) {
    if (mentah is! Map) {
      return null;
    }
    int baca(String kunci) => int.tryParse('${mentah[kunci] ?? 0}') ?? 0;
    return AntrianRingkasan(
      total: baca('total'),
      menunggu: baca('menunggu'),
      dilayani: baca('dilayani'),
      selesai: baca('selesai'),
    );
  }
}

/// Hasil GET /staf/antrian: daftar berhalaman + (opsional) ringkasan.
class AntrianHasil {
  final ApiPage<AntrianItem> halaman;
  final AntrianRingkasan? ringkasan;

  const AntrianHasil({required this.halaman, required this.ringkasan});
}

// =============================================================================
// SERVICE
// =============================================================================

/// Antrian peran Staf.
///
/// Endpoint (routes/api.php, prefix /staf):
///   GET /antrian         daftar berhalaman
///                        query: page, tanggal (yyyy-MM-dd), status, cari
///   GET /antrian/layar   semua kunjungan HARI INI, tanpa paginasi (monitor)
///
/// Error selalu dilempar sebagai [ApiException] (dari ApiClient).
class AntrianService {
  final ApiClient _api = ApiClient();

  /// Daftar antrian untuk halaman Antrian.
  Future<AntrianHasil> ambilDaftar({
    int halaman = 1,
    required DateTime tanggal,
    String? status,
    String cari = '',
    int perHalaman = 15,
  }) async {
    final Map<String, dynamic> query = {
      'page': halaman,
      'per_page': perHalaman,
      'tanggal': formatTanggal(tanggal),
    };
    if (status != null && status.isNotEmpty) {
      query['status'] = status;
    }
    if (cari.isNotEmpty) {
      query['cari'] = cari;
    }

    final dynamic json = await _api.get('/staf/antrian', query: query);
    final Map<String, dynamic> peta = json is Map
        ? Map<String, dynamic>.from(json)
        : <String, dynamic>{};

    return AntrianHasil(
      halaman: ApiPage<AntrianItem>.fromJson(peta, AntrianItem.fromJson),
      ringkasan: AntrianRingkasan.dariJson(peta['ringkasan']),
    );
  }

  /// Data untuk layar monitor ruang tunggu (tanpa paginasi).
  Future<List<AntrianItem>> ambilLayar() async {
    final dynamic json = await _api.get('/staf/antrian/layar');

    // Bisa berupa {"data": [...]} atau langsung [...].
    final dynamic isi = ApiClient.ambilData(json);

    final List<AntrianItem> daftar = [];
    if (isi is List) {
      for (final item in isi) {
        if (item is Map) {
          daftar.add(AntrianItem.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }
    return daftar;
  }

  /// DateTime -> "2026-12-01" (format tanggal yang dipakai API).
  static String formatTanggal(DateTime t) {
    final String bulan = t.month.toString().padLeft(2, '0');
    final String hari = t.day.toString().padLeft(2, '0');
    return '${t.year}-$bulan-$hari';
  }
}