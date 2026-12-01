import '../../models/kunjungan_layanan_model.dart';
import '../../models/kunjungan_model.dart';
import '../../models/pasien_model.dart';
import '../api_client.dart';

// =============================================================================
// SERVICE KUNJUNGAN (ADMIN) - READ ONLY
// =============================================================================
//
// Endpoint (routes/api.php, prefix /admin, peran admin):
//   GET /admin/kunjungan        index  (berhalaman)
//   GET /admin/kunjungan/{id}   show
//
// Admin tidak punya hak tambah / ubah / hapus kunjungan (matriks akses: R).
//
// ---------------------------------------------------------------------------
// BENTUK RESPONS YANG DIHARAPKAN DARI API (sesuaikan KunjunganResource)
// ---------------------------------------------------------------------------
// INDEX  GET /admin/kunjungan?page=&per_page=&search=&status=&tanggal=YYYY-MM-DD
//   {
//     "data": [
//       { "id": 1, "pasien_id": 5, "kehamilan_id": null, "didaftarkan_oleh": 2,
//         "tanggal": "2026-11-21", "no_antrian": 3, "status": "menunggu",
//         "waktu_dipanggil": null, "waktu_selesai": null,
//         "pasien": { "nama": "Siti" }            // atau "nama_pasien": "Siti"
//       }
//     ],
//     "meta": { "current_page": 1, "last_page": 4, "per_page": 15, "total": 52 },
//     "ringkasan": { "total": 52, "selesai": 30, "berjalan": 15, "batal": 7 }
//   }
//   'ringkasan' = hitungan seluruh data yang cocok dengan filter (bukan hanya
//   satu halaman). Boleh dikosongkan; view model lalu menghitung dari halaman
//   yang sedang tampil.
//
// SHOW   GET /admin/kunjungan/{id}
//   {
//     "data": {
//       ...semua kolom kunjungan seperti di atas...,
//       "pasien":   { ...semua kolom tabel pasien... },
//       "pendaftar": { "nama": "Rina" },          // atau "nama_pendaftar"
//       "layanan": [                               // atau "kunjungan_layanan"
//         { "layanan_id": 2, "harga": "150000.00", "nama_layanan": "ANC" }
//         // nama juga boleh di "layanan": { "nama_layanan": "ANC" }
//       ]
//     }
//   }
// =============================================================================

/// Hitungan untuk kartu KPI di halaman index.
class KunjunganRingkasan {
  final int total;
  final int selesai;
  final int berjalan; // menunggu + dipanggil + diperiksa
  final int batal;

  const KunjunganRingkasan({
    required this.total,
    required this.selesai,
    required this.berjalan,
    required this.batal,
  });
}

/// Hasil index: satu halaman kunjungan + info tambahan dari respons.
class KunjunganDaftar {
  final ApiPage<KunjunganModel> halaman;

  /// id kunjungan (teks) -> nama pasien.
  final Map<String, String> namaPasien;

  /// null jika API tidak mengirim 'ringkasan'.
  final KunjunganRingkasan? ringkasan;

  const KunjunganDaftar({
    required this.halaman,
    required this.namaPasien,
    required this.ringkasan,
  });
}

/// Hasil show: kunjungan + data terkait yang dibutuhkan halaman detail.
class KunjunganDetail {
  final KunjunganModel kunjungan;
  final PasienModel? pasien;
  final String namaPasien;
  final String namaPendaftar;
  final List<KunjunganLayananModel> layanan;

  /// layanan_id (teks) -> nama layanan.
  final Map<String, String> namaLayanan;

  const KunjunganDetail({
    required this.kunjungan,
    required this.pasien,
    required this.namaPasien,
    required this.namaPendaftar,
    required this.layanan,
    required this.namaLayanan,
  });
}

class KunjunganService {
  final ApiClient _api = ApiClient();

  static const String _dasar = '/admin/kunjungan';

  // ---------------------------------------------------------------------------
  // INDEX
  // ---------------------------------------------------------------------------

  /// Mengambil satu halaman kunjungan. Melempar [ApiException] bila gagal.
  Future<KunjunganDaftar> ambilSemua({
    int halaman = 1,
    int perHalaman = 15,
    String? cari,
    String? status,
    DateTime? tanggal,
  }) async {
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
    if (tanggal != null) {
      query['tanggal'] = _formatApi(tanggal);
    }

    final dynamic json = await _api.get(_dasar, query: query);
    final Map<String, dynamic> isi = _keMap(json);

    // Daftar model + info halaman (ApiPage menangani 'meta' dan root).
    final ApiPage<KunjunganModel> hasilHalaman =
        ApiPage<KunjunganModel>.fromJson(isi, KunjunganModel.fromJson);

    // Nama pasien diambil dari item mentah (tabel kunjungan hanya punya pasien_id).
    final Map<String, String> namaPasien = {};
    final dynamic mentah = isi['data'];
    if (mentah is List) {
      for (final item in mentah) {
        if (item is Map) {
          final Map<String, dynamic> baris = _keMap(item);
          namaPasien[baris['id'].toString()] = _bacaNamaPasien(baris);
        }
      }
    }

    return KunjunganDaftar(
      halaman: hasilHalaman,
      namaPasien: namaPasien,
      ringkasan: _bacaRingkasan(isi['ringkasan']),
    );
  }

  // ---------------------------------------------------------------------------
  // SHOW
  // ---------------------------------------------------------------------------

  /// Mengambil satu kunjungan beserta pasien & layanannya.
  /// Melempar [ApiException] bila gagal (404 jika tidak ada).
  Future<KunjunganDetail> ambilDetail(String id) async {
    final dynamic json = await _api.get('$_dasar/${Uri.encodeComponent(id)}');
    final Map<String, dynamic> data = _keMap(ApiClient.ambilData(json));

    final KunjunganModel kunjungan = KunjunganModel.fromJson(data);

    // ---- Pasien (boleh tidak ada / tidak lengkap)
    PasienModel? pasien;
    if (data['pasien'] is Map) {
      try {
        pasien = PasienModel.fromJson(_keMap(data['pasien']));
      } catch (_) {
        pasien = null;
      }
    }

    // ---- Layanan kunjungan
    final List<KunjunganLayananModel> layanan = [];
    final Map<String, String> namaLayanan = {};

    dynamic daftarLayanan = data['layanan'];
    if (daftarLayanan is! List) {
      daftarLayanan = data['kunjungan_layanan'];
    }
    if (daftarLayanan is List) {
      for (final item in daftarLayanan) {
        if (item is! Map) {
          continue;
        }
        final Map<String, dynamic> baris = _keMap(item);
        // Pastikan kunci induk ada walau API tidak mengirimnya.
        baris.putIfAbsent('kunjungan_id', () => data['id']);

        layanan.add(KunjunganLayananModel.fromJson(baris));
        namaLayanan[baris['layanan_id'].toString()] = _bacaNamaLayanan(baris);
      }
    }

    return KunjunganDetail(
      kunjungan: kunjungan,
      pasien: pasien,
      namaPasien: _bacaNamaPasien(data),
      namaPendaftar: _bacaNamaPendaftar(data),
      layanan: layanan,
      namaLayanan: namaLayanan,
    );
  }

  // ---------------------------------------------------------------------------
  // FUNGSI BANTU
  // ---------------------------------------------------------------------------

  /// 2026-11-05
  String _formatApi(DateTime d) {
    final String bulan = d.month.toString().padLeft(2, '0');
    final String hari = d.day.toString().padLeft(2, '0');
    return '${d.year}-$bulan-$hari';
  }

  String _bacaNamaPasien(Map<String, dynamic> baris) {
    if (baris['nama_pasien'] is String) {
      return baris['nama_pasien'] as String;
    }
    if (baris['pasien'] is Map && (baris['pasien'] as Map)['nama'] is String) {
      return (baris['pasien'] as Map)['nama'] as String;
    }
    return '';
  }

  String _bacaNamaPendaftar(Map<String, dynamic> data) {
    if (data['nama_pendaftar'] is String) {
      return data['nama_pendaftar'] as String;
    }
    if (data['pendaftar'] is Map && (data['pendaftar'] as Map)['nama'] is String) {
      return (data['pendaftar'] as Map)['nama'] as String;
    }
    return '';
  }

  String _bacaNamaLayanan(Map<String, dynamic> baris) {
    if (baris['nama_layanan'] is String) {
      return baris['nama_layanan'] as String;
    }
    if (baris['layanan'] is Map &&
        (baris['layanan'] as Map)['nama_layanan'] is String) {
      return (baris['layanan'] as Map)['nama_layanan'] as String;
    }
    return '';
  }

  KunjunganRingkasan? _bacaRingkasan(dynamic nilai) {
    if (nilai is! Map) {
      return null;
    }
    return KunjunganRingkasan(
      total: _keInt(nilai['total']),
      selesai: _keInt(nilai['selesai']),
      berjalan: _keInt(nilai['berjalan']),
      batal: _keInt(nilai['batal']),
    );
  }

  int _keInt(dynamic nilai) {
    if (nilai is int) {
      return nilai;
    }
    if (nilai is String) {
      return int.tryParse(nilai) ?? 0;
    }
    return 0;
  }

  Map<String, dynamic> _keMap(dynamic nilai) {
    if (nilai is Map) {
      return Map<String, dynamic>.from(nilai);
    }
    return <String, dynamic>{};
  }
}