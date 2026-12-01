/// Model tabel `kunjungan`.
class KunjunganModel {
  final int id;
  final int pasienId;
  final int? kehamilanId;
  final int didaftarkanOleh;
  final DateTime tanggal;
  final int noAntrian;
  final String status;
  final DateTime? waktuDipanggil;
  final DateTime? waktuSelesai;

  const KunjunganModel({
    required this.id,
    required this.pasienId,
    this.kehamilanId,
    required this.didaftarkanOleh,
    required this.tanggal,
    required this.noAntrian,
    required this.status,
    this.waktuDipanggil,
    this.waktuSelesai,
  });

  factory KunjunganModel.fromJson(Map<String, dynamic> json) {
    return KunjunganModel(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      pasienId: json['pasien_id'] is int ? json['pasien_id'] : int.parse(json['pasien_id'].toString()),
      kehamilanId: json['kehamilan_id'] == null ? null : (json['kehamilan_id'] is int ? json['kehamilan_id'] : int.parse(json['kehamilan_id'].toString())),
      didaftarkanOleh: json['didaftarkan_oleh'] is int ? json['didaftarkan_oleh'] : int.parse(json['didaftarkan_oleh'].toString()),
      tanggal: DateTime.parse(json['tanggal'].toString()),
      noAntrian: json['no_antrian'] is int ? json['no_antrian'] : int.parse(json['no_antrian'].toString()),
      status: json['status'].toString(),
      waktuDipanggil: json['waktu_dipanggil'] == null ? null : DateTime.parse(json['waktu_dipanggil'].toString()),
      waktuSelesai: json['waktu_selesai'] == null ? null : DateTime.parse(json['waktu_selesai'].toString()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'pasien_id': pasienId,
      'kehamilan_id': kehamilanId,
      'didaftarkan_oleh': didaftarkanOleh,
      'tanggal': tanggal.toIso8601String().substring(0, 10),
      'no_antrian': noAntrian,
      'status': status,
      'waktu_dipanggil': waktuDipanggil?.toIso8601String(),
      'waktu_selesai': waktuSelesai?.toIso8601String(),
    };
  }
}
