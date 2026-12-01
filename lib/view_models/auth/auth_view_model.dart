import '../../services/api_client.dart';
import '../../services/auth_service.dart';
import '../../models/pengguna_model.dart';
import '../base_view_model.dart';

class AuthViewModel extends BaseViewModel {
  final AuthService _service = AuthService();

  PenggunaModel? _pengguna;
  String _namaPeran = '';
  bool _sesiBerakhir = false;

  PenggunaModel? get pengguna => _pengguna;
  String get namaPeran => _namaPeran;
  bool get sudahLogin => _pengguna != null;
  bool get sesiBerakhir => _sesiBerakhir;

  // Dipakai oleh app_router.dart
  bool get isLoggedIn => _pengguna != null;
  String? get peran => _namaPeran.isEmpty ? null : _namaPeran;

  AuthViewModel() {
    // Jika server menjawab 401 saat membawa token -> logout otomatis.
    ApiClient.saatSesiBerakhir = _saatSesiBerakhir;
  }

  Future<void> restoreSession() async {
    final hasil = await _service.ambilSesiTersimpan();
    if (hasil != null) {
      _pengguna = hasil.pengguna;
      _namaPeran = hasil.namaPeran;
    }
    notifyListeners();
  }

  Future<bool> login(String username, String kataSandi) async {
    _sesiBerakhir = false;
    final bool ok = await kirim(() async {
      final hasil = await _service.login(username, kataSandi);
      _pengguna = hasil.pengguna;
      _namaPeran = hasil.namaPeran;
    });
    return ok;
  }

  Future<void> logout() async {
    await _service.logout();
    _pengguna = null;
    _namaPeran = '';
    notifyListeners();
  }

  void _saatSesiBerakhir() {
    if (_pengguna == null) return;
    _service.logout(); // hapus data lokal
    _pengguna = null;
    _namaPeran = '';
    _sesiBerakhir = true;
    notifyListeners();
  }
}