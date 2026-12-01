/// Model tabel `pemeriksaan`.
class PemeriksaanModel {
  final int id;
  final int kunjunganId;
  final int diperiksaOleh;
  final double? beratBadanKg;
  final double? tinggiBadanCm;
  final int? tekananSistolik;
  final int? tekananDiastolik;
  final String? keluhanUtama;
  final String? riwayatSakit;
  final String? diagnosa;
  final DateTime? kontrolBerikutnya;

  const PemeriksaanModel({
    required this.id,
    required this.kunjunganId,
    required this.diperiksaOleh,
    this.beratBadanKg,
    this.tinggiBadanCm,
    this.tekananSistolik,
    this.tekananDiastolik,
    this.keluhanUtama,
    this.riwayatSakit,
    this.diagnosa,
    this.kontrolBerikutnya,
  });

  factory PemeriksaanModel.fromJson(Map<String, dynamic> json) {
    return PemeriksaanModel(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      kunjunganId: json['kunjungan_id'] is int ? json['kunjungan_id'] : int.parse(json['kunjungan_id'].toString()),
      diperiksaOleh: json['diperiksa_oleh'] is int ? json['diperiksa_oleh'] : int.parse(json['diperiksa_oleh'].toString()),
      beratBadanKg: json['berat_badan_kg'] == null ? null : (json['berat_badan_kg'] is num ? (json['berat_badan_kg'] as num).toDouble() : double.parse(json['berat_badan_kg'].toString())),
      tinggiBadanCm: json['tinggi_badan_cm'] == null ? null : (json['tinggi_badan_cm'] is num ? (json['tinggi_badan_cm'] as num).toDouble() : double.parse(json['tinggi_badan_cm'].toString())),
      tekananSistolik: json['tekanan_sistolik'] == null ? null : (json['tekanan_sistolik'] is int ? json['tekanan_sistolik'] : int.parse(json['tekanan_sistolik'].toString())),
      tekananDiastolik: json['tekanan_diastolik'] == null ? null : (json['tekanan_diastolik'] is int ? json['tekanan_diastolik'] : int.parse(json['tekanan_diastolik'].toString())),
      keluhanUtama: json['keluhan_utama']?.toString(),
      riwayatSakit: json['riwayat_sakit']?.toString(),
      diagnosa: json['diagnosa']?.toString(),
      kontrolBerikutnya: json['kontrol_berikutnya'] == null ? null : DateTime.parse(json['kontrol_berikutnya'].toString()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'kunjungan_id': kunjunganId,
      'diperiksa_oleh': diperiksaOleh,
      'berat_badan_kg': beratBadanKg,
      'tinggi_badan_cm': tinggiBadanCm,
      'tekanan_sistolik': tekananSistolik,
      'tekanan_diastolik': tekananDiastolik,
      'keluhan_utama': keluhanUtama,
      'riwayat_sakit': riwayatSakit,
      'diagnosa': diagnosa,
      'kontrol_berikutnya': kontrolBerikutnya?.toIso8601String().substring(0, 10),
    };
  }
}
