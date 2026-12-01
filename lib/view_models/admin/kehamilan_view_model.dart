import '../../models/kehamilan_model.dart';
import '../../models/pasien_model.dart';
import '../../services/admin/kehamilan_service.dart';
import '../../services/api_exception.dart';
import '../base_view_model.dart';

/// View model kehamilan (peran Admin). Dipakai oleh views/admin/kehamilan:
/// index, create, edit, dan show (masing-masing membuat instance sendiri).
///
/// Status memuat / menyimpan / error diwarisi dari [BaseViewModel]:
///   muat, ambil, cariPasien  -> sedangMemuat
///   simpan, ubah, hapus      -> sedangMenyimpan
class KehamilanViewModel extends BaseViewModel {
  final KehamilanService _service = KehamilanService();

  // ---------------------------------------------------------------------------
  // DATA
  // ---------------------------------------------------------------------------

  /// Daftar halaman sekarang (index).
  List<KehamilanModel> daftar = [];

  /// Info paginasi. [total] = jumlah data SETELAH pencarian / filter.
  int halamanSekarang = 1;
  int halamanTerakhir = 1;
  int total = 0;

  /// Satu kehamilan (show & edit).
  KehamilanModel? kehamilan;

  // Nama pasien per pasien_id, dibaca dari JSON ('nama_pasien'). KehamilanModel
  // sengaja tidak menyimpan nama karena modelnya mewakili tabel apa adanya.
  final Map<int, String> _namaPasien = {};

  /// Nama pasien untuk ditampilkan. Bila belum diketahui: "Pasien #id".
  String namaPasienDari(int pasienId) {
    return _namaPasien[pasienId] ?? 'Pasien #$pasienId';
  }

  /// Hasil pencarian pasien (dialog pilih pasien di create).
  List<PasienModel> daftarPasien = [];

  // ---------------------------------------------------------------------------
  // RINGKASAN (KPI) - tidak ikut berubah saat pencarian / filter
  // ---------------------------------------------------------------------------

  RingkasanKehamilan? _ringkasan;
  String? _ringkasanPasienId;
  bool _ringkasanKadaluarsa = true;

  int get jumlahSemua => _ringkasan?.semua ?? 0;
  int get jumlahAktif => _ringkasan?.aktif ?? 0;
  int get jumlahSelesai => _ringkasan?.selesai ?? 0;
  int get jumlahSegeraLahir => _ringkasan?.segeraLahir ?? 0;

  // Nomor permintaan terakhir: jawaban lama (mis. dari ketikan sebelumnya)
  // tidak boleh menimpa jawaban yang lebih baru.
  int _nomorMuat = 0;

  // ---------------------------------------------------------------------------
  // INDEX
  // ---------------------------------------------------------------------------

  /// Memuat satu halaman daftar. [status]: null (semua) | 'aktif' | 'selesai'.
  Future<void> muat({
    int halaman = 1,
    String? cari,
    String? status,
    String? pasienId,
  }) async {
    final int nomor = ++_nomorMuat;

    await jalankan(() async {
      final hasil = await _service.ambilSemua(
        halaman: halaman,
        cari: cari,
        status: status,
        pasienId: pasienId,
        namaPasien: _namaPasien,
      );

      if (nomor != _nomorMuat) {
        return; // sudah ada permintaan yang lebih baru
      }

      daftar = hasil.data;
      halamanSekarang = hasil.halamanSekarang;
      halamanTerakhir = hasil.halamanTerakhir;
      total = hasil.total;
    });

    await _muatRingkasan(pasienId);
  }

  /// Ringkasan hanya dimuat sekali per pasien (atau setelah ada data dihapus).
  /// Kegagalannya tidak mengganggu daftar: angka KPI tetap 0.
  Future<void> _muatRingkasan(String? pasienId) async {
    final bool perlu = _ringkasan == null ||
        _ringkasanKadaluarsa ||
        _ringkasanPasienId != pasienId;
    if (!perlu) {
      return;
    }

    try {
      _ringkasan = await _service.ambilRingkasan(pasienId: pasienId);
      _ringkasanPasienId = pasienId;
      _ringkasanKadaluarsa = false;
      notifyListeners();
    } on ApiException {
      // Diabaikan: KPI hanya pelengkap.
    } catch (_) {
      // Diabaikan juga (mis. bentuk JSON tidak sesuai model).
    }
  }

  // ---------------------------------------------------------------------------
  // SHOW & EDIT
  // ---------------------------------------------------------------------------

  /// Memuat satu kehamilan ke [kehamilan]. Data lama tetap tampil saat
  /// memuat ulang (pull-to-refresh) agar layar tidak berkedip.
  Future<void> ambil(int id) async {
    if (kehamilan != null && kehamilan!.id != id) {
      kehamilan = null;
    }

    await jalankan(() async {
      kehamilan = await _service.ambil(id, namaPasien: _namaPasien);
    });
  }

  // ---------------------------------------------------------------------------
  // CREATE, UPDATE, DELETE  (true = berhasil)
  // ---------------------------------------------------------------------------

  Future<bool> simpan(Map<String, dynamic> data) {
    return kirim(() => _service.tambah(data));
  }

  Future<bool> ubah(int id, Map<String, dynamic> data) {
    return kirim(() => _service.ubah(id, data));
  }

  Future<bool> hapus(int id) {
    return kirim(() async {
      await _service.hapus(id);

      // Perbarui tampilan lokal; index akan memuat ulang halamannya.
      daftar = daftar.where((k) => k.id != id).toList();
      if (total > 0) {
        total = total - 1;
      }
      _ringkasanKadaluarsa = true;
    });
  }

  // ---------------------------------------------------------------------------
  // PASIEN (form create)
  // ---------------------------------------------------------------------------

  /// Mencari pasien berdasarkan nama. Kata kosong = daftar pasien terbaru.
  Future<void> cariPasien(String kata) async {
    await jalankan(() async {
      daftarPasien = await _service.cariPasien(kata);
    });
  }

  /// Mengambil satu pasien (untuk ?pasien_id= dari rute). Null bila gagal.
  /// Sengaja tidak memakai jalankan() agar tidak memunculkan status error
  /// di form: nama hanya pelengkap, ID tetap sah.
  Future<PasienModel?> ambilPasien(int id) async {
    try {
      return await _service.ambilPasien(id);
    } catch (_) {
      return null;
    }
  }
}