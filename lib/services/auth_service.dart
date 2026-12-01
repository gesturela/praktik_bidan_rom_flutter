import 'dart:convert';

import '../models/pengguna_model.dart';
import 'api_client.dart';
import 'api_exception.dart';

/// Hasil login (juga dipakai untuk memulihkan sesi).
///
/// PenggunaModel hanya berisi kolom tabel `pengguna`, jadi nama peran
/// (admin / bidan / staf / owner) dibawa terpisah di [namaPeran].
/// Nilai inilah yang dipakai router untuk guard peran.
class LoginResult {
  final String token;
  final PenggunaModel pengguna;
  final String namaPeran; // huruf kecil

  const LoginResult({
    required this.token,
    required this.pengguna,
    required this.namaPeran,
  });
}

/// Login & logout ke API.
///
/// Endpoint (lihat routes/api.php & AuthController.php):
///   POST /login    (publik, dibatasi 5x per menit)
///                  gagal: 401 kredensial salah, 403 akun nonaktif / tanpa peran,
///                         422 input kosong, 429 terlalu banyak percobaan
///   POST /logout   (wajib token)
///
/// Token disimpan oleh service ini (karena ApiClient membacanya dari
/// TokenStorage). Data pengguna juga disimpan agar sesi bisa dipulihkan
/// saat aplikasi dibuka lagi (AuthViewModel.restoreSession).
class AuthService {
  final ApiClient _api = ApiClient();

  /// Login. Melempar [ApiException] bila gagal (lihat kode di atas).
  Future<LoginResult> login(String username, String kataSandi) async {
    final dynamic json = await _api.post(
      '/login',
      data: {
        'username': username,
        'kata_sandi': kataSandi,
      },
    );

    // Bentuk respons dari AuthController::login:
    //   {
    //     "status": true,
    //     "message": "Login berhasil.",
    //     "data": { "token": "...", "user": { id, nama, username, no_hp,
    //                                         aktif, peran_id, nama_peran } }
    //   }
    final Map<String, dynamic> isi = _keMap(ApiClient.ambilData(json));

    final dynamic token = isi['token'];
    final dynamic dataUser = isi['user'];

    if (token is! String || dataUser is! Map) {
      throw const ApiException(
        pesan: 'Respons login dari server tidak sesuai. Hubungi administrator.',
      );
    }

    final Map<String, dynamic> dataPengguna = _keMap(dataUser);
    final String namaPeran = _bacaNamaPeran(dataPengguna);
    final PenggunaModel pengguna = _buatPengguna(dataPengguna);

    // Simpan agar bisa dipulihkan & agar request berikutnya membawa token.
    await TokenStorage.simpanToken(token);
    await TokenStorage.simpanPengguna(jsonEncode(dataPengguna));

    return LoginResult(
      token: token,
      pengguna: pengguna,
      namaPeran: namaPeran,
    );
  }

  /// Logout. Token di server dicabut; data lokal SELALU dihapus walau
  /// request gagal (misalnya tidak ada internet), supaya pengguna tetap bisa keluar.
  Future<void> logout() async {
    try {
      await _api.post('/logout');
    } on ApiException {
      // Diabaikan: yang penting data lokal dibersihkan.
    } finally {
      await TokenStorage.hapusSemua();
    }
  }

  /// Membaca sesi yang tersimpan (untuk AuthViewModel.restoreSession).
  /// Mengembalikan null jika belum ada token / data, atau datanya rusak.
  Future<LoginResult?> ambilSesiTersimpan() async {
    final String? token = await TokenStorage.ambilToken();
    final String? teks = await TokenStorage.ambilPengguna();

    if (token == null || token.isEmpty || teks == null) {
      return null;
    }

    try {
      final Map<String, dynamic> dataPengguna = _keMap(jsonDecode(teks));
      return LoginResult(
        token: token,
        pengguna: _buatPengguna(dataPengguna),
        namaPeran: _bacaNamaPeran(dataPengguna),
      );
    } catch (_) {
      // Data rusak -> anggap belum login.
      await TokenStorage.hapusSemua();
      return null;
    }
  }

  /// Mengambil 'nama_peran' dari data pengguna, dijadikan huruf kecil.
  String _bacaNamaPeran(Map<String, dynamic> dataPengguna) {
    final dynamic nilai = dataPengguna['nama_peran'];
    if (nilai is String) {
      return nilai.toLowerCase();
    }
    return '';
  }

  /// Membuat PenggunaModel dari data login.
  /// API tidak pernah mengirim kata sandi, sedangkan model mewajibkan kolom
  /// 'kata_sandi'. Karena itu diisi teks kosong agar tidak menjadi "null".
  PenggunaModel _buatPengguna(Map<String, dynamic> dataPengguna) {
    final Map<String, dynamic> salinan = Map<String, dynamic>.from(dataPengguna);
    salinan['kata_sandi'] = '';
    return PenggunaModel.fromJson(salinan);
  }

  /// Mengubah dynamic menjadi Map<String, dynamic>.
  Map<String, dynamic> _keMap(dynamic nilai) {
    if (nilai is Map) {
      return Map<String, dynamic>.from(nilai);
    }
    return <String, dynamic>{};
  }
}