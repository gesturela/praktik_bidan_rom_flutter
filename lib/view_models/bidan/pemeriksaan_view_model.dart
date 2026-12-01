import '../../models/kunjungan_model.dart';
import '../../models/pemeriksaan_model.dart';
import '../../services/bidan/pemeriksaan_service.dart';
import '../base_view_model.dart';

/// View model Pemeriksaan (peran Bidan).
/// Dipakai oleh views/bidan/pemeriksaan/{index,create,edit,show}.dart.
///
/// Model (PemeriksaanModel, KunjunganModel) murni representasi tabel, jadi
/// kolom hasil JOIN dari API (nama_pasien, tanggal_kunjungan, no_antrian,
/// status_kunjungan) disimpan terpisah di sini sebagai Map, dibaca view lewat
/// [relasi] dan [namaPasienKunjungan]. Tidak ada model yang diubah/ditambah.
class PemeriksaanViewModel extends BaseViewModel {
  final PemeriksaanService _service = PemeriksaanService();

  // ---------------------------------------------------------------------------
  // STATE
  // ---------------------------------------------------------------------------

  List<PemeriksaanModel> daftar = [];
  int halamanSekarang = 1;
  int halamanTerakhir = 1;
  int total = 0;

  PemeriksaanModel? detail;

  List<KunjunganModel> kunjunganTersedia = [];

  bool get adaHalamanBerikutnya => halamanSekarang < halamanTerakhir;

  // Data hasil JOIN (kunci = id sebagai teks).
  final Map<String, Map<String, dynamic>> _relasi = {};
  final Map<String, String> _namaPasienKunjungan = {};

  /// Kolom hasil JOIN untuk satu pemeriksaan:
  /// nama_pasien, pasien_id, tanggal_kunjungan, no_antrian, status_kunjungan.
  /// Kosong bila tidak ada.
  Map<String, dynamic> relasi(Object? idPemeriksaan) {
    return _relasi[idPemeriksaan.toString()] ?? const <String, dynamic>{};
  }

  /// Nama pasien untuk satu kunjungan di pilihan halaman Tambah (atau null).
  String? namaPasienKunjungan(Object? idKunjungan) {
    return _namaPasienKunjungan[idKunjungan.toString()];
  }

  PemeriksaanModel _bacaPemeriksaan(Map<String, dynamic> baris) {
    final PemeriksaanModel model = PemeriksaanModel.fromJson(baris);
    _relasi[model.id.toString()] = baris;
    return model;
  }

  KunjunganModel _bacaKunjungan(Map<String, dynamic> baris) {
    final KunjunganModel model = KunjunganModel.fromJson(baris);
    final dynamic nama = baris['nama_pasien'];
    if (nama != null) {
      _namaPasienKunjungan[model.id.toString()] = nama.toString();
    }
    return model;
  }

  // ---------------------------------------------------------------------------
  // INDEX
  // ---------------------------------------------------------------------------

  Future<void> muat({
    int halaman = 1,
    String cari = '',
    String? status,
  }) async {
    await jalankan(() async {
      final hasil = await _service.ambilSemua(
        halaman: halaman,
        cari: cari,
        status: status,
      );

      final List<PemeriksaanModel> baru = [];
      for (final baris in hasil.data) {
        baru.add(_bacaPemeriksaan(baris));
      }
      daftar = baru;
      halamanSekarang = hasil.halamanSekarang;
      halamanTerakhir = hasil.halamanTerakhir;
      total = hasil.total;
    });
  }

  // ---------------------------------------------------------------------------
  // SHOW / EDIT
  // ---------------------------------------------------------------------------

  Future<bool> muatDetail(String id) {
    return jalankan(() async {
      detail = _bacaPemeriksaan(await _service.ambil(id));
    });
  }

  // ---------------------------------------------------------------------------
  // CREATE
  // ---------------------------------------------------------------------------

  Future<bool> muatKunjunganTersedia() {
    return jalankan(() async {
      final baris = await _service.kunjunganTersedia();
      final List<KunjunganModel> baru = [];
      for (final item in baris) {
        baru.add(_bacaKunjungan(item));
      }
      kunjunganTersedia = baru;
    });
  }

  Future<bool> tambah(Map<String, dynamic> data) {
    return kirim(() async {
      await _service.tambah(data);
    });
  }

  Future<bool> ubah(String id, Map<String, dynamic> data) {
    return kirim(() async {
      detail = _bacaPemeriksaan(await _service.ubah(id, data));
    });
  }

  // ---------------------------------------------------------------------------
  // SELESAI
  // ---------------------------------------------------------------------------

  Future<bool> selesai(PemeriksaanModel pemeriksaan) {
    return kirim(() async {
      await _service.selesai(pemeriksaan.id.toString());
    });
  }
}