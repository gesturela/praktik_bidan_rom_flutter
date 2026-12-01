import '../../models/pasien_model.dart';
import '../../services/admin/riwayat_pasien_service.dart';
import '../base_view_model.dart';

// Dipakai view untuk mengetik daftar; bentuknya dijelaskan di service.
export '../../services/admin/riwayat_pasien_service.dart' show RiwayatBaris;

/// View model halaman Admin > Riwayat Pasien (baca saja).
///
/// Dipakai oleh views/admin/riwayat_pasien/index.dart:
///   vm.muat(pasienId)        -> isi [pasien] dan [daftar]
///   vm.cariPasien('siti')    -> untuk dialog "Pilih Pasien"
///   vm.sedangMemuat / vm.adaError / vm.pesanError (dari BaseViewModel)
class RiwayatPasienViewModel extends BaseViewModel {
  final RiwayatPasienService _service = RiwayatPasienService();

  /// Pasien yang sedang dilihat (null bila belum dipilih / gagal dimuat).
  PasienModel? pasien;

  /// Riwayat kunjungan pasien, terbaru -> terlama. Tiap baris gabungan model
  /// kunjungan + pemeriksaan + pengguna (bidan); tidak ada model riwayat.
  List<RiwayatBaris> daftar = [];

  /// Penanda permintaan terbaru. Jika pengguna berganti pasien saat
  /// permintaan lama belum selesai, hasil lama dibuang.
  int _permintaan = 0;

  /// Mengosongkan data lama lalu memuat pasien + riwayatnya.
  /// [pasienId] null / kosong -> hanya mengosongkan (belum ada pasien dipilih).
  Future<void> muat(String? pasienId) async {
    final int nomor = ++_permintaan;

    // Kosongkan dulu supaya data pasien sebelumnya tidak sempat tampil.
    pasien = null;
    daftar = [];

    if (pasienId == null || pasienId.isEmpty) {
      bersihkanError();
      notifyListeners();
      return;
    }

    await jalankan(() async {
      // Berurutan (bukan paralel): bila pasien tidak ada, cukup satu error 404.
      final PasienModel dataPasien = await _service.ambilPasien(pasienId);
      final List<RiwayatBaris> dataRiwayat =
          await _service.ambilRiwayat(pasienId);

      if (nomor != _permintaan) {
        return; // sudah ada permintaan yang lebih baru
      }
      pasien = dataPasien;
      daftar = dataRiwayat;
    });
  }

  /// Mencari pasien untuk dialog pemilih. Tidak mengubah status halaman,
  /// dan melempar ApiException agar bisa ditampilkan oleh dialog.
  Future<List<PasienModel>> cariPasien(String kata) {
    return _service.cariPasien(kata);
  }
}