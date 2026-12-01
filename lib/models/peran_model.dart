/// Model tabel `peran`.
class PeranModel {
  final int id;
  final String namaPeran;
  final String? keterangan;

  const PeranModel({
    required this.id,
    required this.namaPeran,
    this.keterangan,
  });

  factory PeranModel.fromJson(Map<String, dynamic> json) {
    return PeranModel(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      namaPeran: json['nama_peran'].toString(),
      keterangan: json['keterangan']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nama_peran': namaPeran,
      'keterangan': keterangan,
    };
  }
}
