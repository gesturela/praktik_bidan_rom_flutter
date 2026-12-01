import 'dart:async';

import '../../models/kehamilan_model.dart';
import '../../models/kunjungan_layanan_model.dart';
import '../../models/kunjungan_model.dart';
import '../../models/layanan_model.dart';
import '../../models/pasien_model.dart';
import '../../services/api_client.dart';
import '../../services/staf/kunjungan_service.dart';
import '../base_view_model.dart';

/// View model Kunjungan (peran Staf).
///
/// Dipakai bersama oleh index.dart, create.dart, edit.dart, dan show.dart
/// (masing-masing membuat instance sendiri lewat ChangeNotifierProvider).
class KunjunganViewModel extends BaseViewModel {
  final KunjunganService _service = KunjunganService();

  // ---------------------------------------------------------------------------
  // STATE
  // ---------------------------------------------------------------------------

  // --- index.dart
  ApiPage<KunjunganModel>? halaman;
  Map<String, int> ringkasan = {};

  /// Cache nama pasien (kunci: pasien_id). KunjunganModel tidak membawa nama,
  /// jadi nama diambil dari PasienModel lewat /staf/pasien/{id}.
  Map<String, String> namaPasienPer = {};

  // --- create.dart / edit.dart / show.dart
  List<LayananModel> daftarLayanan = [];
  List<PasienModel> hasilPasien = [];
  bool sedangMencariPasien = false;
  List<KehamilanModel> daftarKehamilan = [];
  bool sedangMemuatKehamilan = false;

  // --- show.dart
  List<KunjunganLayananModel> daftarLayananKunjungan = [];

  // --- hasil simpan (create.dart)
  String? idKunjunganBaru;
  int? noAntrianBaru;

  // Penanda permintaan terbaru: jawaban lama yang datang terlambat diabaikan
  // (mis. pengguna mengetik cepat atau mengganti pasien).
  int _urutanCariPasien = 0;
  int _urutanKehamilan = 0;
  bool _dibuang = false;

  @override
  void dispose() {
    _dibuang = true;
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // DAFTAR (index.dart)
  // ---------------------------------------------------------------------------

  /// GET /staf/kunjungan. [tanggal] berformat 'yyyy-MM-dd'.
  Future<bool> muat({
    int page = 1,
    String? cari,
    String? status,
    String? tanggal,
  }) {
    return jalankan(() async {
      final KunjunganDaftar hasil = await _service.ambilSemua(
        page: page,
        cari: cari,
        status: status,
        tanggal: tanggal,
      );
      halaman = hasil.halaman;
      ringkasan = hasil.ringkasan;
      unawaited(muatNamaPasien(
        hasil.halaman.data.map((k) => k.pasienId.toString()),
      ));
    });
  }

  /// Mengisi [namaPasienPer] untuk id yang belum ada. Kegagalan diabaikan
  /// (tampilan memakai 'Pasien #id' sebagai cadangan).
  Future<void> muatNamaPasien(Iterable<String> ids) async {
    final Set<String> baru =
        ids.where((id) => !namaPasienPer.containsKey(id)).toSet();
    if (baru.isEmpty) {
      return;
    }
    await Future.wait(baru.map((id) async {
      try {
        final PasienModel p = await _service.ambilPasien(id);
        namaPasienPer[id] = p.nama;
      } catch (_) {}
    }));
    if (_dibuang) {
      return;
    }
    notifyListeners();
  }

  /// PATCH /staf/kunjungan/{id}/batal. Pemanggil memuat ulang daftar sendiri.
  Future<bool> batal(String id) {
    return kirim(() => _service.batal(id));
  }

  // ---------------------------------------------------------------------------
  // DETAIL (edit.dart / show.dart)
  // ---------------------------------------------------------------------------

  /// GET /staf/kunjungan/{id}. Null bila gagal (lihat [error]).
  Future<KunjunganModel?> ambilDetail(String id) async {
    KunjunganModel? hasil;
    await jalankan(() async {
      hasil = await _service.ambilDetail(id);
    });
    return hasil;
  }

  /// GET /staf/pasien/{id}. Null bila gagal (lihat [error]).
  Future<PasienModel?> ambilPasien(String id) async {
    PasienModel? hasil;
    await jalankan(() async {
      hasil = await _service.ambilPasien(id);
    });
    return hasil;
  }

  /// GET /staf/kunjungan-layanan?kunjungan_id=
  Future<bool> muatLayananKunjungan(String kunjunganId) {
    return jalankan(() async {
      daftarLayananKunjungan = await _service.ambilLayananKunjungan(kunjunganId);
      // Nama layanan diambil dari referensi layanan (LayananModel.namaLayanan).
      if (daftarLayanan.isEmpty) {
        try {
          daftarLayanan = await _service.ambilLayanan();
        } catch (_) {}
      }
    });
  }

  // ---------------------------------------------------------------------------
  // REFERENSI FORM (create.dart / edit.dart)
  // ---------------------------------------------------------------------------

  /// GET /staf/referensi/layanan
  Future<bool> muatLayanan() {
    return jalankan(() async {
      daftarLayanan = await _service.ambilLayanan();
    });
  }

  /// GET /staf/pasien?cari=. Kata kosong mengosongkan hasil tanpa memanggil API.
  /// Kegagalan pencarian cukup mengosongkan hasil (tidak memunculkan error
  /// global agar tidak mengganggu pengisian form).
  Future<void> cariPasien(String kata) async {
    final String kunci = kata.trim();
    final int urutan = ++_urutanCariPasien;

    if (kunci.isEmpty) {
      hasilPasien = [];
      sedangMencariPasien = false;
      notifyListeners();
      return;
    }

    sedangMencariPasien = true;
    notifyListeners();

    List<PasienModel> hasil = [];
    try {
      hasil = await _service.cariPasien(kunci);
    } catch (_) {
      hasil = [];
    }

    if (urutan != _urutanCariPasien) {
      return; // sudah ada pencarian yang lebih baru
    }
    hasilPasien = hasil;
    sedangMencariPasien = false;
    notifyListeners();
  }

  /// GET /staf/kehamilan?pasien_id=. Gagal -> daftar dikosongkan.
  Future<void> muatKehamilan(String pasienId) async {
    final int urutan = ++_urutanKehamilan;

    sedangMemuatKehamilan = true;
    daftarKehamilan = [];
    notifyListeners();

    List<KehamilanModel> hasil = [];
    try {
      hasil = await _service.ambilKehamilanPasien(pasienId);
    } catch (_) {
      hasil = [];
    }

    if (urutan != _urutanKehamilan) {
      return;
    }
    daftarKehamilan = hasil;
    sedangMemuatKehamilan = false;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // SIMPAN & UBAH
  // ---------------------------------------------------------------------------

  /// POST /staf/kunjungan. Bila berhasil, [idKunjunganBaru] dan [noAntrianBaru] terisi.
  Future<bool> simpan(Map<String, dynamic> data) {
    idKunjunganBaru = null;
    noAntrianBaru = null;

    return kirim(() async {
      final Map<String, dynamic> hasil = await _service.tambah(data);
      idKunjunganBaru = KunjunganService.idDari(hasil);
      noAntrianBaru = KunjunganService.noAntrianDari(hasil);
    });
  }

  /// PUT /staf/kunjungan/{id}. Body: {tanggal, kehamilan_id}.
  Future<bool> ubah(String id, Map<String, dynamic> data) {
    return kirim(() => _service.ubah(id, data));
  }
}