/// Model tabel `penyesuaian_stok`.
class PenyesuaianStokModel {
  final int id;
  final int obatId;
  final int dicatatOleh;
  final int jumlah;
  final String alasan;
  final DateTime waktu;

  const PenyesuaianStokModel({
    required this.id,
    required this.obatId,
    required this.dicatatOleh,
    required this.jumlah,
    required this.alasan,
    required this.waktu,
  });

  factory PenyesuaianStokModel.fromJson(Map<String, dynamic> json) {
    return PenyesuaianStokModel(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      obatId: json['obat_id'] is int ? json['obat_id'] : int.parse(json['obat_id'].toString()),
      dicatatOleh: json['dicatat_oleh'] is int ? json['dicatat_oleh'] : int.parse(json['dicatat_oleh'].toString()),
      jumlah: json['jumlah'] is int ? json['jumlah'] : int.parse(json['jumlah'].toString()),
      alasan: json['alasan'].toString(),
      waktu: DateTime.parse(json['waktu'].toString()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'obat_id': obatId,
      'dicatat_oleh': dicatatOleh,
      'jumlah': jumlah,
      'alasan': alasan,
      'waktu': waktu.toIso8601String(),
    };
  }
}
