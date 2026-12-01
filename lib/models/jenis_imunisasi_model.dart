/// Model tabel `jenis_imunisasi`.
class JenisImunisasiModel {
  final int id;
  final String namaImunisasi;
  final double harga;

  const JenisImunisasiModel({
    required this.id,
    required this.namaImunisasi,
    required this.harga,
  });

  factory JenisImunisasiModel.fromJson(Map<String, dynamic> json) {
    return JenisImunisasiModel(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      namaImunisasi: json['nama_imunisasi'].toString(),
      harga: json['harga'] is num ? (json['harga'] as num).toDouble() : double.parse(json['harga'].toString()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nama_imunisasi': namaImunisasi,
      'harga': harga,
    };
  }
}
