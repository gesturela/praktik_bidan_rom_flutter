import '../../services/admin/pembelian_obat_service.dart';
import '../base_view_model.dart';

/// View model Admin > Pembelian Obat (read-only).
///
/// Dipakai oleh dua halaman:
///   - views/admin/pembelian_obat/index.dart -> muat()        + daftar, paginasi, KPI
///   - views/admin/pembelian_obat/show.dart  -> muatDetail()  + detail, daftarDetail
///
/// Setiap halaman membuat instance sendiri lewat ChangeNotifierProvider,
/// jadi state daftar dan state detail tidak saling mengganggu.
///
/// Data dibawa oleh [PembelianObatTampil] dan [ObatDibeli] (didefinisikan di
/// service): keduanya membungkus model tabel yang TIDAK diubah, ditambah kolom
/// hasil join/hitungan dari API (nama supplier, nama pencatat, total, nama obat).
///
/// Status memuat / error diwarisi dari BaseViewModel:
///   sedangMemuat, adaError, pesanError, error (ApiException, mis. .tidakDitemukan).
class PembelianObatViewModel extends BaseViewModel {
  final PembelianObatService _service = PembelianObatService();

  // ---------------------------------------------------------------------------
  // STATE: DAFTAR (index.dart)
  // ---------------------------------------------------------------------------

  List<PembelianObatTampil> _daftar = [];
  int _halamanSekarang = 1;
  int _halamanTerakhir = 1;
  int _total = 0;

  int _jumlahBulanIni = 0;
  double _totalNilai = 0;
  double? _nilaiTertinggi;

  /// Nomor permintaan terakhir. Dipakai untuk membuang jawaban lama yang
  /// datang terlambat (mis. pengguna mengetik cepat di kolom pencarian).
  int _nomorPermintaan = 0;

  List<PembelianObatTampil> get daftar => _daftar;
  int get halamanSekarang => _halamanSekarang;
  int get halamanTerakhir => _halamanTerakhir;

  /// Jumlah seluruh faktur (semua halaman) - KPI "Total Pembelian".
  int get total => _total;

  /// KPI. Memakai angka dari API ('ringkasan') bila ada; bila tidak, dihitung
  /// dari data halaman yang sedang tampil (hanya perkiraan).
  int get jumlahBulanIni => _jumlahBulanIni;
  double get totalNilai => _totalNilai;
  double? get nilaiTertinggi => _nilaiTertinggi;

  // ---------------------------------------------------------------------------
  // STATE: DETAIL (show.dart)
  // ---------------------------------------------------------------------------

  PembelianObatTampil? _detail;
  List<ObatDibeli> _daftarDetail = [];

  /// null sebelum data tiba.
  PembelianObatTampil? get detail => _detail;
  List<ObatDibeli> get daftarDetail => _daftarDetail;

  // ---------------------------------------------------------------------------
  // AKSI: DAFTAR
  // ---------------------------------------------------------------------------

  /// Memuat satu halaman daftar. Data lama tetap tampil selama memuat
  /// (view menampilkan progress tipis), dan tetap ada bila pemuatan gagal.
  Future<void> muat({int halaman = 1, String? cari}) async {
    final int permintaan = ++_nomorPermintaan;

    await jalankan(() async {
      final DaftarPembelianObat hasil = await _service.ambilSemua(
        halaman: halaman,
        cari: cari,
      );

      // Ada permintaan yang lebih baru -> jawaban ini sudah basi, buang.
      if (permintaan != _nomorPermintaan) {
        return;
      }

      _daftar = hasil.halaman.data;
      _halamanSekarang = hasil.halaman.halamanSekarang;
      _halamanTerakhir = hasil.halaman.halamanTerakhir;
      _total = hasil.halaman.total;

      _hitungKpi(hasil.ringkasan);
    });
  }

  /// Mengisi angka KPI: dari API bila tersedia, jika tidak dari halaman ini.
  void _hitungKpi(RingkasanPembelian ringkasan) {
    final DateTime sekarang = DateTime.now();

    int bulanIni = 0;
    double jumlah = 0;
    double? tertinggi;

    for (final item in _daftar) {
      if (item.tanggal.year == sekarang.year &&
          item.tanggal.month == sekarang.month) {
        bulanIni++;
      }

      final double? nilai = item.total;
      if (nilai != null) {
        jumlah += nilai;
        if (tertinggi == null || nilai > tertinggi) {
          tertinggi = nilai;
        }
      }
    }

    _jumlahBulanIni = ringkasan.jumlahBulanIni ?? bulanIni;
    _totalNilai = ringkasan.totalNilai ?? jumlah;
    _nilaiTertinggi = ringkasan.nilaiTertinggi ?? tertinggi;
  }

  // ---------------------------------------------------------------------------
  // AKSI: DETAIL
  // ---------------------------------------------------------------------------

  /// Memuat satu faktur beserta detail obatnya.
  ///
  /// Bila id sama dengan yang sedang tampil (tarik-untuk-segarkan), data lama
  /// dipertahankan sampai data baru tiba. Bila id berbeda, data lama dikosongkan
  /// agar faktur lain tidak sempat terlihat.
  Future<void> muatDetail(int id) async {
    if (_detail?.id != id) {
      _detail = null;
      _daftarDetail = [];
    }

    await jalankan(() async {
      final RincianPembelianObat hasil = await _service.ambilSatu(id);
      _detail = hasil.pembelian;
      _daftarDetail = hasil.item;
    });
  }
}