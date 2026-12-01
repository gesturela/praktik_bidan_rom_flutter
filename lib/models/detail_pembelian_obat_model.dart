/// Model tabel `detail_pembelian_obat`.
class DetailPembelianObatModel {
  final int pembelianId;
  final int obatId;
  final int jumlah;
  final double hargaBeli;

  const DetailPembelianObatModel({
    required this.pembelianId,
    required this.obatId,
    required this.jumlah,
    required this.hargaBeli,
  });

  factory DetailPembelianObatModel.fromJson(Map<String, dynamic> json) {
    return DetailPembelianObatModel(
      pembelianId: json['pembelian_id'] is int ? json['pembelian_id'] : int.parse(json['pembelian_id'].toString()),
      obatId: json['obat_id'] is int ? json['obat_id'] : int.parse(json['obat_id'].toString()),
      jumlah: json['jumlah'] is int ? json['jumlah'] : int.parse(json['jumlah'].toString()),
      hargaBeli: json['harga_beli'] is num ? (json['harga_beli'] as num).toDouble() : double.parse(json['harga_beli'].toString()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'pembelian_id': pembelianId,
      'obat_id': obatId,
      'jumlah': jumlah,
      'harga_beli': hargaBeli,
    };
  }
}
