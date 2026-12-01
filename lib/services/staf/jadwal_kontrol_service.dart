import '../../models/kunjungan_model.dart';
import '../../models/pasien_model.dart';
import '../../models/pemeriksaan_model.dart';
import '../../models/pengguna_model.dart';
import '../api_client.dart';

/// Satu baris jadwal kontrol = satu pemeriksaan yang punya `kontrol_berikutnya`.
///
/// Bukan model baru: hanya pembungkus (record) dari model tabel yang sudah ada.
///   pemeriksaan : kontrolBerikutnya (tanggal kontrol)
///   kunjungan   : tanggal (tanggal pemeriksaan)
///   pasien      : id, nama, noHpPribadi
///   bidan       : nama (pengguna yang memeriksa)
typedef JadwalKontrol = ({
  PemeriksaanModel pemeriksaan,
  KunjunganModel kunjungan,
  PasienModel pasien,
  PenggunaModel bidan,
});

/// Jadwal kontrol pasien untuk peran Staf (hanya baca).
///
/// Endpoint (routes/api.php, grup staf):
///   GET /staf/jadwal-kontrol
///
/// Bentuk satu item respons (JadwalKontrolController::index):
///   {
///     "pemeriksaan": { id, kunjungan_id, diperiksa_oleh, kontrol_berikutnya },
///     "kunjungan":   { semua kolom tabel kunjungan },
///     "pasien":      { semua kolom tabel pasien },
///     "bidan":       { id, peran_id, nama, no_hp, aktif }
///   }
/// Diagnosa & data medis lain sengaja tidak dikirim (null di PemeriksaanModel).
/// Username & kata sandi bidan juga tidak dikirim; diisi teks kosong di sini
/// (pola yang sama dengan AuthService) karena PenggunaModel mewajibkannya.
///
/// Query (semua opsional):
///   page, per_page, search, kontrol_dari (yyyy-MM-dd), kontrol_sampai (yyyy-MM-dd)
///
/// Filter status (terlambat / hari ini / mendatang) dikirim sebagai rentang
/// tanggal, bukan teks, supaya mengikuti tanggal perangkat.
class JadwalKontrolService {
  static const String _path = '/staf/jadwal-kontrol';
  static const int perHalaman = 15;

  final ApiClient _api = ApiClient();

  /// Mengambil satu halaman jadwal kontrol. Melempar [ApiException] bila gagal.
  Future<ApiPage<JadwalKontrol>> ambilHalaman({
    int halaman = 1,
    String kataCari = '',
    DateTime? dari,
    DateTime? sampai,
  }) {
    return _api.getPage<JadwalKontrol>(
      _path,
      _dariJson,
      query: _susunQuery(
        halaman: halaman,
        jumlah: perHalaman,
        kataCari: kataCari,
        dari: dari,
        sampai: sampai,
      ),
    );
  }

  /// Hanya menghitung total data pada rentang tanggal tertentu (kartu KPI).
  /// Meminta 1 data saja, lalu membaca `total` dari info halaman.
  Future<int> hitung({DateTime? dari, DateTime? sampai}) async {
    final ApiPage<JadwalKontrol> hasil = await _api.getPage<JadwalKontrol>(
      _path,
      _dariJson,
      query: _susunQuery(
        halaman: 1,
        jumlah: 1,
        kataCari: '',
        dari: dari,
        sampai: sampai,
      ),
    );
    return hasil.total;
  }

  // ---------------------------------------------------------------------------
  // FUNGSI BANTU
  // ---------------------------------------------------------------------------

  /// Satu item JSON -> record berisi model-model yang sudah ada.
  static JadwalKontrol _dariJson(Map<String, dynamic> json) {
    final Map<String, dynamic> bidan = _keMap(json['bidan']);
    bidan['username'] = '';
    bidan['kata_sandi'] = '';

    return (
      pemeriksaan: PemeriksaanModel.fromJson(_keMap(json['pemeriksaan'])),
      kunjungan: KunjunganModel.fromJson(_keMap(json['kunjungan'])),
      pasien: PasienModel.fromJson(_keMap(json['pasien'])),
      bidan: PenggunaModel.fromJson(bidan),
    );
  }

  static Map<String, dynamic> _keMap(dynamic nilai) {
    if (nilai is Map) {
      return Map<String, dynamic>.from(nilai);
    }
    return <String, dynamic>{};
  }

  Map<String, dynamic> _susunQuery({
    required int halaman,
    required int jumlah,
    required String kataCari,
    DateTime? dari,
    DateTime? sampai,
  }) {
    final Map<String, dynamic> query = {
      'page': halaman,
      'per_page': jumlah,
    };

    final String cari = kataCari.trim();
    if (cari.isNotEmpty) {
      query['search'] = cari;
    }
    if (dari != null) {
      query['kontrol_dari'] = _formatTanggal(dari);
    }
    if (sampai != null) {
      query['kontrol_sampai'] = _formatTanggal(sampai);
    }

    return query;
  }

  /// DateTime -> "2026-12-07"
  String _formatTanggal(DateTime d) {
    final String bulan = d.month.toString().padLeft(2, '0');
    final String hari = d.day.toString().padLeft(2, '0');
    return '${d.year}-$bulan-$hari';
  }
}
