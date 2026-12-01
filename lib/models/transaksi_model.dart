/// Model tabel `transaksi`.
class TransaksiModel {
  final int id;
  final String noTransaksi;
  final int kunjunganId;
  final int dicatatOleh;
  final String metodeBayar;
  final String status;
  final double total;
  final DateTime waktuBayar;
  final String? catatan;

  const TransaksiModel({
    required this.id,
    required this.noTransaksi,
    required this.kunjunganId,
    required this.dicatatOleh,
    required this.metodeBayar,
    required this.status,
    required this.total,
    required this.waktuBayar,
    this.catatan,
  });

  factory TransaksiModel.fromJson(Map<String, dynamic> json) {
    return TransaksiModel(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      noTransaksi: json['no_transaksi'].toString(),
      kunjunganId: json['kunjungan_id'] is int ? json['kunjungan_id'] : int.parse(json['kunjungan_id'].toString()),
      dicatatOleh: json['dicatat_oleh'] is int ? json['dicatat_oleh'] : int.parse(json['dicatat_oleh'].toString()),
      metodeBayar: json['metode_bayar'].toString(),
      status: json['status'].toString(),
      total: json['total'] is num ? (json['total'] as num).toDouble() : double.parse(json['total'].toString()),
      waktuBayar: DateTime.parse(json['waktu_bayar'].toString()),
      catatan: json['catatan']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'no_transaksi': noTransaksi,
      'kunjungan_id': kunjunganId,
      'dicatat_oleh': dicatatOleh,
      'metode_bayar': metodeBayar,
      'status': status,
      'total': total,
      'waktu_bayar': waktuBayar.toIso8601String(),
      'catatan': catatan,
    };
  }
}
