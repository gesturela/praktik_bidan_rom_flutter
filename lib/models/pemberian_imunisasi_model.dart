/// Model tabel `pemberian_imunisasi`.
class PemberianImunisasiModel {
  final int pemeriksaanId;
  final int jenisImunisasiId;
  final int dosisKe;
  final double harga;

  const PemberianImunisasiModel({
    required this.pemeriksaanId,
    required this.jenisImunisasiId,
    required this.dosisKe,
    required this.harga,
  });

  factory PemberianImunisasiModel.fromJson(Map<String, dynamic> json) {
    return PemberianImunisasiModel(
      pemeriksaanId: json['pemeriksaan_id'] is int ? json['pemeriksaan_id'] : int.parse(json['pemeriksaan_id'].toString()),
      jenisImunisasiId: json['jenis_imunisasi_id'] is int ? json['jenis_imunisasi_id'] : int.parse(json['jenis_imunisasi_id'].toString()),
      dosisKe: json['dosis_ke'] is int ? json['dosis_ke'] : int.parse(json['dosis_ke'].toString()),
      harga: json['harga'] is num ? (json['harga'] as num).toDouble() : double.parse(json['harga'].toString()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'pemeriksaan_id': pemeriksaanId,
      'jenis_imunisasi_id': jenisImunisasiId,
      'dosis_ke': dosisKe,
      'harga': harga,
    };
  }
}
