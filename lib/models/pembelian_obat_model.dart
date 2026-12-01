/// Model tabel `pembelian_obat`.
class PembelianObatModel {
  final int id;
  final int supplierId;
  final int dicatatOleh;
  final String? noFaktur;
  final DateTime tanggal;
  final String? catatan;

  const PembelianObatModel({
    required this.id,
    required this.supplierId,
    required this.dicatatOleh,
    this.noFaktur,
    required this.tanggal,
    this.catatan,
  });

  factory PembelianObatModel.fromJson(Map<String, dynamic> json) {
    return PembelianObatModel(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      supplierId: json['supplier_id'] is int ? json['supplier_id'] : int.parse(json['supplier_id'].toString()),
      dicatatOleh: json['dicatat_oleh'] is int ? json['dicatat_oleh'] : int.parse(json['dicatat_oleh'].toString()),
      noFaktur: json['no_faktur']?.toString(),
      tanggal: DateTime.parse(json['tanggal'].toString()),
      catatan: json['catatan']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'supplier_id': supplierId,
      'dicatat_oleh': dicatatOleh,
      'no_faktur': noFaktur,
      'tanggal': tanggal.toIso8601String().substring(0, 10),
      'catatan': catatan,
    };
  }
}
