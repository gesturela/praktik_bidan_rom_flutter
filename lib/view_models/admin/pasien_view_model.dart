import '../../models/pasien_model.dart';
import '../../services/admin/pasien_service.dart';
import '../base_view_model.dart';

/// ViewModel data pasien (Admin). Dipakai oleh index, create, edit, dan show.
/// Dibuat per halaman (ChangeNotifierProvider di tiap view), jadi tidak perlu
/// didaftarkan di main.dart.
///
///   index  : muat(halaman:, cari:), hapus(id)
///   create : simpan(data)
///   edit   : muatDetail(id), ubah(id, data)
///   show   : muatDetail(id), hapus(id)
///
/// Semua method yang memanggil server memakai jalankan() (memuat) atau
/// kirim() (menyimpan) dari [BaseViewModel], sehingga error API otomatis
/// tersimpan di `error` dan dapat dibaca view (pesanError, validasiGagal, dst.).
class PasienViewModel extends BaseViewModel {
  final PasienService _service = PasienService();

  // ---------------------------------------------------------------------------
  // STATE
  // ---------------------------------------------------------------------------

  List<PasienModel> _daftar = [];
  PasienModel? _pasien;

  int _halamanSekarang = 1;
  int _halamanTerakhir = 1;
  int _total = 0;

  /// Penanda permintaan terbaru. Jawaban permintaan lama (mis. pencarian
  /// yang sudah diganti) diabaikan agar tampilan tidak "melompat" ke hasil usang.
  int _nomorPermintaan = 0;

  /// Daftar pasien pada halaman yang sedang dibuka.
  List<PasienModel> get daftar => _daftar;

  /// Hasil muatDetail. Null sebelum dimuat atau saat gagal.
  PasienModel? get pasien => _pasien;

  int get halamanSekarang => _halamanSekarang;
  int get halamanTerakhir => _halamanTerakhir;
  int get total => _total;

  // ---------------------------------------------------------------------------
  // DAFTAR
  // ---------------------------------------------------------------------------

  /// Memuat satu halaman daftar pasien. [cari] kosong / null = tanpa filter.
  Future<void> muat({int halaman = 1, String? cari}) async {
    final int nomor = ++_nomorPermintaan;

    await jalankan(() async {
      final hasil = await _service.ambilSemua(halaman: halaman, cari: cari);
      if (nomor != _nomorPermintaan) {
        return; // sudah ada permintaan yang lebih baru
      }
      _daftar = hasil.data;
      _halamanSekarang = hasil.halamanSekarang;
      _halamanTerakhir = hasil.halamanTerakhir;
      _total = hasil.total;
    });
  }

  // ---------------------------------------------------------------------------
  // DETAIL
  // ---------------------------------------------------------------------------

  /// Memuat satu pasien. Data lama dikosongkan lebih dulu agar view
  /// menampilkan skeleton (bukan data pasien sebelumnya).
  Future<void> muatDetail(String id) async {
    _pasien = null;
    await jalankan(() async {
      _pasien = await _service.ambilSatu(id);
    });
  }

  // ---------------------------------------------------------------------------
  // TAMBAH / UBAH / HAPUS
  // ---------------------------------------------------------------------------

  /// Registrasi pasien baru. true = berhasil.
  Future<bool> simpan(Map<String, dynamic> data) {
    return kirim(() async {
      _pasien = await _service.tambah(data);
    });
  }

  /// Ubah data pasien. true = berhasil.
  Future<bool> ubah(String id, Map<String, dynamic> data) {
    return kirim(() async {
      _pasien = await _service.ubah(id, data);
    });
  }

  /// Hapus pasien. true = berhasil. Gagal 409 bila pasien sudah punya
  /// kehamilan / kunjungan (cek `error.konflik` di view).
  ///
  /// Setelah berhasil, baris dibuang dari daftar lokal dan total dikurangi,
  /// sehingga view dapat langsung memutuskan mundur satu halaman bila kosong.
  Future<bool> hapus(int id) {
    return kirim(() async {
      await _service.hapus(id);

      final int sebelum = _daftar.length;
      _daftar = _daftar.where((p) => p.id != id).toList();
      if (_daftar.length < sebelum && _total > 0) {
        _total = _total - 1;
      }
    });
  }
}