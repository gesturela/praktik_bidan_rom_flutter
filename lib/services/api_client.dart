import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api_exception.dart';

// =============================================================================
// PENYIMPANAN TOKEN & DATA PENGGUNA
// =============================================================================

/// Menyimpan token login dan data pengguna di penyimpanan aman perangkat
/// (Keychain di iOS, Keystore di Android), supaya sesi tetap ada walau
/// aplikasi ditutup.
class TokenStorage {
  TokenStorage._();

  static const FlutterSecureStorage _penyimpanan = FlutterSecureStorage();

  static const String _kunciToken = 'token';
  static const String _kunciPengguna = 'pengguna';

  static Future<void> simpanToken(String token) {
    return _penyimpanan.write(key: _kunciToken, value: token);
  }

  static Future<String?> ambilToken() {
    return _penyimpanan.read(key: _kunciToken);
  }

  /// Data pengguna disimpan sebagai teks JSON.
  static Future<void> simpanPengguna(String jsonPengguna) {
    return _penyimpanan.write(key: _kunciPengguna, value: jsonPengguna);
  }

  static Future<String?> ambilPengguna() {
    return _penyimpanan.read(key: _kunciPengguna);
  }

  /// Dipakai saat logout atau sesi berakhir.
  static Future<void> hapusSemua() async {
    await _penyimpanan.delete(key: _kunciToken);
    await _penyimpanan.delete(key: _kunciPengguna);
  }
}

// =============================================================================
// HALAMAN HASIL (PAGINATION)
// =============================================================================

/// Hasil daftar berhalaman dari API (format paginate Laravel).
/// `data` sudah berupa object model (bukan Map mentah).
class ApiPage<T> {
  final List<T> data;
  final int halamanSekarang;
  final int halamanTerakhir;
  final int perHalaman;
  final int total;

  const ApiPage({
    required this.data,
    required this.halamanSekarang,
    required this.halamanTerakhir,
    required this.perHalaman,
    required this.total,
  });

  bool get adaHalamanBerikutnya => halamanSekarang < halamanTerakhir;
  bool get kosong => data.isEmpty;

  /// [json]    : respons API.
  /// [dariJson]: fungsi pengubah satu item Map -> model, contoh PasienModel.fromJson
  factory ApiPage.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) dariJson,
  ) {
    // Laravel menaruh info halaman di 'meta' (API Resource) atau langsung di
    // root (paginate biasa). Dua-duanya ditangani.
    Map<String, dynamic> info = json;
    if (json['meta'] is Map) {
      info = Map<String, dynamic>.from(json['meta'] as Map);
    }

    final List<T> daftar = [];
    final dynamic mentah = json['data'];
    if (mentah is List) {
      for (final item in mentah) {
        daftar.add(dariJson(Map<String, dynamic>.from(item as Map)));
      }
    }

    return ApiPage<T>(
      data: daftar,
      halamanSekarang: _keInt(info['current_page'], 1),
      halamanTerakhir: _keInt(info['last_page'], 1),
      perHalaman: _keInt(info['per_page'], daftar.length),
      total: _keInt(info['total'], daftar.length),
    );
  }

  /// Mengubah nilai apa pun (int / String / null) menjadi int.
  static int _keInt(dynamic nilai, int cadangan) {
    if (nilai is int) {
      return nilai;
    }
    if (nilai is String) {
      return int.tryParse(nilai) ?? cadangan;
    }
    return cadangan;
  }
}

// =============================================================================
// API CLIENT
// =============================================================================

/// Pintu tunggal ke API. Semua service memakai class ini.
///
///   final api = ApiClient();
///   final json = await api.get('/admin/pasien', query: {'page': 1});
///
/// Jika terjadi error, yang dilempar selalu [ApiException] (bukan DioException).
class ApiClient {
  /// Alamat API. Bisa diganti saat menjalankan aplikasi:
  ///   flutter run --dart-define=API_URL=https://klinik.example.com/api
  ///
  /// Bawaan 10.0.2.2 = alamat komputer Anda dilihat dari emulator Android.
  /// (iOS Simulator / web: pakai http://localhost:8000/api)
  static const String alamatApi = String.fromEnvironment(
    'API_URL',
    defaultValue: 'http://localhost:8000/api',
  );

  /// Dipanggil saat server menjawab 401 untuk request yang membawa token
  /// (token kedaluwarsa / akun dinonaktifkan). AuthViewModel mengisinya
  /// untuk melakukan logout otomatis.
  static void Function()? saatSesiBerakhir;

  // Satu objek ApiClient untuk seluruh aplikasi (singleton).
  static final ApiClient _satu = ApiClient._buat();
  factory ApiClient() => _satu;

  final Dio dio;

  ApiClient._buat()
      : dio = Dio(
          BaseOptions(
            baseUrl: alamatApi,
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 30),
            headers: {'Accept': 'application/json'},
          ),
        ) {
    dio.interceptors.add(
      InterceptorsWrapper(
        // Sebelum request dikirim: tempelkan token bila ada.
        onRequest: (options, handler) async {
          final String? token = await TokenStorage.ambilToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },

        // Saat request gagal: cek apakah sesi berakhir.
        onError: (error, handler) {
          final bool membawaToken =
              error.requestOptions.headers.containsKey('Authorization');

          if (error.response?.statusCode == 401 && membawaToken) {
            if (saatSesiBerakhir != null) {
              saatSesiBerakhir!();
            }
          }
          handler.next(error);
        },
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // METODE HTTP
  // ---------------------------------------------------------------------------

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) {
    return _jalankan(() => dio.get(path, queryParameters: query));
  }

  Future<dynamic> post(String path, {Object? data}) {
    return _jalankan(() => dio.post(path, data: data));
  }

  Future<dynamic> put(String path, {Object? data}) {
    return _jalankan(() => dio.put(path, data: data));
  }

  Future<dynamic> patch(String path, {Object? data}) {
    return _jalankan(() => dio.patch(path, data: data));
  }

  Future<dynamic> delete(String path) {
    return _jalankan(() => dio.delete(path));
  }

  /// Mengambil daftar berhalaman dan langsung mengubahnya menjadi model.
  ///   final hasil = await api.getPage('/admin/pasien', PasienModel.fromJson);
  Future<ApiPage<T>> getPage<T>(
    String path,
    T Function(Map<String, dynamic>) dariJson, {
    Map<String, dynamic>? query,
  }) async {
    final dynamic json = await get(path, query: query);
    return ApiPage<T>.fromJson(Map<String, dynamic>.from(json as Map), dariJson);
  }

  /// Mengunduh file (PDF / Excel untuk ekspor laporan). Hasilnya byte file.
  Future<List<int>> unduh(String path, {Map<String, dynamic>? query}) async {
    try {
      final respons = await dio.get<List<int>>(
        path,
        queryParameters: query,
        options: Options(responseType: ResponseType.bytes),
      );
      return respons.data ?? <int>[];
    } on DioException catch (e) {
      throw ApiException.dariDio(e);
    }
  }

  // ---------------------------------------------------------------------------
  // FUNGSI BANTU
  // ---------------------------------------------------------------------------

  /// Menjalankan request, mengembalikan isi respons (JSON), dan mengubah
  /// DioException menjadi ApiException.
  Future<dynamic> _jalankan(Future<Response<dynamic>> Function() kirim) async {
    try {
      final respons = await kirim();
      return respons.data;
    } on DioException catch (e) {
      throw ApiException.dariDio(e);
    }
  }

  /// Mengambil isi 'data' dari respons bila ada, jika tidak kembalikan apa adanya.
  /// Laravel API Resource membungkus satu objek sebagai {"data": {...}}.
  static dynamic ambilData(dynamic json) {
    if (json is Map && json.containsKey('data')) {
      return json['data'];
    }
    return json;
  }
}