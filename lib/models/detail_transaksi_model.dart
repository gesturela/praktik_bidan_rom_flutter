/// Model tabel `detail_transaksi`.
class DetailTransaksiModel {
  final int id;
  final int transaksiId;
  final String jenisItem;
  final int? layananId;
  final int? obatId;
  final int? jenisImunisasiId;
  final int? metodeKbId;
  final String namaItem;
  final int jumlah;
  final double hargaSatuan;
  final double subtotal;

  const DetailTransaksiModel({
    required this.id,
    required this.transaksiId,
    required this.jenisItem,
    this.layananId,
    this.obatId,
    this.jenisImunisasiId,
    this.metodeKbId,
    required this.namaItem,
    required this.jumlah,
    required this.hargaSatuan,
    required this.subtotal,
  });

  factory DetailTransaksiModel.fromJson(Map<String, dynamic> json) {
    return DetailTransaksiModel(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      transaksiId: json['transaksi_id'] is int ? json['transaksi_id'] : int.parse(json['transaksi_id'].toString()),
      jenisItem: json['jenis_item'].toString(),
      layananId: json['layanan_id'] == null ? null : (json['layanan_id'] is int ? json['layanan_id'] : int.parse(json['layanan_id'].toString())),
      obatId: json['obat_id'] == null ? null : (json['obat_id'] is int ? json['obat_id'] : int.parse(json['obat_id'].toString())),
      jenisImunisasiId: json['jenis_imunisasi_id'] == null ? null : (json['jenis_imunisasi_id'] is int ? json['jenis_imunisasi_id'] : int.parse(json['jenis_imunisasi_id'].toString())),
      metodeKbId: json['metode_kb_id'] == null ? null : (json['metode_kb_id'] is int ? json['metode_kb_id'] : int.parse(json['metode_kb_id'].toString())),
      namaItem: json['nama_item'].toString(),
      jumlah: json['jumlah'] is int ? json['jumlah'] : int.parse(json['jumlah'].toString()),
      hargaSatuan: json['harga_satuan'] is num ? (json['harga_satuan'] as num).toDouble() : double.parse(json['harga_satuan'].toString()),
      subtotal: json['subtotal'] is num ? (json['subtotal'] as num).toDouble() : double.parse(json['subtotal'].toString()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'transaksi_id': transaksiId,
      'jenis_item': jenisItem,
      'layanan_id': layananId,
      'obat_id': obatId,
      'jenis_imunisasi_id': jenisImunisasiId,
      'metode_kb_id': metodeKbId,
      'nama_item': namaItem,
      'jumlah': jumlah,
      'harga_satuan': hargaSatuan,
      'subtotal': subtotal,
    };
  }
}
