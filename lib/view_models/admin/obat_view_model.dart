import '../../models/obat_model.dart';
import '../../services/admin/obat_service.dart';
import '../base_view_model.dart';

/// Berisi DUA view model (satu file, dua class) untuk modul Obat peran Admin:
///
///   AdminObatViewModel      -> views/admin/obat/{index, create, edit, show}.dart
///   AdminObatStokViewModel  -> views/admin/obat/stok/index.dart
///
/// Cara kerja daftar: seluruh data diambil SEKALI dari server, lalu pencarian,
/// filter, dan pindah halaman dilakukan di sisi aplikasi. Cocok untuk praktik
/// bidan (data obat puluhan sampai ratusan) dan membuat KPI selalu akurat tanpa
/// bergantung pada parameter pencarian di API. Bila data kelak mencapai ribuan,
/// ganti ke pencarian & paginasi di server.

/// Jumlah baris per halaman pada tabel.
const int _perHalaman = 10;

// =============================================================================
// FUNGSI BANTU
// =============================================================================

/// Decimal dari Laravel sering datang sebagai String ("15000.00").
double _keDouble(dynamic nilai) {
  if (nilai is num) {
    return nilai.toDouble();
  }
  if (nilai is String) {
    return double.tryParse(nilai) ?? 0;
  }
  return 0;
}

/// Stok bisa datang sebagai int, String, atau null.
int _keInt(dynamic nilai) {
  if (nilai is num) {
    return nilai.toInt();
  }
  if (nilai is String) {
    return int.tryParse(nilai) ?? 0;
  }
  return 0;
}

/// Banyak halaman untuk [jumlah] data (minimal 1).
int _hitungHalaman(int jumlah) {
  if (jumlah <= 0) {
    return 1;
  }
  return (jumlah + _perHalaman - 1) ~/ _perHalaman;
}

/// Memastikan nomor halaman berada di antara 1 dan [terakhir].
int _batasi(int halaman, int terakhir) {
  if (halaman < 1) {
    return 1;
  }
  if (halaman > terakhir) {
    return terakhir;
  }
  return halaman;
}

/// Mengambil potongan data untuk satu halaman.
List<ObatModel> _potong(List<ObatModel> data, int halaman) {
  final int awal = (halaman - 1) * _perHalaman;
  if (awal >= data.length) {
    return <ObatModel>[];
  }
  int akhir = awal + _perHalaman;
  if (akhir > data.length) {
    akhir = data.length;
  }
  return data.sublist(awal, akhir);
}

/// Mencari berdasarkan nama obat (tidak membedakan huruf besar/kecil).
List<ObatModel> _saring(List<ObatModel> data, String kata) {
  if (kata.isEmpty) {
    return data;
  }
  final String kunci = kata.toLowerCase();
  final List<ObatModel> hasil = [];
  for (final obat in data) {
    if (obat.namaObat.toLowerCase().contains(kunci)) {
      hasil.add(obat);
    }
  }
  return hasil;
}

// =============================================================================
// AdminObatViewModel  (index, create, edit, show)
// =============================================================================

class AdminObatViewModel extends BaseViewModel {
  final ObatService _service = ObatService();

  // ---- Daftar
  List<ObatModel> _semua = [];
  bool _sudahMuat = false;
  int _halaman = 1;
  String _kataCari = '';

  // ---- Detail (show & edit)
  ObatModel? _obat;

  // ---------------------------------------------------------------------------
  // DATA UNTUK VIEW: DAFTAR
  // ---------------------------------------------------------------------------

  List<ObatModel> get _tersaring => _saring(_semua, _kataCari);

  /// Baris halaman yang sedang tampil (sudah terfilter pencarian).
  List<ObatModel> get daftar => _potong(_tersaring, halamanSekarang);

  int get halamanSekarang => _batasi(_halaman, halamanTerakhir);
  int get halamanTerakhir => _hitungHalaman(_tersaring.length);

  /// Jumlah data sesuai pencarian (untuk teks "Total N data").
  int get total => _tersaring.length;

  String get kataCari => _kataCari;

  // ---------------------------------------------------------------------------
  // DATA UNTUK VIEW: RINGKASAN KPI (selalu dari SELURUH obat, bukan hasil cari)
  // ---------------------------------------------------------------------------

  int get totalObat => _semua.length;

  int get hargaSudahDiatur {
    int jumlah = 0;
    for (final obat in _semua) {
      if (_keDouble(obat.hargaJual) > 0) {
        jumlah++;
      }
    }
    return jumlah;
  }

  int get hargaBelumDiatur => totalObat - hargaSudahDiatur;

  /// 0 jika belum ada data.
  double get hargaTertinggi {
    double tertinggi = 0;
    for (final obat in _semua) {
      final double harga = _keDouble(obat.hargaJual);
      if (harga > tertinggi) {
        tertinggi = harga;
      }
    }
    return tertinggi;
  }

  // ---------------------------------------------------------------------------
  // DATA UNTUK VIEW: DETAIL
  // ---------------------------------------------------------------------------

  /// Obat yang sedang dilihat / diubah. Null selama belum atau gagal dimuat.
  ObatModel? get obat => _obat;

  // ---------------------------------------------------------------------------
  // AKSI: DAFTAR
  // ---------------------------------------------------------------------------

  /// Dua kegunaan (sesuai pemakaian di view):
  ///  - data belum pernah dimuat, atau [halaman] sama dengan halaman sekarang
  ///    (muat awal, "Coba Lagi", tarik-untuk-segarkan) -> ambil ulang dari server;
  ///  - [halaman] berbeda (tombol sebelumnya/berikutnya) -> hanya pindah halaman,
  ///    tanpa request jaringan.
  Future<void> muat({int halaman = 1}) async {
    if (_sudahMuat && halaman != halamanSekarang) {
      _halaman = _batasi(halaman, halamanTerakhir);
      notifyListeners();
      return;
    }

    await jalankan(() async {
      _semua = await _service.ambilSemua();
      _sudahMuat = true;
      _halaman = _batasi(_halaman, _hitungHalaman(_tersaring.length));
    });
  }

  /// Menyaring daftar berdasarkan nama obat, lalu kembali ke halaman 1.
  Future<void> cari(String kata) async {
    _kataCari = kata.trim();
    _halaman = 1;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // AKSI: DETAIL / TAMBAH / UBAH / HAPUS
  // ---------------------------------------------------------------------------

  /// Memuat satu obat untuk halaman show / edit.
  Future<void> muatDetail(String id) async {
    await jalankan(() async {
      _obat = await _service.ambilDetail(id);
    });
  }

  /// [data]: { 'nama_obat': String, 'harga_jual': int }. true = berhasil.
  Future<bool> tambah(Map<String, dynamic> data) {
    return kirim(() async {
      await _service.tambah(data);
    });
  }

  /// [data]: { 'nama_obat': String, 'harga_jual': int }. true = berhasil.
  Future<bool> ubah(String id, Map<String, dynamic> data) {
    return kirim(() async {
      _obat = await _service.ubah(id, data);
    });
  }

  /// true = berhasil. Gagal (mis. 409 obat sudah dipakai) TIDAK mengosongkan
  /// daftar; pesannya tersedia di pesanError / error.konflik.
  Future<bool> hapus(String id) {
    return kirim(() async {
      await _service.hapus(id);

      // Buang dari daftar lokal agar tampilan langsung benar tanpa memuat ulang.
      _semua.removeWhere((o) => o.id.toString() == id);
      _halaman = _batasi(_halaman, _hitungHalaman(_tersaring.length));
    });
  }
}

// =============================================================================
// AdminObatStokViewModel  (stok/index)
// =============================================================================

class AdminObatStokViewModel extends BaseViewModel {
  final ObatService _service = ObatService();

  /// Stok <= batas ini (dan > 0) dianggap menipis. Ubah sesuai kebutuhan klinik.
  static const int batasBawaan = 10;

  List<ObatModel> _semua = [];
  bool _sudahMuat = false;
  int _halaman = 1;
  String _kataCari = '';
  String _filterStatus = 'semua'; // semua | aman | menipis | habis

  // ---------------------------------------------------------------------------
  // ATURAN STATUS (satu-satunya tempat aturan ini ditulis)
  // ---------------------------------------------------------------------------

  int get batasMenipis => batasBawaan;

  String _statusDari(ObatModel obat) {
    final int stok = _keInt(obat.stok);
    if (stok <= 0) {
      return 'habis';
    }
    if (stok <= batasMenipis) {
      return 'menipis';
    }
    return 'aman';
  }

  int _hitungStatus(String status) {
    int jumlah = 0;
    for (final obat in _semua) {
      if (_statusDari(obat) == status) {
        jumlah++;
      }
    }
    return jumlah;
  }

  // ---------------------------------------------------------------------------
  // DATA UNTUK VIEW
  // ---------------------------------------------------------------------------

  /// Terfilter status + pencarian nama.
  List<ObatModel> get _tersaring {
    final List<ObatModel> cocokNama = _saring(_semua, _kataCari);
    if (_filterStatus == 'semua') {
      return cocokNama;
    }

    final List<ObatModel> hasil = [];
    for (final obat in cocokNama) {
      if (_statusDari(obat) == _filterStatus) {
        hasil.add(obat);
      }
    }
    return hasil;
  }

  /// Baris halaman yang sedang tampil. Tiap ObatModel membawa `stok`.
  List<ObatModel> get daftar => _potong(_tersaring, halamanSekarang);

  int get halamanSekarang => _batasi(_halaman, halamanTerakhir);
  int get halamanTerakhir => _hitungHalaman(_tersaring.length);
  int get total => _tersaring.length;

  String get kataCari => _kataCari;
  String get filterStatus => _filterStatus;

  // ---- Ringkasan KPI & jumlah pada chip (dari SELURUH obat)
  int get totalObat => _semua.length;
  int get stokAman => _hitungStatus('aman');
  int get stokMenipis => _hitungStatus('menipis');
  int get stokHabis => _hitungStatus('habis');

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  /// Sama seperti AdminObatViewModel.muat: [halaman] berbeda -> hanya pindah
  /// halaman; selain itu ambil ulang dari server.
  Future<void> muat({int halaman = 1}) async {
    if (_sudahMuat && halaman != halamanSekarang) {
      _halaman = _batasi(halaman, halamanTerakhir);
      notifyListeners();
      return;
    }

    await jalankan(() async {
      _semua = await _service.ambilStok();
      _sudahMuat = true;
      _halaman = _batasi(_halaman, _hitungHalaman(_tersaring.length));
    });
  }

  /// Menyaring berdasarkan nama obat, lalu kembali ke halaman 1.
  Future<void> cari(String kata) async {
    _kataCari = kata.trim();
    _halaman = 1;
    notifyListeners();
  }

  /// [status]: 'semua' | 'aman' | 'menipis' | 'habis'. Lainnya dianggap 'semua'.
  Future<void> ubahFilter(String status) async {
    if (status == 'aman' || status == 'menipis' || status == 'habis') {
      _filterStatus = status;
    } else {
      _filterStatus = 'semua';
    }
    _halaman = 1;
    notifyListeners();
  }
}