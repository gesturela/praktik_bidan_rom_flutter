import 'package:flutter/foundation.dart';

import '../services/api_exception.dart';

/// Kelas dasar semua view model.
///
/// Menyediakan:
///  - status memuat data      : sedangMemuat  (spinner satu halaman / daftar)
///  - status mengirim data    : sedangMenyimpan (spinner di tombol Simpan / Hapus)
///  - penanganan error API    : pesanError, kesalahanUntuk('kolom')
///  - pengaman notifyListeners setelah view model di-dispose
///
/// Contoh pemakaian di view model turunan:
///
///   class PasienViewModel extends BaseViewModel {
///     final _service = PasienService();
///     List<PasienModel> daftar = [];
///
///     Future<void> muat() async {
///       await jalankan(() async {
///         final hasil = await _service.ambilSemua();
///         daftar = hasil.data;
///       });
///     }
///
///     Future<bool> simpan(Map<String, dynamic> data) {
///       return kirim(() => _service.tambah(data));   // true = berhasil
///     }
///   }
///
/// Contoh di view:
///
///   if (vm.sedangMemuat) return const CircularProgressIndicator();
///   if (vm.adaError)     return Text(vm.pesanError!);
///   TextField(decoration: InputDecoration(errorText: vm.kesalahanUntuk('nama')))
class BaseViewModel extends ChangeNotifier {
  bool _sedangMemuat = false;
  bool _sedangMenyimpan = false;
  bool _sudahDispose = false;
  ApiException? _error;

  // ---------------------------------------------------------------------------
  // STATUS (hanya dibaca oleh view)
  // ---------------------------------------------------------------------------

  /// true selama data sedang diambil dari server.
  bool get sedangMemuat => _sedangMemuat;

  /// true selama data sedang dikirim ke server (simpan / ubah / hapus).
  bool get sedangMenyimpan => _sedangMenyimpan;

  /// true jika salah satu proses sedang berjalan.
  bool get sibuk => _sedangMemuat || _sedangMenyimpan;

  /// true jika proses terakhir gagal.
  bool get adaError => _error != null;

  /// Error terakhir lengkap (kode status, dll). Null jika tidak ada.
  ApiException? get error => _error;

  /// Pesan error terakhir untuk ditampilkan ke pengguna. Null jika tidak ada.
  String? get pesanError {
    if (_error == null) {
      return null;
    }
    return _error!.pesan;
  }

  /// Pesan error untuk satu kolom form (hasil validasi 422), atau null.
  String? kesalahanUntuk(String namaField) {
    if (_error == null) {
      return null;
    }
    return _error!.kesalahanUntuk(namaField);
  }

  // ---------------------------------------------------------------------------
  // MENJALANKAN PROSES
  // ---------------------------------------------------------------------------

  /// Untuk MEMUAT data (daftar, detail, dashboard).
  /// Mengatur sedangMemuat dan menangkap error.
  /// Mengembalikan true jika berhasil, false jika gagal.
  Future<bool> jalankan(Future<void> Function() tugas) async {
    _sedangMemuat = true;
    _error = null;
    notifyListeners();

    final bool berhasil = await _eksekusi(tugas);

    _sedangMemuat = false;
    notifyListeners();
    return berhasil;
  }

  /// Untuk MENGIRIM data (tambah, ubah, hapus, aksi seperti panggil / batal).
  /// Mengatur sedangMenyimpan dan menangkap error.
  /// Mengembalikan true jika berhasil, false jika gagal.
  Future<bool> kirim(Future<void> Function() tugas) async {
    _sedangMenyimpan = true;
    _error = null;
    notifyListeners();

    final bool berhasil = await _eksekusi(tugas);

    _sedangMenyimpan = false;
    notifyListeners();
    return berhasil;
  }

  /// Menjalankan tugas sambil menangkap error. Dipakai jalankan() dan kirim().
  Future<bool> _eksekusi(Future<void> Function() tugas) async {
    try {
      await tugas();
      return true;
    } on ApiException catch (e) {
      _error = e;
      return false;
    } catch (e) {
      // Error di luar API (mis. data JSON tidak sesuai model).
      _error = const ApiException(
        pesan: 'Terjadi kesalahan yang tidak terduga. Silakan coba lagi.',
      );
      debugPrint('Error tak terduga di $runtimeType: $e');
      return false;
    }
  }

  /// Menghapus error (mis. saat pengguna mulai mengetik ulang di form).
  void bersihkanError() {
    if (_error == null) {
      return;
    }
    _error = null;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // PENGAMAN DISPOSE
  // ---------------------------------------------------------------------------

  /// Request bisa selesai SETELAH halaman ditutup. Memanggil notifyListeners
  /// pada view model yang sudah di-dispose menyebabkan error, jadi dicegah di sini.
  @override
  void notifyListeners() {
    if (_sudahDispose) {
      return;
    }
    super.notifyListeners();
  }

  @override
  void dispose() {
    _sudahDispose = true;
    super.dispose();
  }
}