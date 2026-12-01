import '../../models/metode_kb_model.dart';
import '../../models/pelayanan_kb_model.dart';
import '../../models/pemeriksaan_model.dart';
import '../../services/api_exception.dart';
import '../../services/bidan/kb_service.dart';
import '../base_view_model.dart';

// =============================================================================
// VIEW MODEL: PELAYANAN KB (BIDAN)
// =============================================================================
//
// Dipakai oleh empat halaman (views/bidan/kb/):
//   index.dart  -> muat(), hapus(), daftar, total, halamanSekarang, halamanTerakhir
//   create.dart -> muatReferensi(), tambah(), daftarMetode, daftarPemeriksaan
//   edit.dart   -> muatUntukEdit(), ubah(), detail, daftarMetode
//   show.dart   -> muatDetail(), hapus(), detail
//
// Hanya menyimpan & meneruskan model yang sudah ada (PelayananKbModel,
// MetodeKbModel, PemeriksaanModel); tidak ada model baru.
//
// NAMA PASIEN & NAMA METODE: model hanya berisi kolom tabel, jadi view tidak
// boleh membaca m.namaPasien / m.namaMetode. Sebagai gantinya view memanggil:
//   vm.namaPasienDari('${m.pemeriksaanId}')   // String? (null = tidak ketemu)
//   vm.namaMetodeDari('${m.metodeKbId}')      // String? (null = tidak ketemu)
// Status loading/error (sedangMemuat, sedangMenyimpan, pesanError,
// kesalahanUntuk) berasal dari BaseViewModel.

class KbViewModel extends BaseViewModel {
  final KbService _service = KbService();

  // ---- Daftar (index)
  List<PelayananKbModel> daftar = [];
  int total = 0;
  int halamanSekarang = 1;
  int halamanTerakhir = 1;
  String? _cari;

  // ---- Detail (show & edit)
  PelayananKbModel? detail;

  // ---- Referensi form (create & edit)
  List<MetodeKbModel> daftarMetode = [];
  List<PemeriksaanModel> daftarPemeriksaan = []; // yang BELUM punya KB

  // ---- Kamus nama (id -> nama), dibangun dari model yang sudah ada
  Map<String, String> _namaPasien = {}; // pemeriksaan_id -> nama pasien
  Map<String, String> _namaMetode = {}; // metode_kb_id -> nama metode
  bool _namaPasienSudahDimuat = false;

  /// Nama pasien dari id pemeriksaan, atau null bila tidak diketahui.
  String? namaPasienDari(String pemeriksaanId) => _namaPasien[pemeriksaanId];

  /// Nama metode dari id metode, atau null bila tidak diketahui.
  String? namaMetodeDari(String metodeId) => _namaMetode[metodeId];

  // ---------------------------------------------------------------------------
  // MEMUAT DATA
  // ---------------------------------------------------------------------------

  /// Memuat satu halaman daftar. [cari] = kata kunci (null / kosong = semua).
  Future<void> muat({int halaman = 1, String? cari}) async {
    _cari = cari;
    await jalankan(() async {
      final hasil = await _service.ambilSemua(halaman: halaman, cari: cari);
      daftar = hasil.data;
      total = hasil.total;
      halamanSekarang = hasil.halamanSekarang;
      halamanTerakhir = hasil.halamanTerakhir;
      await _muatNama(denganMetode: true);
    });
  }

  /// Referensi untuk form tambah: metode KB + pemeriksaan tanpa KB.
  Future<void> muatReferensi() async {
    await jalankan(() async {
      daftarMetode = await _service.ambilMetode();
      _susunNamaMetode();
      daftarPemeriksaan = await _service.ambilPemeriksaanTanpaKb();
      await _muatNama(denganMetode: false);
    });
  }

  /// Satu data KB untuk halaman detail.
  Future<void> muatDetail(String pemeriksaanId) async {
    await jalankan(() async {
      await _ambilDetail(pemeriksaanId);
      await _muatNama(denganMetode: true);
    });
  }

  /// Data KB + daftar metode untuk halaman edit (SATU proses loading).
  Future<void> muatUntukEdit(String pemeriksaanId) async {
    await jalankan(() async {
      await _ambilDetail(pemeriksaanId);
      daftarMetode = await _service.ambilMetode();
      _susunNamaMetode();
      await _muatNama(denganMetode: false);
    });
  }

  /// Menyusun kamus nama metode dari daftarMetode.
  void _susunNamaMetode() {
    final Map<String, String> peta = {};
    for (final MetodeKbModel m in daftarMetode) {
      peta['${m.id}'] = '${m.namaMetode}';
    }
    _namaMetode = peta;
  }

  /// Memuat kamus nama. Hanya pelengkap tampilan, jadi kegagalannya tidak
  /// menggagalkan halaman (nama jatuh ke "Pemeriksaan #id" / "Metode #id").
  /// Nama pasien dimuat sekali per halaman (ganti halaman daftar tidak memuat ulang).
  Future<void> _muatNama({required bool denganMetode}) async {
    if (denganMetode) {
      try {
        daftarMetode = await _service.ambilMetode();
        _susunNamaMetode();
      } on ApiException {
        // diabaikan
      }
    }
    if (!_namaPasienSudahDimuat) {
      try {
        _namaPasien = await _service.ambilNamaPasien();
        _namaPasienSudahDimuat = true;
      } on ApiException {
        // diabaikan
      }
    }
  }

  /// Mengambil detail. Bila server menjawab 404, detail lama dikosongkan agar
  /// halaman tidak menampilkan data yang sudah tidak ada.
  Future<void> _ambilDetail(String pemeriksaanId) async {
    try {
      detail = await _service.ambilDetail(pemeriksaanId);
    } on ApiException catch (e) {
      if (e.tidakDitemukan) {
        detail = null;
      }
      rethrow;
    }
  }

  // ---------------------------------------------------------------------------
  // MENGIRIM DATA (true = berhasil)
  // ---------------------------------------------------------------------------

  /// data: pemeriksaan_id, metode_kb_id, harga, catatan.
  Future<bool> tambah(Map<String, dynamic> data) {
    return kirim(() => _service.tambah(data));
  }

  /// data: metode_kb_id, harga, catatan.
  Future<bool> ubah(String pemeriksaanId, Map<String, dynamic> data) {
    return kirim(() => _service.ubah(pemeriksaanId, data));
  }

  /// Hapus. Daftar lokal ikut diperbarui; bila halaman jadi kosong dan masih
  /// ada halaman sebelumnya, halaman sebelumnya dimuat.
  Future<bool> hapus(String pemeriksaanId) async {
    final bool adaDaftar = daftar.isNotEmpty;

    final bool berhasil = await kirim(() async {
      await _service.hapus(pemeriksaanId);
      daftar.removeWhere((m) => '${m.pemeriksaanId}' == pemeriksaanId);
      if (total > 0) {
        total = total - 1;
      }
    });

    if (berhasil && adaDaftar && daftar.isEmpty && halamanSekarang > 1) {
      await muat(halaman: halamanSekarang - 1, cari: _cari);
    }
    return berhasil;
  }
}