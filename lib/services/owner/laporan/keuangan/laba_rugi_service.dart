import '../../../../models/detail_pembelian_obat_model.dart';
import '../../../../models/detail_transaksi_model.dart';
import '../../../../models/pembelian_obat_model.dart';
import '../../../../models/transaksi_model.dart';
import '../../../api_client.dart';

/// Paket data mentah untuk laporan laba rugi: baris-baris tabel apa adanya,
/// sudah berupa model yang ada (tanpa model baru).
typedef DataLabaRugi = ({
  List<TransaksiModel> transaksi,
  List<DetailTransaksiModel> detailTransaksi,
  List<PembelianObatModel> pembelian,
  List<DetailPembelianObatModel> detailPembelian,
});

/// Laporan Laba Rugi (Owner, read-only).
///
/// Endpoint: GET /owner/laporan/keuangan/laba-rugi?dari=yyyy-MM-dd&sampai=yyyy-MM-dd
///
/// Respons yang diharapkan (satu array per tabel, kolom = kolom database):
///   {
///     "data": {
///       "transaksi":             [ {id, no_transaksi, ..., status, total, waktu_bayar}, ... ],
///       "detail_transaksi":      [ {id, transaksi_id, jenis_item, ..., subtotal}, ... ],
///       "pembelian_obat":        [ {id, supplier_id, ..., tanggal}, ... ],
///       "detail_pembelian_obat": [ {id, pembelian_id, obat_id, jumlah, harga_beli}, ... ]
///     }
///   }
///
/// Service ini hanya mengambil & mengubah JSON menjadi model.
/// Semua perhitungan (total, laba, rincian) dilakukan di LabaRugiViewModel.
class LabaRugiService {
  final ApiClient _api = ApiClient();

  /// [dari] / [sampai] berformat 'yyyy-MM-dd'. Melempar [ApiException] bila gagal.
  Future<DataLabaRugi> ambil({String? dari, String? sampai}) async {
    final dynamic json = await _api.get(
      '/owner/laporan/keuangan/laba-rugi',
      query: {
        if (dari != null) 'dari': dari,
        if (sampai != null) 'sampai': sampai,
      },
    );

    final dynamic isi = ApiClient.ambilData(json);
    final Map<String, dynamic> peta =
        isi is Map ? Map<String, dynamic>.from(isi) : <String, dynamic>{};

    return (
      transaksi: _daftar(peta['transaksi'], TransaksiModel.fromJson),
      detailTransaksi:
          _daftar(peta['detail_transaksi'], DetailTransaksiModel.fromJson),
      pembelian: _daftar(peta['pembelian_obat'], PembelianObatModel.fromJson),
      detailPembelian: _daftar(
        peta['detail_pembelian_obat'],
        DetailPembelianObatModel.fromJson,
      ),
    );
  }

  /// List<Map> mentah -> List<Model>. Item yang bukan Map dilewati.
  List<T> _daftar<T>(dynamic mentah, T Function(Map<String, dynamic>) dariJson) {
    final List<T> hasil = [];
    if (mentah is List) {
      for (final dynamic item in mentah) {
        if (item is Map) {
          hasil.add(dariJson(Map<String, dynamic>.from(item)));
        }
      }
    }
    return hasil;
  }
}