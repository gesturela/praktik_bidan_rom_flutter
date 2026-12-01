import '../../models/obat_model.dart';
import '../../models/pengguna_model.dart';
import '../../models/penyesuaian_stok_model.dart';
import '../../services/auth_service.dart';
import '../../services/staf/penyesuaian_stok_service.dart';
import '../base_view_model.dart';

/// View model Penyesuaian Stok (peran Staf).
///
/// Dipakai oleh tiga halaman:
///   index.dart  -> muat(), daftar, halamanSekarang, halamanTerakhir, total
///   create.dart -> muatReferensi(), daftarObat, tambah()
///   show.dart   -> muatDetail(), detail
/// ditambah namaObat() / namaPencatat() untuk mengubah id menjadi nama.
///
/// Hanya memakai model yang sudah ada (PenyesuaianStokModel, ObatModel,
/// PenggunaModel). Status memuat/menyimpan & error dari BaseViewModel.
class PenyesuaianStokViewModel extends BaseViewModel {
  final StafPenyesuaianStokService _service = StafPenyesuaianStokService();
  final AuthService _auth = AuthService();

  // ---------------------------------------------------------------------------
  // DATA (dibaca view)
  // ---------------------------------------------------------------------------

  /// Data halaman yang sedang tampil di index.
  List<PenyesuaianStokModel> daftar = [];
  int halamanSekarang = 1;
  int halamanTerakhir = 1;
  int total = 0;

  /// Data yang sedang tampil di halaman detail (null = belum dimuat).
  PenyesuaianStokModel? detail;

  /// Isi dropdown obat di form, sekaligus kamus id -> nama obat.
  List<ObatModel> daftarObat = [];

  /// Pengguna yang sedang login (untuk menampilkan nama pencatat).
  PenggunaModel? _penggunaSaatIni;

  bool _referensiTermuat = false;

  // ---------------------------------------------------------------------------
  // INDEX
  // ---------------------------------------------------------------------------

  /// Memuat satu halaman daftar. Nama obat ikut dimuat (diam-diam) supaya
  /// tabel bisa menampilkan nama, bukan id.
  Future<void> muat({int halaman = 1, String? cari}) async {
    await jalankan(() async {
      final Future<void> muatNama = _muatReferensiDiam();

      final hasil = await _service.ambilSemua(halaman: halaman, cari: cari);
      daftar = hasil.data;
      halamanSekarang = hasil.halamanSekarang;
      halamanTerakhir = hasil.halamanTerakhir;
      total = hasil.total;

      await muatNama;
    });
  }

  // ---------------------------------------------------------------------------
  // SHOW
  // ---------------------------------------------------------------------------

  /// Memuat satu penyesuaian. Error 404 ada di `error.tidakDitemukan`.
  Future<void> muatDetail(String id) async {
    await jalankan(() async {
      detail = null;
      final Future<void> muatNama = _muatReferensiDiam();

      detail = await _service.ambilSatu(id);

      await muatNama;
    });
  }

  // ---------------------------------------------------------------------------
  // CREATE
  // ---------------------------------------------------------------------------

  /// Memuat daftar obat untuk form. Berbeda dengan muat(), kegagalan di sini
  /// DITAMPILKAN (adaError), karena form tidak bisa dipakai tanpa daftar obat.
  Future<void> muatReferensi() async {
    await jalankan(() async {
      daftarObat = await _service.ambilObat();
      await _muatPenggunaSaatIni();
      _referensiTermuat = true;
    });
  }

  /// Menyimpan penyesuaian baru. true = berhasil.
  /// [data] = {obat_id, jumlah (bertanda), alasan}.
  /// Error 422 tersedia lewat kesalahanUntuk('obat_id' / 'jumlah' / 'alasan').
  Future<bool> tambah(Map<String, dynamic> data) {
    return kirim(() => _service.tambah(data));
  }

  // ---------------------------------------------------------------------------
  // ID -> NAMA
  // ---------------------------------------------------------------------------

  /// Nama obat dari id. Jika belum termuat: "Obat #id".
  String namaObat(int obatId) {
    for (final ObatModel obat in daftarObat) {
      if (obat.id == obatId) {
        return obat.namaObat;
      }
    }
    return 'Obat #$obatId';
  }

  /// Nama pencatat dari id pengguna.
  /// Nama pengguna yang sedang login diketahui; pengguna lain tampil "Staf #id"
  /// karena peran staf tidak punya endpoint daftar pengguna.
  String namaPencatat(int penggunaId) {
    final PenggunaModel? saya = _penggunaSaatIni;
    if (saya != null && saya.id == penggunaId) {
      return saya.nama;
    }
    return 'Staf #$penggunaId';
  }

  // ---------------------------------------------------------------------------
  // FUNGSI BANTU
  // ---------------------------------------------------------------------------

  /// Memuat nama-nama tanpa menggagalkan halaman: bila gagal, tampilan
  /// cukup memakai cadangan "Obat #id" / "Staf #id".
  Future<void> _muatReferensiDiam() async {
    if (_referensiTermuat) {
      return;
    }
    try {
      daftarObat = await _service.ambilObat();
      await _muatPenggunaSaatIni();
      _referensiTermuat = true;
    } catch (_) {
      // Diabaikan dengan sengaja (lihat komentar di atas).
    }
  }

  /// Membaca pengguna yang sedang login dari sesi tersimpan.
  Future<void> _muatPenggunaSaatIni() async {
    final LoginResult? sesi = await _auth.ambilSesiTersimpan();
    if (sesi != null) {
      _penggunaSaatIni = sesi.pengguna;
    }
  }
}