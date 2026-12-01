import '../../models/alergi_pasien_model.dart';
import '../../services/admin/alergi_pasien_service.dart';
import '../base_view_model.dart';

/// ViewModel alergi pasien (Admin). Dipakai oleh index, create, edit, dan show.
/// Dibuat per halaman (ChangeNotifierProvider di tiap view), jadi tidak perlu
/// didaftarkan di main.dart.
///
///   index  : muat(halaman:, cari:, pasienId:), hapus(pasienId, namaAlergi)
///   create : simpan(data)
///   edit   : muatDetail(pasienId, namaAlergi), ubah(pasienId, namaAlergi, data)
///   show   : muatDetail(pasienId, namaAlergi), hapus(pasienId, namaAlergi)
///
/// Semua method yang memanggil server memakai jalankan() (memuat) atau
/// kirim() (menyimpan) dari [BaseViewModel], sehingga error API otomatis
/// tersimpan di `error` dan dapat dibaca view (pesanError, validasiGagal,
/// konflik, tidakDitemukan, dst.).
class AlergiPasienViewModel extends BaseViewModel {
  final AlergiPasienService _service = AlergiPasienService();

  // ---------------------------------------------------------------------------
  // STATE
  // ---------------------------------------------------------------------------

  List<AlergiPasienModel> _daftar = [];
  AlergiPasienModel? _alergi;

  int _halamanSekarang = 1;
  int _halamanTerakhir = 1;
  int _total = 0;

  /// Penanda permintaan terbaru. Jawaban permintaan lama (mis. pencarian atau
  /// filter pasien yang sudah diganti) diabaikan agar tampilan tidak
  /// "melompat" ke hasil usang.
  int _nomorPermintaan = 0;

  /// Daftar alergi pada halaman yang sedang dibuka.
  List<AlergiPasienModel> get daftar => _daftar;

  /// Hasil muatDetail. Null sebelum dimuat atau saat gagal.
  AlergiPasienModel? get alergi => _alergi;

  int get halamanSekarang => _halamanSekarang;
  int get halamanTerakhir => _halamanTerakhir;
  int get total => _total;

  // ---------------------------------------------------------------------------
  // DAFTAR
  // ---------------------------------------------------------------------------

  /// Memuat satu halaman daftar alergi. [pasienId] null = semua pasien,
  /// [cari] kosong / null = tanpa filter kata kunci.
  Future<void> muat({int halaman = 1, String? cari, String? pasienId}) async {
    final int nomor = ++_nomorPermintaan;

    await jalankan(() async {
      final hasil = await _service.ambilSemua(
        halaman: halaman,
        cari: cari,
        pasienId: pasienId,
      );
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

  /// Memuat satu alergi. Data lama dikosongkan lebih dulu agar view
  /// menampilkan skeleton (bukan data alergi sebelumnya).
  Future<void> muatDetail(String pasienId, String namaAlergi) async {
    _alergi = null;
    await jalankan(() async {
      _alergi = await _service.ambilSatu(pasienId, namaAlergi);
    });
  }

  // ---------------------------------------------------------------------------
  // TAMBAH / UBAH / HAPUS
  // ---------------------------------------------------------------------------

  /// Tambah alergi. true = berhasil. Gagal 409 / 422 bila alergi yang sama
  /// sudah tercatat untuk pasien tersebut (cek `error` di view).
  Future<bool> simpan(Map<String, dynamic> data) {
    return kirim(() async {
      _alergi = await _service.tambah(data);
    });
  }

  /// Ubah alergi (keterangan). true = berhasil.
  Future<bool> ubah(
    String pasienId,
    String namaAlergi,
    Map<String, dynamic> data,
  ) {
    return kirim(() async {
      _alergi = await _service.ubah(pasienId, namaAlergi, data);
    });
  }

  /// Hapus alergi. true = berhasil.
  ///
  /// Setelah berhasil, baris dibuang dari daftar lokal dan total dikurangi,
  /// sehingga view dapat langsung memutuskan mundur satu halaman bila kosong.
  Future<bool> hapus(String pasienId, String namaAlergi) {
    return kirim(() async {
      await _service.hapus(pasienId, namaAlergi);

      final int sebelum = _daftar.length;
      _daftar = _daftar
          .where((a) =>
              !(a.pasienId.toString() == pasienId && a.namaAlergi == namaAlergi))
          .toList();
      if (_daftar.length < sebelum && _total > 0) {
        _total = _total - 1;
      }
    });
  }
}