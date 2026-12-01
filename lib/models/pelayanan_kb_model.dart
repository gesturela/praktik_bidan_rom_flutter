/// Model tabel `pelayanan_kb`.
class PelayananKbModel {
  final int pemeriksaanId;
  final int metodeKbId;
  final double harga;
  final String? catatan;

  const PelayananKbModel({
    required this.pemeriksaanId,
    required this.metodeKbId,
    required this.harga,
    this.catatan,
  });

  factory PelayananKbModel.fromJson(Map<String, dynamic> json) {
    return PelayananKbModel(
      pemeriksaanId: json['pemeriksaan_id'] is int ? json['pemeriksaan_id'] : int.parse(json['pemeriksaan_id'].toString()),
      metodeKbId: json['metode_kb_id'] is int ? json['metode_kb_id'] : int.parse(json['metode_kb_id'].toString()),
      harga: json['harga'] is num ? (json['harga'] as num).toDouble() : double.parse(json['harga'].toString()),
      catatan: json['catatan']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'pemeriksaan_id': pemeriksaanId,
      'metode_kb_id': metodeKbId,
      'harga': harga,
      'catatan': catatan,
    };
  }
}
