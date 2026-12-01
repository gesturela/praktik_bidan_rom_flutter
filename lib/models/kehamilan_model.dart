/// Model tabel `kehamilan`.
class KehamilanModel {
  final int id;
  final int pasienId;
  final DateTime hpht;
  final int kehamilanKe;
  final DateTime? tanggalBerakhir;

  const KehamilanModel({
    required this.id,
    required this.pasienId,
    required this.hpht,
    required this.kehamilanKe,
    this.tanggalBerakhir,
  });

  factory KehamilanModel.fromJson(Map<String, dynamic> json) {
    return KehamilanModel(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      pasienId: json['pasien_id'] is int ? json['pasien_id'] : int.parse(json['pasien_id'].toString()),
      hpht: DateTime.parse(json['hpht'].toString()),
      kehamilanKe: json['kehamilan_ke'] is int ? json['kehamilan_ke'] : int.parse(json['kehamilan_ke'].toString()),
      tanggalBerakhir: json['tanggal_berakhir'] == null ? null : DateTime.parse(json['tanggal_berakhir'].toString()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'pasien_id': pasienId,
      'hpht': hpht.toIso8601String().substring(0, 10),
      'kehamilan_ke': kehamilanKe,
      'tanggal_berakhir': tanggalBerakhir?.toIso8601String().substring(0, 10),
    };
  }
}
