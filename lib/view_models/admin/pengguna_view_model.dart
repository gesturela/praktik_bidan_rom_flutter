import '../../models/pengguna_model.dart';
import '../../services/admin/pengguna_service.dart';
import '../../services/api_client.dart';
import '../base_view_model.dart';

/// View model pengguna (peran Admin).
///
/// Dipakai oleh halaman index (daftar), show, create, dan edit.
/// Semua method `Future<bool>` mengembalikan true bila berhasil; bila gagal,
/// error tersedia lewat [error], [pesanError], dan [kesalahanUntuk].
class PenggunaViewModel extends BaseViewModel {
  final PenggunaService _service = PenggunaService();

  /// Hasil daftar berhalaman terakhir (null sebelum pernah dimuat).
  ApiPage<PenggunaModel>? halaman;

  /// Ringkasan (kartu KPI). Tetap tampil bila pemuatan berikutnya gagal.
  PenggunaRingkasan? ringkasan;

  /// Detail pengguna terakhir yang dimuat (untuk show & edit).
  PenggunaModel? detail;

  // ---------------------------------------------------------------------------
  // MEMUAT DATA
  // ---------------------------------------------------------------------------

  /// Memuat daftar pengguna. Data lama tetap tampil selama pemuatan ulang.
  Future<bool> muat({int halaman = 1, String? cari}) {
    return jalankan(() async {
      final hasil = await _service.ambilSemua(halaman: halaman, cari: cari);
      this.halaman = hasil.halaman;
      if (hasil.ringkasan != null) {
        ringkasan = hasil.ringkasan;
      }
    });
  }

  /// Memuat satu pengguna ke [detail].
  Future<bool> muatDetail(String id) {
    return jalankan(() async {
      detail = await _service.ambilSatu(id);
    });
  }

  // ---------------------------------------------------------------------------
  // MENGIRIM DATA
  // ---------------------------------------------------------------------------

  /// Tambah pengguna baru.
  Future<bool> tambah(Map<String, dynamic> data) {
    return kirim(() async {
      await _service.tambah(data);
    });
  }

  /// Ubah data diri & peran. [detail] diperbarui dengan hasil dari server.
  Future<bool> ubah(String id, Map<String, dynamic> data) {
    return kirim(() async {
      detail = await _service.ubah(id, data);
    });
  }

  /// Hapus pengguna. Gagal dengan 409 bila pengguna sudah punya riwayat.
  Future<bool> hapus(String id) {
    return kirim(() async {
      await _service.hapus(id);
    });
  }

  /// Aktifkan / nonaktifkan akun. Data di [detail] dan [halaman] ikut diperbarui
  /// supaya tampilan langsung berubah tanpa memuat ulang.
  Future<bool> setAktif(String id, bool aktif) {
    return kirim(() async {
      await _service.setAktif(id, aktif);
      _perbaruiStatusLokal(id, aktif);
    });
  }

  /// Reset kata sandi pengguna.
  Future<bool> resetPassword(String id, String kataSandiBaru) {
    return kirim(() async {
      await _service.resetPassword(id, kataSandiBaru);
    });
  }

  // ---------------------------------------------------------------------------
  // FUNGSI BANTU
  // ---------------------------------------------------------------------------

  /// Mengganti nilai `aktif` pada salinan lokal (detail & item di daftar).
  void _perbaruiStatusLokal(String id, bool aktif) {
    final PenggunaModel? d = detail;
    if (d != null && '${d.id}' == id) {
      detail = _salinDenganAktif(d, aktif);
    }

    final ApiPage<PenggunaModel>? h = halaman;
    if (h != null) {
      final List<PenggunaModel> baru = [];
      for (final p in h.data) {
        baru.add('${p.id}' == id ? _salinDenganAktif(p, aktif) : p);
      }
      halaman = ApiPage<PenggunaModel>(
        data: baru,
        halamanSekarang: h.halamanSekarang,
        halamanTerakhir: h.halamanTerakhir,
        perHalaman: h.perHalaman,
        total: h.total,
      );
    }
  }

  /// Membuat salinan model dengan `aktif` berbeda.
  /// Memakai toJson/fromJson agar tidak bergantung pada ada/tidaknya copyWith.
  PenggunaModel _salinDenganAktif(PenggunaModel p, bool aktif) {
    final Map<String, dynamic> json = Map<String, dynamic>.from(p.toJson());
    json['aktif'] = aktif;
    return PenggunaModel.fromJson(json);
  }
}