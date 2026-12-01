/// Model tabel `supplier`.
class SupplierModel {
  final int id;
  final String namaSupplier;
  final String? noHp;
  final String? alamat;

  const SupplierModel({
    required this.id,
    required this.namaSupplier,
    this.noHp,
    this.alamat,
  });

  factory SupplierModel.fromJson(Map<String, dynamic> json) {
    return SupplierModel(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      namaSupplier: json['nama_supplier'].toString(),
      noHp: json['no_hp']?.toString(),
      alamat: json['alamat']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nama_supplier': namaSupplier,
      'no_hp': noHp,
      'alamat': alamat,
    };
  }
}
