/// Model tabel `kunjungan_layanan`.
class KunjunganLayananModel {
  final int kunjunganId;
  final int layananId;
  final double harga;

  const KunjunganLayananModel({
    required this.kunjunganId,
    required this.layananId,
    required this.harga,
  });

  factory KunjunganLayananModel.fromJson(Map<String, dynamic> json) {
    return KunjunganLayananModel(
      kunjunganId: json['kunjungan_id'] is int ? json['kunjungan_id'] : int.parse(json['kunjungan_id'].toString()),
      layananId: json['layanan_id'] is int ? json['layanan_id'] : int.parse(json['layanan_id'].toString()),
      harga: json['harga'] is num ? (json['harga'] as num).toDouble() : double.parse(json['harga'].toString()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'kunjungan_id': kunjunganId,
      'layanan_id': layananId,
      'harga': harga,
    };
  }
}
