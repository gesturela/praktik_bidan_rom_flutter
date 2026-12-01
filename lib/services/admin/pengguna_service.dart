import 'package:flutter/foundation.dart';

import '../../models/pengguna_model.dart';
import '../api_client.dart';

/// Service pengguna untuk peran Admin.
///
/// Endpoint (prefix /api/admin):
///   GET    /admin/pengguna                       daftar berhalaman (?page=&search=)
///   POST   /admin/pengguna                       tambah
///   GET    /admin/pengguna/{id}                  detail
///   PUT    /admin/pengguna/{id}                  ubah data diri & peran
///   DELETE /admin/pengguna/{id}                  hapus (409 bila sudah punya riwayat)
///   PATCH  /admin/pengguna/{id}/aktif            body: {aktif: true|false}
///   PATCH  /admin/pengguna/{id}/reset-password   body: {kata_sandi: "..."}
///
/// CATATAN: bagian "admin" di routes/api.php belum saya lihat. Sesuaikan
/// konstanta di bawah bila nama path / parameter di backend berbeda.
///
/// Respons daftar (GET /admin/pengguna) juga membawa kunci `ringkasan`
/// (total, aktif, nonaktif, per_peran) untuk kartu KPI di halaman index.
///
/// Semua method melempar [ApiException] bila gagal (ditangani BaseViewModel).
/// Angka ringkasan seluruh pengguna (tidak terpengaruh pencarian / halaman).
class PenggunaRingkasan {
  final int total;
  final int aktif;
  final int nonaktif;
  final int admin;
  final int bidan;
  final int staf;
  final int owner;

  const PenggunaRingkasan({
    required this.total,
    required this.aktif,
    required this.nonaktif,
    required this.admin,
    required this.bidan,
    required this.staf,
    required this.owner,
  });

  factory PenggunaRingkasan.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> peran = json['per_peran'] is Map
        ? Map<String, dynamic>.from(json['per_peran'] as Map)
        : <String, dynamic>{};

    return PenggunaRingkasan(
      total: _keInt(json['total']),
      aktif: _keInt(json['aktif']),
      nonaktif: _keInt(json['nonaktif']),
      admin: _keInt(peran['admin']),
      bidan: _keInt(peran['bidan']),
      staf: _keInt(peran['staf']),
      owner: _keInt(peran['owner']),
    );
  }

  static int _keInt(dynamic nilai) {
    if (nilai is int) return nilai;
    if (nilai is num) return nilai.toInt();
    return int.tryParse('$nilai') ?? 0;
  }
}

/// Hasil satu kali pemanggilan daftar: halaman data + ringkasan (bisa null).
class PenggunaDaftar {
  final ApiPage<PenggunaModel> halaman;
  final PenggunaRingkasan? ringkasan;

  const PenggunaDaftar({required this.halaman, this.ringkasan});
}

class PenggunaService {
  final ApiClient _api = ApiClient();

  static const String _dasar = '/admin/pengguna';
  static const String _paramCari = 'search';

  // ---------------------------------------------------------------------------
  // BACA
  // ---------------------------------------------------------------------------

  /// Daftar pengguna berhalaman + ringkasan. [cari] mencocokkan nama / username.
  Future<PenggunaDaftar> ambilSemua({int halaman = 1, String? cari}) async {
    final Map<String, dynamic> query = {'page': halaman};
    if (cari != null && cari.trim().isNotEmpty) {
      query[_paramCari] = cari.trim();
    }

    final dynamic json = await _api.get(_dasar, query: query);
    final Map<String, dynamic> peta = Map<String, dynamic>.from(json as Map);

    // Kunci 'ringkasan' dicari di level atas, lalu di dalam 'meta'
    // (jaga-jaga bila respons dibungkus resource / paginator berbeda).
    dynamic mentah = peta['ringkasan'];
    if (mentah == null && peta['meta'] is Map) {
      mentah = (peta['meta'] as Map)['ringkasan'];
    }

    PenggunaRingkasan? ringkasan;
    if (mentah is Map) {
      ringkasan = PenggunaRingkasan.fromJson(
        Map<String, dynamic>.from(mentah),
      );
    } else {
      debugPrint(
        '[PenggunaService] respons tidak memuat "ringkasan". '
        'Kunci yang diterima: ${peta.keys.toList()}',
      );
    }

    return PenggunaDaftar(
      halaman: ApiPage<PenggunaModel>.fromJson(peta, _dariJson),
      ringkasan: ringkasan,
    );
  }

  /// Detail satu pengguna.
  Future<PenggunaModel> ambilSatu(String id) async {
    final dynamic json = await _api.get('$_dasar/$id');
    return _dariJson(_keMap(ApiClient.ambilData(json)));
  }

  // ---------------------------------------------------------------------------
  // TULIS
  // ---------------------------------------------------------------------------

  /// Tambah pengguna. [data]: nama, username, peran_id, no_hp, kata_sandi, aktif.
  Future<PenggunaModel> tambah(Map<String, dynamic> data) async {
    final dynamic json = await _api.post(_dasar, data: data);
    return _dariJson(_keMap(ApiClient.ambilData(json)));
  }

  /// Ubah pengguna. [data]: nama, username, peran_id, no_hp.
  Future<PenggunaModel> ubah(String id, Map<String, dynamic> data) async {
    final dynamic json = await _api.put('$_dasar/$id', data: data);
    return _dariJson(_keMap(ApiClient.ambilData(json)));
  }

  /// Hapus pengguna. Server menjawab 409 bila pengguna sudah dipakai data lain.
  Future<void> hapus(String id) async {
    await _api.delete('$_dasar/$id');
  }

  /// Aktifkan / nonaktifkan akun.
  Future<void> setAktif(String id, bool aktif) async {
    await _api.patch('$_dasar/$id/aktif', data: {'aktif': aktif});
  }

  /// Ganti kata sandi pengguna (oleh admin).
  Future<void> resetPassword(String id, String kataSandiBaru) async {
    await _api.patch(
      '$_dasar/$id/reset-password',
      data: {'kata_sandi': kataSandiBaru},
    );
  }

  // ---------------------------------------------------------------------------
  // FUNGSI BANTU
  // ---------------------------------------------------------------------------

  /// Map JSON -> PenggunaModel. API tidak mengirim kata sandi, sedangkan model
  /// mewajibkan kolom 'kata_sandi', jadi diisi teks kosong (sama seperti AuthService).
  static PenggunaModel _dariJson(Map<String, dynamic> json) {
    final Map<String, dynamic> salinan = Map<String, dynamic>.from(json);
    salinan['kata_sandi'] = '';
    return PenggunaModel.fromJson(salinan);
  }

  static Map<String, dynamic> _keMap(dynamic nilai) {
    if (nilai is Map) {
      return Map<String, dynamic>.from(nilai);
    }
    return <String, dynamic>{};
  }
}