import '../../models/detail_pembelian_obat_model.dart';
import '../../models/pembelian_obat_model.dart';
import '../../services/staf/pembelian_obat_service.dart';
import '../base_view_model.dart';

// =============================================================================
// VIEW MODEL: PEMBELIAN OBAT (PERAN STAF)
// =============================================================================
//
// Dipakai oleh views/staf/pembelian_obat/{index,create,edit,show}.dart.
//
//   index  : muat(), hapus(), daftar, halamanSekarang, halamanTerakhir, total,
//            jumlahBulanIni, nilaiBulanIni, pembelianTerakhir
//   create : tambah()
//   edit   : muatDetail(), item, daftarDetail, ubah()
//   show   : muatDetail(), item, daftarDetail, hapus()
//
// MODEL
// Hanya memakai PembelianObatModel dan DetailPembelianObatModel yang sudah ada
// (tidak diubah, tidak ada model baru). Keduanya hanya memuat kolom tabel.
// Kolom hasil join / agregasi dari endpoint (nama supplier, nama pencatat,
// total, jumlah item, nama obat) dibaca dari data mentah JSON lewat fungsi
// `xxxDari(...)` di bagian "DATA TAMBAHAN" di bawah.
//
// Pemakaian di view:
//   final nama = vm.namaSupplierDari(m.id);   // per baris di index
//   final nama = vm.namaSupplierItem;         // di show / edit

class PembelianObatViewModel extends BaseViewModel {
  final PembelianObatService _service = PembelianObatService();

  // ---- Data daftar (index) ---------------------------------------------------
  List<PembelianObatModel> _daftar = [];
  final Map<int, Map<String, dynamic>> _mentahPerId = {};
  int _halamanSekarang = 1;
  int _halamanTerakhir = 1;
  int _total = 0;
  Map<String, dynamic> _ringkasan = {};

  // ---- Data satu pembelian (show / edit) ----------------------------------------
  PembelianObatModel? _item;
  List<DetailPembelianObatModel> _daftarDetail = [];
  Map<String, dynamic> _mentahItem = {};

  // ---------------------------------------------------------------------------
  // DATA UNTUK VIEW
  // ---------------------------------------------------------------------------

  List<PembelianObatModel> get daftar => _daftar;
  int get halamanSekarang => _halamanSekarang;
  int get halamanTerakhir => _halamanTerakhir;

  /// Total seluruh data (dari paginate), bukan hanya halaman ini.
  int get total => _total;

  /// Jumlah faktur bulan ini. Null bila server tidak mengirim ringkasan.
  int? get jumlahBulanIni => _keInt(_ringkasan['jumlah_bulan_ini']);

  /// Total rupiah pembelian bulan ini. Null bila tidak ada ringkasan.
  num? get nilaiBulanIni => _keNum(_ringkasan['nilai_bulan_ini']);

  /// Tanggal faktur terbaru (String dari server, mis. "2026-11-30").
  Object? get pembelianTerakhir => _ringkasan['pembelian_terakhir'];

  /// Pembelian yang sedang dilihat / diubah. Null sebelum dimuat atau gagal.
  PembelianObatModel? get item => _item;

  /// Item obat milik [item].
  List<DetailPembelianObatModel> get daftarDetail => _daftarDetail;

  // ---------------------------------------------------------------------------
  // DATA TAMBAHAN (kolom join / agregasi yang tidak ada di model)
  // ---------------------------------------------------------------------------

  /// Baris index (berdasarkan id pembelian).
  String? namaSupplierDari(int id) => _namaSupplier(_mentahPerId[id]);
  String? namaPencatatDari(int id) => _namaPencatat(_mentahPerId[id]);
  int? jumlahItemDari(int id) => _jumlahItem(_mentahPerId[id]);
  num? totalHargaDari(int id) => _totalHarga(_mentahPerId[id]);

  /// Pembelian yang sedang dilihat (show / edit).
  String? get namaSupplierItem => _namaSupplier(_mentahItem);
  String? get namaPencatatItem => _namaPencatat(_mentahItem);
  int? get jumlahItemItem => _jumlahItem(_mentahItem);
  num? get totalHargaItem => _totalHarga(_mentahItem);

  /// Nama obat untuk satu item detail (boleh null bila server tidak mengirim).
  String? namaObatDari(int obatId) {
    for (final baris in PembelianObatService.ambilDetailMentah(_mentahItem)) {
      if (_keInt(baris['obat_id']) == obatId) {
        final String? langsung = _teks(baris['nama_obat']);
        if (langsung != null) {
          return langsung;
        }
        final dynamic obat = baris['obat'];
        if (obat is Map) {
          return _teks(obat['nama_obat']);
        }
      }
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // MEMUAT DATA
  // ---------------------------------------------------------------------------

  /// Memuat satu halaman daftar (untuk index). Mengembalikan true bila berhasil.
  /// Bila gagal, data lama tetap ditampilkan dan [pesanError] terisi.
  Future<bool> muat({
    int halaman = 1,
    String cari = '',
    DateTime? dari,
    DateTime? sampai,
  }) {
    return jalankan(() async {
      final hasil = await _service.ambilSemua(
        halaman: halaman,
        cari: cari,
        dari: dari,
        sampai: sampai,
      );

      _daftar = hasil.halaman.data;
      _halamanSekarang = hasil.halaman.halamanSekarang;
      _halamanTerakhir = hasil.halaman.halamanTerakhir;
      _total = hasil.halaman.total;
      _ringkasan = hasil.ringkasan;

      _mentahPerId.clear();
      for (final baris in hasil.mentah) {
        final int? id = _keInt(baris['id']);
        if (id != null) {
          _mentahPerId[id] = baris;
        }
      }
    });
  }

  /// Memuat satu pembelian beserta item obatnya (untuk show / edit).
  Future<bool> muatDetail(int id) {
    // Kosongkan dulu agar data pembelian lain tidak sempat tampil.
    _item = null;
    _daftarDetail = [];
    _mentahItem = {};

    return jalankan(() async {
      final hasil = await _service.ambil(id);
      _item = hasil.header;
      _daftarDetail = hasil.detail;
      _mentahItem = hasil.mentah;
    });
  }

  // ---------------------------------------------------------------------------
  // MENGIRIM DATA
  // ---------------------------------------------------------------------------

  /// Menyimpan pembelian baru. true = berhasil.
  /// Bila 422, kesalahan per kolom ada di [kesalahanUntuk].
  Future<bool> tambah(Map<String, dynamic> data) {
    return kirim(() => _service.tambah(data));
  }

  /// Menyimpan perubahan pembelian. true = berhasil.
  Future<bool> ubah(int id, Map<String, dynamic> data) {
    return kirim(() => _service.ubah(id, data));
  }

  /// Menghapus pembelian. true = berhasil. Bila 409 (stok sudah terpakai),
  /// [pesanError] berisi alasan dari server.
  Future<bool> hapus(int id) {
    return kirim(() => _service.hapus(id));
  }

  // ---------------------------------------------------------------------------
  // FUNGSI BANTU PEMBACA DATA MENTAH
  // ---------------------------------------------------------------------------

  static String? _teks(dynamic nilai) {
    if (nilai is String && nilai.trim().isNotEmpty) {
      return nilai.trim();
    }
    return null;
  }

  static int? _keInt(dynamic nilai) {
    if (nilai is int) {
      return nilai;
    }
    if (nilai is num) {
      return nilai.round();
    }
    if (nilai is String) {
      return int.tryParse(nilai) ?? num.tryParse(nilai)?.round();
    }
    return null;
  }

  static num? _keNum(dynamic nilai) {
    if (nilai is num) {
      return nilai;
    }
    if (nilai is String) {
      return num.tryParse(nilai);
    }
    return null;
  }

  static String? _namaSupplier(Map<String, dynamic>? m) {
    if (m == null) {
      return null;
    }
    final String? langsung = _teks(m['nama_supplier']);
    if (langsung != null) {
      return langsung;
    }
    final dynamic supplier = m['supplier'];
    if (supplier is Map) {
      return _teks(supplier['nama_supplier']);
    }
    return null;
  }

  static String? _namaPencatat(Map<String, dynamic>? m) {
    if (m == null) {
      return null;
    }
    final String? langsung =
        _teks(m['nama_pencatat']) ?? _teks(m['dicatat_oleh_nama']);
    if (langsung != null) {
      return langsung;
    }
    final dynamic pengguna = m['pencatat'] ?? m['pengguna'];
    if (pengguna is Map) {
      return _teks(pengguna['nama']);
    }
    return null;
  }

  static int? _jumlahItem(Map<String, dynamic>? m) {
    if (m == null) {
      return null;
    }
    final int? langsung = _keInt(m['jumlah_item']);
    if (langsung != null) {
      return langsung;
    }
    final List<Map<String, dynamic>> detail =
        PembelianObatService.ambilDetailMentah(m);
    return detail.isEmpty ? null : detail.length;
  }

  /// Total dari server bila ada; jika tidak, dihitung dari detail (jumlah x harga_beli).
  static num? _totalHarga(Map<String, dynamic>? m) {
    if (m == null) {
      return null;
    }
    final num? langsung = _keNum(m['total_harga']) ?? _keNum(m['total']);
    if (langsung != null) {
      return langsung;
    }
    final List<Map<String, dynamic>> detail =
        PembelianObatService.ambilDetailMentah(m);
    if (detail.isEmpty) {
      return null;
    }
    num jumlahTotal = 0;
    for (final baris in detail) {
      final num jumlah = _keNum(baris['jumlah']) ?? 0;
      final num harga = _keNum(baris['harga_beli']) ?? 0;
      jumlahTotal = jumlahTotal + jumlah * harga;
    }
    return jumlahTotal;
  }
}