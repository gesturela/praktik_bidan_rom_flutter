/// Model tabel `obat`.
///
/// `stok` bukan kolom tabel `obat`: nilainya dihitung server dan hanya
/// dikirim oleh endpoint /admin/obat-stok. Di endpoint lain nilainya 0.
class ObatModel {
  final int id;
  final String namaObat;
  final double hargaJual;
  final int stok;

  const ObatModel({
    required this.id,
    required this.namaObat,
    required this.hargaJual,
    this.stok = 0,
  });

  factory ObatModel.fromJson(Map<String, dynamic> json) {
    return ObatModel(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      namaObat: json['nama_obat'].toString(),
      hargaJual: json['harga_jual'] is num ? (json['harga_jual'] as num).toDouble() : double.parse(json['harga_jual'].toString()),
      // Stok bisa int, String ("12" / "12.00"), atau tidak ada (null) -> 0.
      stok: double.tryParse(json['stok'].toString())?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nama_obat': namaObat,
      'harga_jual': hargaJual,
    };
  }
}