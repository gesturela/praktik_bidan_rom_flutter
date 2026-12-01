import '../../../../models/detail_pembelian_obat_model.dart';
import '../../../../models/detail_transaksi_model.dart';
import '../../../../models/pembelian_obat_model.dart';
import '../../../../models/transaksi_model.dart';
import '../../../../services/owner/laporan/keuangan/laba_rugi_service.dart';
import '../../../base_view_model.dart';

/// View model Laporan Laba Rugi.
/// Dipakai oleh views/owner/laporan/keuangan/laba_rugi/index.dart
///
/// Aturan hitung:
///  - Pendapatan   = jumlah `transaksi.total` yang berstatus 'lunas' (batal diabaikan).
///  - Pendapatan obat    = jumlah `detail_transaksi.subtotal` ber-jenis_item 'obat'.
///  - Pendapatan layanan = total pendapatan - pendapatan obat
///                         (layanan + imunisasi + kb = jasa).
///  - Pengeluaran  = jumlah (`jumlah` x `harga_beli`) dari detail pembelian obat.
///  - Laba / rugi  = pendapatan - pengeluaran.
///  - Rincian      = dikelompokkan per bulan (waktu_bayar / tanggal pembelian).
class LabaRugiViewModel extends BaseViewModel {
  final LabaRugiService _service = LabaRugiService();

  /// Hasil siap tampil untuk view (null = belum termuat). Kuncinya:
  /// periode{dari,sampai}, pendapatan_layanan, pendapatan_obat,
  /// total_pendapatan, pengeluaran_pembelian, laba_rugi, rincian[].
  Map<String, dynamic>? data;

  // Periode terakhir dipakai agar "Coba Lagi" tidak mengembalikan ke bulan ini.
  String? _dari;
  String? _sampai;

  /// Memuat laporan. [dari] / [sampai] berformat 'yyyy-MM-dd'.
  /// Tanpa argumen: memakai periode terakhir, atau bulan ini jika belum ada.
  Future<void> muat({String? dari, String? sampai}) async {
    final DateTime sekarang = DateTime.now();
    _dari = dari ?? _dari ?? _iso(DateTime(sekarang.year, sekarang.month, 1));
    _sampai =
        sampai ?? _sampai ?? _iso(DateTime(sekarang.year, sekarang.month + 1, 0));

    final String awal = _dari!;
    final String akhir = _sampai!;

    await jalankan(() async {
      final DataLabaRugi hasil = await _service.ambil(dari: awal, sampai: akhir);
      data = _susun(awal, akhir, hasil);
    });
  }

  // ---------------------------------------------------------------------------
  // PERHITUNGAN
  // ---------------------------------------------------------------------------

  Map<String, dynamic> _susun(String dari, String sampai, DataLabaRugi h) {
    // ---- Pendapatan: hanya transaksi lunas
    final Set<int> idLunas = {};
    final Map<String, double> pendapatanBulan = {};
    double totalPendapatan = 0;

    for (final TransaksiModel t in h.transaksi) {
      if (!_lunas(t)) {
        continue;
      }
      final double jumlah = _totalTransaksi(t);
      idLunas.add(_idTransaksi(t));
      totalPendapatan += jumlah;

      final String? kunci = _kunciBulan(_waktuTransaksi(t));
      if (kunci != null) {
        pendapatanBulan[kunci] = (pendapatanBulan[kunci] ?? 0) + jumlah;
      }
    }

    // ---- Pendapatan obat: dari detail milik transaksi lunas
    double pendapatanObat = 0;
    for (final DetailTransaksiModel d in h.detailTransaksi) {
      if (idLunas.contains(_idTransaksiDetail(d)) && _jenisItem(d) == 'obat') {
        pendapatanObat += _subtotal(d);
      }
    }
    final double pendapatanLayanan = totalPendapatan - pendapatanObat;

    // ---- Pengeluaran: nilai tiap faktur = sum(jumlah x harga_beli)
    final Map<int, double> nilaiFaktur = {};
    for (final DetailPembelianObatModel d in h.detailPembelian) {
      final int id = _idPembelianDetail(d);
      nilaiFaktur[id] = (nilaiFaktur[id] ?? 0) + _jumlahBeli(d) * _hargaBeli(d);
    }

    final Map<String, double> pengeluaranBulan = {};
    double totalPengeluaran = 0;
    for (final PembelianObatModel p in h.pembelian) {
      final double nilai = nilaiFaktur[_idPembelian(p)] ?? 0;
      totalPengeluaran += nilai;

      final String? kunci = _kunciBulan(_tanggalPembelian(p));
      if (kunci != null) {
        pengeluaranBulan[kunci] = (pengeluaranBulan[kunci] ?? 0) + nilai;
      }
    }

    // ---- Rincian per bulan (urut dari yang terlama)
    final List<String> kunciBulan = {
      ...pendapatanBulan.keys,
      ...pengeluaranBulan.keys,
    }.toList()
      ..sort();

    final List<Map<String, dynamic>> rincian = [];
    for (final String kunci in kunciBulan) {
      final double p = pendapatanBulan[kunci] ?? 0;
      final double k = pengeluaranBulan[kunci] ?? 0;
      rincian.add({
        'periode': _labelBulan(kunci),
        'pendapatan': p,
        'pengeluaran': k,
        'laba': p - k,
      });
    }

    return {
      'periode': {'dari': dari, 'sampai': sampai},
      'pendapatan_layanan': pendapatanLayanan,
      'pendapatan_obat': pendapatanObat,
      'total_pendapatan': totalPendapatan,
      'pengeluaran_pembelian': totalPengeluaran,
      'laba_rugi': totalPendapatan - totalPengeluaran,
      'rincian': rincian,
    };
  }
}

// =============================================================================
// ADAPTER MODEL
// Satu-satunya tempat yang menyentuh field model. Nama field di bawah mengikuti
// kolom tabel dalam camelCase (mis. waktu_bayar -> waktuBayar). Jika nama field
// di model Anda berbeda, cukup ubah baris di bagian ini saja.
// =============================================================================

bool _lunas(TransaksiModel t) => t.status.toString() == 'lunas';
int _idTransaksi(TransaksiModel t) => _bulat(t.id);
double _totalTransaksi(TransaksiModel t) => _angka(t.total);
DateTime? _waktuTransaksi(TransaksiModel t) => _waktu(t.waktuBayar);

int _idTransaksiDetail(DetailTransaksiModel d) => _bulat(d.transaksiId);
String _jenisItem(DetailTransaksiModel d) => d.jenisItem.toString();
double _subtotal(DetailTransaksiModel d) => _angka(d.subtotal);

int _idPembelian(PembelianObatModel p) => _bulat(p.id);
DateTime? _tanggalPembelian(PembelianObatModel p) => _waktu(p.tanggal);

int _idPembelianDetail(DetailPembelianObatModel d) => _bulat(d.pembelianId);
double _jumlahBeli(DetailPembelianObatModel d) => _angka(d.jumlah);
double _hargaBeli(DetailPembelianObatModel d) => _angka(d.hargaBeli);

// =============================================================================
// FUNGSI BANTU
// =============================================================================

/// int / double / String / null -> double (kolom decimal sering datang sebagai String).
double _angka(dynamic nilai) {
  if (nilai is num) {
    return nilai.toDouble();
  }
  if (nilai is String) {
    return double.tryParse(nilai) ?? 0;
  }
  return 0;
}

int _bulat(dynamic nilai) => _angka(nilai).toInt();

/// DateTime / String / null -> DateTime?.
DateTime? _waktu(dynamic nilai) {
  if (nilai is DateTime) {
    return nilai;
  }
  if (nilai is String) {
    return DateTime.tryParse(nilai);
  }
  return null;
}

/// DateTime -> "2026-11" (kunci pengelompokan), null jika tanggal tidak ada.
String? _kunciBulan(DateTime? t) {
  if (t == null) {
    return null;
  }
  return '${t.year}-${t.month.toString().padLeft(2, '0')}';
}

const List<String> _namaBulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

/// "2026-11" -> "Nov 2026"
String _labelBulan(String kunci) {
  final List<String> bagian = kunci.split('-');
  final int bulan = int.parse(bagian[1]);
  return '${_namaBulan[bulan - 1]} ${bagian[0]}';
}

/// DateTime -> "2026-11-01"
String _iso(DateTime t) {
  final String b = t.month.toString().padLeft(2, '0');
  final String h = t.day.toString().padLeft(2, '0');
  return '${t.year}-$b-$h';
}