import '../../models/detail_transaksi_model.dart';
import '../../models/transaksi_model.dart';
import '../../services/admin/transaksi_service.dart';
import '../base_view_model.dart';

/// View model Transaksi (peran Admin, HANYA BACA).
///
/// Dipakai oleh dua halaman:
///  - views/admin/transaksi/index.dart -> muat()
///  - views/admin/transaksi/show.dart  -> muatDetail(id)
///
/// Setiap halaman membuat instance sendiri (ChangeNotifierProvider di view),
/// jadi state daftar dan state detail tidak saling mengganggu.
class TransaksiViewModel extends BaseViewModel {
  final TransaksiService _service = TransaksiService();

  // ---------------------------------------------------------------------------
  // STATE DAFTAR (index.dart)
  // ---------------------------------------------------------------------------
  List<TransaksiModel> daftar = [];
  int halamanSekarang = 1;
  int halamanTerakhir = 1;
  int total = 0;

  // Ringkasan KPI
  int jumlahLunas = 0;
  int jumlahBatal = 0;
  num totalPendapatan = 0; // hanya yang berstatus 'lunas'

  // ---------------------------------------------------------------------------
  // STATE DETAIL (show.dart)
  // ---------------------------------------------------------------------------
  TransaksiModel? detail;
  List<DetailTransaksiModel> itemDetail = [];

  // Penanda permintaan terbaru. Pencarian (debounce) dan filter bisa memicu
  // beberapa request berurutan; hasil request lama diabaikan agar tidak
  // menimpa hasil yang terbaru.
  int _nomorPermintaan = 0;

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  /// Memuat satu halaman daftar transaksi.
  ///
  ///   status      : 'lunas' | 'batal' | null (semua)
  ///   metodeBayar : 'tunai' | 'transfer' | 'qris' | null (semua)
  ///
  /// Bila gagal, data lama tetap ditampilkan (view menampilkan banner error).
  Future<void> muat({
    int halaman = 1,
    String cari = '',
    String? status,
    String? metodeBayar,
  }) async {
    final int nomor = ++_nomorPermintaan;

    await jalankan(() async {
      final HasilDaftarTransaksi hasil = await _service.ambilSemua(query: {
        'page': halaman,
        if (cari.isNotEmpty) 'search': cari,
        if (status != null) 'status': status,
        if (metodeBayar != null) 'metode_bayar': metodeBayar,
      });

      // Ada permintaan yang lebih baru -> buang hasil ini.
      if (nomor != _nomorPermintaan) {
        return;
      }

      daftar = hasil.halaman.data;
      halamanSekarang = hasil.halaman.halamanSekarang;
      halamanTerakhir = hasil.halaman.halamanTerakhir;
      total = hasil.halaman.total;

      jumlahLunas = hasil.ringkasan.jumlahLunas;
      jumlahBatal = hasil.ringkasan.jumlahBatal;
      totalPendapatan = hasil.ringkasan.totalPendapatan;
    });
  }

  /// Memuat detail satu transaksi beserta item pembayarannya.
  /// Bila gagal saat muat ulang, detail lama tetap ada.
  Future<void> muatDetail(String id) async {
    await jalankan(() async {
      final HasilDetailTransaksi hasil = await _service.ambilSatu(id);
      detail = hasil.transaksi;
      itemDetail = hasil.item;
    });
  }
}