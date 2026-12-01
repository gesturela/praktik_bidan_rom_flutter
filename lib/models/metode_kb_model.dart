/// Model tabel `metode_kb`.
class MetodeKbModel {
  final int id;
  final String namaMetode;
  final double harga;

  const MetodeKbModel({
    required this.id,
    required this.namaMetode,
    required this.harga,
  });

  factory MetodeKbModel.fromJson(Map<String, dynamic> json) {
    return MetodeKbModel(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      namaMetode: json['nama_metode'].toString(),
      harga: json['harga'] is num ? (json['harga'] as num).toDouble() : double.parse(json['harga'].toString()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nama_metode': namaMetode,
      'harga': harga,
    };
  }
}
