import '../../models/resep_obat_model.dart';
import '../../services/bidan/resep_service.dart';
import '../base_view_model.dart';

/// View model Resep Obat (Bidan).
///
/// Dipakai oleh halaman index, create, edit, dan show.
///
///   index  : muat(), hapus()
///   create : simpan()
///   edit   : muatDetail(), ubah()
///   show   : muatDetail(), hapus()
///
/// Semua method mengembalikan true jika berhasil, false jika gagal
/// (detail error ada di `error`, `pesanError`, dan `kesalahanUntuk('kolom')`).
class BidanResepViewModel extends BaseViewModel {
  final BidanResepService _service = BidanResepService();

  // ---------------------------------------------------------------------------
  // STATE
  // ---------------------------------------------------------------------------

  /// Daftar resep halaman yang sedang dibuka (untuk index).
  List<ResepObatModel> daftar = [];

  int halamanSekarang = 1;
  int halamanTerakhir = 1;
  int total = 0;

  /// Satu resep (untuk show & edit).
  ResepObatModel? detail;

  /// Nomor permintaan muat() terakhir. Dipakai untuk mengabaikan jawaban lama
  /// bila pengguna mengetik pencarian cepat (jawaban lambat tidak menimpa
  /// jawaban yang lebih baru).
  int _nomorMuat = 0;

  // ---------------------------------------------------------------------------
  // MEMUAT DATA
  // ---------------------------------------------------------------------------

  /// Memuat daftar resep berhalaman.
  Future<bool> muat({
    String? pemeriksaanId,
    int halaman = 1,
    String? cari,
  }) {
    _nomorMuat++;
    final int nomor = _nomorMuat;

    return jalankan(() async {
      final hasil = await _service.ambilSemua(
        pemeriksaanId: pemeriksaanId,
        halaman: halaman,
        cari: cari,
      );

      // Ada permintaan yang lebih baru: jawaban ini dibuang.
      if (nomor != _nomorMuat) {
        return;
      }

      daftar = hasil.data;
      halamanSekarang = hasil.halamanSekarang;
      halamanTerakhir = hasil.halamanTerakhir;
      total = hasil.total;
    });
  }

  /// Memuat satu resep ke [detail].
  Future<bool> muatDetail(String pemeriksaanId, String obatId) {
    detail = null;

    return jalankan(() async {
      detail = await _service.ambilSatu(pemeriksaanId, obatId);
    });
  }

  // ---------------------------------------------------------------------------
  // MENGIRIM DATA
  // ---------------------------------------------------------------------------

  /// Tambah resep.
  /// [data]: pemeriksaan_id, obat_id, dosis, jumlah, harga_satuan.
  Future<bool> simpan(Map<String, dynamic> data) {
    return kirim(() async {
      await _service.tambah(data);
    });
  }

  /// Ubah resep. [data]: dosis, jumlah, harga_satuan.
  Future<bool> ubah(
    String pemeriksaanId,
    String obatId,
    Map<String, dynamic> data,
  ) {
    return kirim(() async {
      detail = await _service.ubah(pemeriksaanId, obatId, data);
    });
  }

  /// Hapus resep. Pada kasus berhasil, item juga dibuang dari [daftar]
  /// dan [total] dikurangi, supaya tampilan langsung benar sebelum dimuat ulang.
  Future<bool> hapus(ResepObatModel item) {
    return kirim(() async {
      await _service.hapus('${item.pemeriksaanId}', '${item.obatId}');

      final List<ResepObatModel> sisa = [];
      for (final r in daftar) {
        final bool sama =
            r.pemeriksaanId == item.pemeriksaanId && r.obatId == item.obatId;
        if (!sama) {
          sisa.add(r);
        }
      }
      daftar = sisa;

      if (total > 0) {
        total = total - 1;
      }
      if (detail != null &&
          detail!.pemeriksaanId == item.pemeriksaanId &&
          detail!.obatId == item.obatId) {
        detail = null;
      }
    });
  }
}