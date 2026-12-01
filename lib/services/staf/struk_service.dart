import '../../models/detail_transaksi_model.dart';
import '../../models/kunjungan_model.dart';
import '../../models/pasien_model.dart';
import '../../models/pengguna_model.dart';
import '../../models/transaksi_model.dart';
import '../api_client.dart';
import '../api_exception.dart';

/// Hasil struk: gabungan beberapa model yang SUDAH ADA (tanpa model baru).
///
/// Kelas ini hanya pembungkus (seperti LoginResult di auth_service.dart),
/// bukan representasi tabel.
class StrukResult {
  final TransaksiModel transaksi;
  final List<DetailTransaksiModel> detail;
  final KunjunganModel? kunjungan; // untuk no_antrian
  final PasienModel? pasien; // nama pasien
  final PenggunaModel? kasir; // pengguna yang mencatat (transaksi.dicatat_oleh)

  const StrukResult({
    required this.transaksi,
    required this.detail,
    this.kunjungan,
    this.pasien,
    this.kasir,
  });
}

/// Struk pembayaran (staf).
///
/// Endpoint (lihat routes/api.php):
///   GET /staf/struk?transaksi_id=     (single-action: StrukController)
///       gagal: 404 transaksi tidak ditemukan, 422 transaksi_id tidak valid
///
/// Bentuk respons yang dibaca (semua bagian selain transaksi bersifat opsional):
///   { "data": {
///       "transaksi": { ...kolom tabel transaksi... },
///       "detail":    [ { ...kolom tabel detail_transaksi... } ],
///       "kunjungan": { ...kolom tabel kunjungan... },
///       "pasien":    { ...kolom tabel pasien... },
///       "kasir":     { ...kolom tabel pengguna (tanpa kata_sandi)... }
///   } }
/// Jika "transaksi" tidak dibungkus, kolom transaksi dibaca langsung dari
/// root "data".
class StrukService {
  final ApiClient _api = ApiClient();

  /// Mengambil struk satu transaksi. Melempar [ApiException] bila gagal.
  Future<StrukResult> ambil(String transaksiId) async {
    final dynamic json = await _api.get(
      '/staf/struk',
      query: {'transaksi_id': transaksiId},
    );

    final Map<String, dynamic> root = _keMap(ApiClient.ambilData(json));

    // ---- Transaksi (wajib)
    final Map<String, dynamic> dataTransaksi =
        root['transaksi'] is Map ? _keMap(root['transaksi']) : root;

    if (dataTransaksi.isEmpty) {
      throw const ApiException(
        statusCode: 404,
        pesan: 'Data struk tidak ditemukan.',
      );
    }

    final TransaksiModel transaksi;
    try {
      transaksi = TransaksiModel.fromJson(dataTransaksi);
    } catch (_) {
      throw const ApiException(
        pesan: 'Respons struk dari server tidak sesuai. Hubungi administrator.',
      );
    }

    // ---- Detail transaksi
    final dynamic mentahDetail = root['detail'] ??
        root['detail_transaksi'] ??
        dataTransaksi['detail'] ??
        dataTransaksi['detail_transaksi'];

    final List<DetailTransaksiModel> detail = [];
    if (mentahDetail is List) {
      for (final item in mentahDetail) {
        final DetailTransaksiModel? d =
            _coba(item, DetailTransaksiModel.fromJson);
        if (d != null) {
          detail.add(d);
        }
      }
    }

    // ---- Kunjungan, pasien, kasir (opsional)
    final dynamic mentahKunjungan =
        root['kunjungan'] ?? dataTransaksi['kunjungan'];
    final KunjunganModel? kunjungan =
        _coba(mentahKunjungan, KunjunganModel.fromJson);

    final dynamic mentahPasien = root['pasien'] ??
        dataTransaksi['pasien'] ??
        (mentahKunjungan is Map ? mentahKunjungan['pasien'] : null);
    final PasienModel? pasien = _coba(mentahPasien, PasienModel.fromJson);

    final dynamic mentahKasir =
        root['kasir'] ?? dataTransaksi['kasir'] ?? root['pencatat'];
    final PenggunaModel? kasir = _coba(
      mentahKasir,
      // API tidak pernah mengirim kata sandi, tetapi model mewajibkannya
      // (sama seperti AuthService._buatPengguna).
      (Map<String, dynamic> m) {
        final Map<String, dynamic> salinan = Map<String, dynamic>.from(m);
        salinan['kata_sandi'] = '';
        return PenggunaModel.fromJson(salinan);
      },
    );

    return StrukResult(
      transaksi: transaksi,
      detail: detail,
      kunjungan: kunjungan,
      pasien: pasien,
      kasir: kasir,
    );
  }

  /// Membuat model dari data mentah; null bila bukan Map atau gagal diubah.
  /// Dipakai untuk bagian opsional agar satu bagian rusak tidak menggagalkan
  /// seluruh struk.
  T? _coba<T>(dynamic mentah, T Function(Map<String, dynamic>) dariJson) {
    if (mentah is! Map) {
      return null;
    }
    try {
      return dariJson(Map<String, dynamic>.from(mentah));
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> _keMap(dynamic nilai) {
    if (nilai is Map) {
      return Map<String, dynamic>.from(nilai);
    }
    return <String, dynamic>{};
  }
}