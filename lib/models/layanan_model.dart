/// Model tabel `layanan`.
class LayananModel {
  final int id;
  final String namaLayanan;
  final double tarif;
  final bool aktif;

  const LayananModel({
    required this.id,
    required this.namaLayanan,
    required this.tarif,
    required this.aktif,
  });

  factory LayananModel.fromJson(Map<String, dynamic> json) {
    return LayananModel(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      namaLayanan: json['nama_layanan'].toString(),
      tarif: json['tarif'] is num ? (json['tarif'] as num).toDouble() : double.parse(json['tarif'].toString()),
      aktif: json['aktif'] == true || json['aktif'] == 1 || json['aktif'] == '1',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nama_layanan': namaLayanan,
      'tarif': tarif,
      'aktif': aktif,
    };
  }
}
