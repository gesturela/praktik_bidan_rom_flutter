import '../../models/kunjungan_model.dart';
import '../../models/pasien_model.dart';
import '../../models/pemeriksaan_model.dart';
import '../../models/pengguna_model.dart';
import '../api_client.dart';
import '../api_exception.dart';

/// Satu baris riwayat pasien. "Riwayat pasien" BUKAN tabel, jadi tidak punya
/// model; barisnya hanyalah gabungan model tabel yang sudah ada:
///   kunjungan   : tabel kunjungan
///   pemeriksaan : tabel pemeriksaan (null bila kunjungan belum diperiksa)
///   bidan       : tabel pengguna, yaitu yang mengisi pemeriksaan (boleh null)
typedef RiwayatBaris = ({
  KunjunganModel kunjungan,
  PemeriksaanModel? pemeriksaan,
  PenggunaModel? bidan,
});

/// Riwayat pasien untuk peran Admin (BACA SAJA).
///
/// Endpoint (lihat routes/api.php):
///   GET /admin/riwayat-pasien?pasien_id=   riwayat kunjungan + pemeriksaan
///   GET /admin/pasien/{id}                 identitas pasien
///   GET /admin/pasien?search=              pencarian pasien (dialog "Pilih Pasien")
///
/// Bentuk respons riwayat yang diharapkan: daftar kunjungan, masing-masing
/// membawa pemeriksaannya (dan pemeriksanya) secara bersarang:
///   { "data": [ { ...kolom kunjungan...,
///                 "pemeriksaan": { ...kolom pemeriksaan...,
///                                  "pemeriksa": { ...kolom pengguna... } } } ] }
/// ("pemeriksa" boleh juga bernama "bidan"; "pemeriksaan" boleh null.)
///
/// Semua method melempar [ApiException] bila gagal (diatur oleh ApiClient).
class RiwayatPasienService {
  final ApiClient _api = ApiClient();

  /// Pengaman agar perulangan halaman tidak berjalan tanpa akhir.
  static const int _maksHalaman = 50;

  /// Identitas satu pasien. 404 bila pasien tidak ada.
  Future<PasienModel> ambilPasien(String pasienId) async {
    final dynamic json =
        await _api.get('/admin/pasien/${Uri.encodeComponent(pasienId)}');
    final dynamic data = ApiClient.ambilData(json);

    if (data is! Map) {
      throw const ApiException(
        pesan: 'Data pasien dari server tidak sesuai. Hubungi administrator.',
      );
    }
    return PasienModel.fromJson(Map<String, dynamic>.from(data));
  }

  /// Seluruh riwayat satu pasien (terbaru -> terlama, sesuai urutan API).
  /// Jika API mengirim berhalaman, semua halaman digabung karena halaman
  /// Flutter menampilkan riwayat satu pasien sekaligus.
  Future<List<RiwayatBaris>> ambilRiwayat(String pasienId) async {
    final List<RiwayatBaris> semua = [];
    int halaman = 1;

    while (halaman <= _maksHalaman) {
      final dynamic json = await _api.get(
        '/admin/riwayat-pasien',
        query: {'pasien_id': pasienId, 'page': halaman},
      );

      // Respons boleh berupa {"data": [...], "meta": {...}} atau list polos.
      final Map<String, dynamic> isi;
      if (json is List) {
        isi = {'data': json};
      } else if (json is Map) {
        isi = Map<String, dynamic>.from(json);
      } else {
        isi = <String, dynamic>{};
      }

      final ApiPage<RiwayatBaris> hasil =
          ApiPage<RiwayatBaris>.fromJson(isi, _bacaBaris);
      semua.addAll(hasil.data);

      if (!hasil.adaHalamanBerikutnya) {
        break;
      }
      halaman++;
    }

    return semua;
  }

  /// Mencari pasien berdasarkan nama. [kata] kosong -> daftar awal.
  Future<List<PasienModel>> cariPasien(String kata) async {
    final Map<String, dynamic> query = {};
    if (kata.isNotEmpty) {
      query['search'] = kata;
    }

    final ApiPage<PasienModel> hasil = await _api.getPage<PasienModel>(
      '/admin/pasien',
      PasienModel.fromJson,
      query: query,
    );
    return hasil.data;
  }

  // ---------------------------------------------------------------------------
  // FUNGSI BANTU
  // ---------------------------------------------------------------------------

  /// Satu item respons -> KunjunganModel + PemeriksaanModel + PenggunaModel.
  RiwayatBaris _bacaBaris(Map<String, dynamic> item) {
    final KunjunganModel kunjungan = KunjunganModel.fromJson(item);

    PemeriksaanModel? pemeriksaan;
    PenggunaModel? bidan;

    final dynamic mentahPemeriksaan = item['pemeriksaan'];
    if (mentahPemeriksaan is Map) {
      final Map<String, dynamic> dataPemeriksaan =
          Map<String, dynamic>.from(mentahPemeriksaan);
      pemeriksaan = PemeriksaanModel.fromJson(dataPemeriksaan);

      final dynamic mentahBidan =
          dataPemeriksaan['pemeriksa'] ?? dataPemeriksaan['bidan'];
      if (mentahBidan is Map) {
        // API tidak pernah mengirim kata sandi, sedangkan PenggunaModel
        // mewajibkannya (sama seperti AuthService._buatPengguna).
        final Map<String, dynamic> dataBidan =
            Map<String, dynamic>.from(mentahBidan);
        dataBidan['kata_sandi'] = '';
        bidan = PenggunaModel.fromJson(dataBidan);
      }
    }

    return (kunjungan: kunjungan, pemeriksaan: pemeriksaan, bidan: bidan);
  }
}