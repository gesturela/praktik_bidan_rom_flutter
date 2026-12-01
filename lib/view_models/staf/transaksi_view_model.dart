import '../../models/detail_transaksi_model.dart';
import '../../models/transaksi_model.dart';
import '../../services/staf/transaksi_service.dart';
import '../base_view_model.dart';

/// View model transaksi & tagihan (peran Staf).
///
/// Dipakai oleh views/staf/transaksi/{index,create,show}.dart.
/// Memakai model yang sudah ada (TransaksiModel, DetailTransaksiModel);
/// tagihan tidak punya model sehingga disimpan sebagai JSON mentah.
class StafTransaksiViewModel extends BaseViewModel {
  final StafTransaksiService _service = StafTransaksiService();

  // ---------------------------------------------------------------------------
  // STATE: DAFTAR (index.dart)
  // ---------------------------------------------------------------------------

  List<TransaksiModel> daftar = [];
  int halamanSekarang = 1;
  int halamanTerakhir = 1;
  int total = 0;

  // ---------------------------------------------------------------------------
  // STATE: DETAIL (show.dart)
  // ---------------------------------------------------------------------------

  TransaksiModel? transaksi;
  List<DetailTransaksiModel> rincian = [];
  String? namaPasien;
  String? namaKasir;

  // ---------------------------------------------------------------------------
  // STATE: TAGIHAN (create.dart)
  // ---------------------------------------------------------------------------

  List<Map<String, dynamic>> tagihan = [];

  // ---------------------------------------------------------------------------
  // MEMUAT
  // ---------------------------------------------------------------------------

  /// Memuat satu halaman daftar transaksi.
  /// Data lama tetap tampil selama memuat (index.dart menampilkan progress tipis).
  Future<bool> muat({
    int halaman = 1,
    String? cari,
    String? status,
    String? metodeBayar,
  }) {
    return jalankan(() async {
      final hasil = await _service.ambilSemua(
        halaman: halaman,
        cari: cari,
        status: status,
        metodeBayar: metodeBayar,
      );
      daftar = hasil.data;
      halamanSekarang = hasil.halamanSekarang;
      halamanTerakhir = hasil.halamanTerakhir;
      total = hasil.total;
    });
  }

  /// Memuat detail satu transaksi (header + rincian).
  Future<bool> muatDetail(String id) {
    return jalankan(() async {
      final hasil = await _service.ambilDetail(id);
      transaksi = hasil.transaksi;
      rincian = hasil.rincian;
      namaPasien = hasil.namaPasien;
      namaKasir = hasil.namaKasir;
    });
  }

  /// Memuat tagihan yang menunggu pembayaran.
  Future<bool> muatTagihan() {
    return jalankan(() async {
      tagihan = await _service.ambilTagihan();
    });
  }

  // ---------------------------------------------------------------------------
  // MENGIRIM
  // ---------------------------------------------------------------------------

  /// Mencatat pembayaran. [data]: { kunjungan_id, metode_bayar, catatan? }.
  /// Error 422 tersedia lewat kesalahanUntuk('kunjungan_id' | 'metode_bayar' | 'catatan').
  Future<bool> simpan(Map<String, dynamic> data) {
    return kirim(() async {
      await _service.simpan(data);
    });
  }

  /// Membatalkan transaksi (lunas -> batal). Setelah berhasil, view memuat
  /// ulang daftar / detail.
  Future<bool> batalkan(Object id) {
    return kirim(() async {
      await _service.batalkan(id);
    });
  }
}