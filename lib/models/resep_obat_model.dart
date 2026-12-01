/// Model tabel `resep_obat`.
class ResepObatModel {
  final int pemeriksaanId;
  final int obatId;
  final String dosis;
  final int jumlah;
  final double hargaSatuan;

  const ResepObatModel({
    required this.pemeriksaanId,
    required this.obatId,
    required this.dosis,
    required this.jumlah,
    required this.hargaSatuan,
  });

  factory ResepObatModel.fromJson(Map<String, dynamic> json) {
    return ResepObatModel(
      pemeriksaanId: json['pemeriksaan_id'] is int ? json['pemeriksaan_id'] : int.parse(json['pemeriksaan_id'].toString()),
      obatId: json['obat_id'] is int ? json['obat_id'] : int.parse(json['obat_id'].toString()),
      dosis: json['dosis'].toString(),
      jumlah: json['jumlah'] is int ? json['jumlah'] : int.parse(json['jumlah'].toString()),
      hargaSatuan: json['harga_satuan'] is num ? (json['harga_satuan'] as num).toDouble() : double.parse(json['harga_satuan'].toString()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'pemeriksaan_id': pemeriksaanId,
      'obat_id': obatId,
      'dosis': dosis,
      'jumlah': jumlah,
      'harga_satuan': hargaSatuan,
    };
  }
}
