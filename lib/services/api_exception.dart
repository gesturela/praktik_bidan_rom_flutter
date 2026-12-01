import 'package:dio/dio.dart';

/// Error dari API dalam bentuk yang mudah dipakai di view model / view.
///
/// Contoh pemakaian:
///   try {
///     await service.simpan(data);
///   } on ApiException catch (e) {
///     if (e.validasiGagal) { ...tampilkan e.kesalahanUntuk('nama') di form... }
///     else if (e.konflik)  { ...data masih dipakai, tidak bisa dihapus... }
///     Notifier.gagal(context, e.pesan);
///   }
class ApiException implements Exception {
  /// Kode HTTP (null jika tidak ada respons, misalnya tidak ada internet).
  final int? statusCode;

  /// Pesan yang siap ditampilkan ke pengguna.
  final String pesan;

  /// Kesalahan per kolom untuk status 422. Contoh: {'nama': ['Nama wajib diisi']}
  final Map<String, List<String>> kesalahanField;

  const ApiException({
    this.statusCode,
    required this.pesan,
    this.kesalahanField = const {},
  });

  // ---------------------------------------------------------------------------
  // PENGECEKAN JENIS ERROR
  // ---------------------------------------------------------------------------

  /// 401: belum login / token tidak valid / sesi berakhir.
  bool get tidakTerotorisasi => statusCode == 401;

  /// 403: peran tidak punya akses ke endpoint ini.
  bool get dilarang => statusCode == 403;

  /// 404: data tidak ditemukan.
  bool get tidakDitemukan => statusCode == 404;

  /// 409: konflik, misalnya data tidak bisa dihapus karena sudah dipakai.
  bool get konflik => statusCode == 409;

  /// 422: input tidak lolos validasi server.
  bool get validasiGagal => statusCode == 422;

  /// 429: terlalu banyak percobaan (login dibatasi 5x per menit).
  bool get terlaluBanyakPercobaan => statusCode == 429;

  /// Tidak ada respons dari server (internet mati, server mati, timeout).
  bool get masalahJaringan => statusCode == null;

  // ---------------------------------------------------------------------------
  // PESAN VALIDASI
  // ---------------------------------------------------------------------------

  /// Pesan kesalahan pertama untuk satu kolom, atau null jika tidak ada.
  String? kesalahanUntuk(String namaField) {
    final daftar = kesalahanField[namaField];
    if (daftar == null || daftar.isEmpty) {
      return null;
    }
    return daftar.first;
  }

  /// Pesan utama + semua kesalahan kolom (satu baris per kesalahan).
  String get pesanLengkap {
    if (kesalahanField.isEmpty) {
      return pesan;
    }

    String hasil = pesan;
    for (final daftar in kesalahanField.values) {
      for (final kesalahan in daftar) {
        hasil = '$hasil\n- $kesalahan';
      }
    }
    return hasil;
  }

  // ---------------------------------------------------------------------------
  // MEMBUAT ApiException DARI DioException
  // ---------------------------------------------------------------------------

  factory ApiException.dariDio(DioException e) {
    final respons = e.response;

    // ---- Tidak ada respons dari server
    if (respons == null) {
      final bool timeout = e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.sendTimeout ||
          e.type == DioExceptionType.receiveTimeout;

      if (timeout) {
        return const ApiException(
          pesan: 'Koneksi ke server terlalu lama. Silakan coba lagi.',
        );
      }
      return const ApiException(
        pesan: 'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
      );
    }

    // ---- Ada respons: ambil pesan & kesalahan kolom dari JSON (jika ada)
    final int kode = respons.statusCode ?? 0;
    final dynamic isi = respons.data;

    String? pesanServer;
    final Map<String, List<String>> kesalahan = {};

    if (isi is Map) {
      if (isi['message'] is String) {
        pesanServer = isi['message'] as String;
      }

      if (isi['errors'] is Map) {
        final Map errors = isi['errors'] as Map;
        for (final kunci in errors.keys) {
          final nilai = errors[kunci];
          final List<String> daftar = [];
          if (nilai is List) {
            for (final item in nilai) {
              daftar.add(item.toString());
            }
          } else if (nilai != null) {
            daftar.add(nilai.toString());
          }
          kesalahan[kunci.toString()] = daftar;
        }
      }
    }

    // ---- Tentukan pesan sesuai kode status
    String pesan;
    if (kode == 401) {
      pesan = pesanServer ?? 'Sesi Anda berakhir. Silakan login kembali.';
    } else if (kode == 403) {
      pesan = pesanServer ?? 'Anda tidak memiliki akses ke fitur ini.';
    } else if (kode == 404) {
      pesan = pesanServer ?? 'Data tidak ditemukan.';
    } else if (kode == 409) {
      pesan = pesanServer ?? 'Data tidak dapat diproses karena masih digunakan.';
    } else if (kode == 422) {
      pesan = pesanServer ?? 'Data yang dimasukkan belum benar.';
    } else if (kode == 429) {
      pesan = 'Terlalu banyak percobaan. Tunggu sebentar lalu coba lagi.';
    } else if (kode >= 500) {
      pesan = 'Terjadi kesalahan pada server. Silakan coba lagi nanti.';
    } else {
      pesan = pesanServer ?? 'Terjadi kesalahan (kode $kode).';
    }

    return ApiException(
      statusCode: kode,
      pesan: pesan,
      kesalahanField: kesalahan,
    );
  }

  @override
  String toString() => pesan;
}