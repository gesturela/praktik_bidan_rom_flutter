import '../../models/kunjungan_layanan_model.dart';
import '../../models/kunjungan_model.dart';
import '../../models/pasien_model.dart';
import '../../services/admin/kunjungan_service.dart';
import '../base_view_model.dart';

/// View model kunjungan (admin, read only). Dipakai oleh
/// views/admin/kunjungan/index.dart dan show.dart.
///
/// Setiap halaman membuat instance-nya sendiri (ChangeNotifierProvider di
/// view), jadi state daftar dan state detail tidak saling mengganggu.
///
/// Pemakaian di view:
///   await vm.muat(halaman: 2, cari: 'siti', status: 'selesai');   // index
///   await vm.muatDetail('12');                                    // show
class KunjunganViewModel extends BaseViewModel {
  final KunjunganService _service = KunjunganService();

  // ---------------------------------------------------------------------------
  // STATE: DAFTAR (index)
  // ---------------------------------------------------------------------------

  List<KunjunganModel> _daftar = [];
  Map<String, String> _namaPasienDaftar = {};
  KunjunganRingkasan? _ringkasan;
  int _halamanSekarang = 1;
  int _halamanTerakhir = 1;
  int _total = 0;

  /// Penanda permintaan terbaru. Jawaban permintaan lama (mis. pengguna
  /// mengetik cepat atau pindah halaman cepat) diabaikan agar tidak menimpa
  /// data yang lebih baru.
  int _nomorMuat = 0;

  /// Isi halaman yang sedang tampil.
  List<KunjunganModel> get daftar => _daftar;
  int get halamanSekarang => _halamanSekarang;
  int get halamanTerakhir => _halamanTerakhir;

  /// Total data yang cocok dengan filter (seluruh halaman).
  int get total => _ringkasan?.total ?? _total;

  // Hitungan KPI. Memakai 'ringkasan' dari server (akurat untuk seluruh data).
  // Jika server tidak mengirimnya, dihitung dari halaman yang tampil saja.
  int get jumlahSelesai => _ringkasan?.selesai ?? _hitung(['selesai']);
  int get jumlahBerjalan =>
      _ringkasan?.berjalan ?? _hitung(['menunggu', 'dipanggil', 'diperiksa']);
  int get jumlahBatal => _ringkasan?.batal ?? _hitung(['batal']);

  /// Nama pasien untuk satu kunjungan (kosong jika tidak dikirim API).
  String namaPasien(KunjunganModel k) {
    final KunjunganDetail? d = _detail;
    if (d != null && d.kunjungan.id == k.id) {
      return d.namaPasien;
    }
    return _namaPasienDaftar[k.id.toString()] ?? '';
  }

  /// Memuat satu halaman daftar kunjungan.
  /// Mengembalikan true jika berhasil. Bila gagal, daftar lama dipertahankan
  /// (view yang memutuskan: toast, atau tampilan error jika daftar kosong).
  Future<bool> muat({
    int halaman = 1,
    String? cari,
    String? status,
    DateTime? tanggal,
  }) {
    final int nomor = ++_nomorMuat;

    return jalankan(() async {
      final KunjunganDaftar hasil = await _service.ambilSemua(
        halaman: halaman,
        cari: cari,
        status: status,
        tanggal: tanggal,
      );

      // Sudah ada permintaan yang lebih baru: buang jawaban ini.
      if (nomor != _nomorMuat) {
        return;
      }

      _daftar = hasil.halaman.data;
      _namaPasienDaftar = hasil.namaPasien;
      _ringkasan = hasil.ringkasan;
      _halamanSekarang = hasil.halaman.halamanSekarang;
      _halamanTerakhir = hasil.halaman.halamanTerakhir;
      _total = hasil.halaman.total;
    });
  }

  int _hitung(List<String> status) {
    int jumlah = 0;
    for (final k in _daftar) {
      final String s = k.status.toString().split('.').last.toLowerCase();
      if (status.contains(s)) {
        jumlah = jumlah + 1;
      }
    }
    return jumlah;
  }

  // ---------------------------------------------------------------------------
  // STATE: DETAIL (show)
  // ---------------------------------------------------------------------------

  KunjunganDetail? _detail;

  /// null selama belum dimuat atau jika gagal.
  KunjunganModel? get detail => _detail?.kunjungan;

  /// Data pasien dari kunjungan yang sedang dilihat.
  PasienModel? get pasien => _detail?.pasien;

  /// Layanan yang dicatat pada kunjungan yang sedang dilihat.
  List<KunjunganLayananModel> get layanan => _detail?.layanan ?? const [];

  /// Nama pengguna yang mendaftarkan kunjungan (kosong jika tidak dikirim API).
  String namaPendaftar(KunjunganModel k) => _detail?.namaPendaftar ?? '';

  /// Nama layanan untuk satu baris layanan kunjungan.
  String namaLayanan(KunjunganLayananModel l) {
    return _detail?.namaLayanan[l.layananId.toString()] ?? '';
  }

  /// Memuat detail satu kunjungan. Detail lama dikosongkan lebih dulu agar
  /// halaman tidak sempat menampilkan data kunjungan lain.
  Future<bool> muatDetail(String id) {
    _detail = null;

    return jalankan(() async {
      _detail = await _service.ambilDetail(id);
    });
  }
}