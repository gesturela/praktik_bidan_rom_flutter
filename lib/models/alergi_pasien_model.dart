/// Model tabel `alergi_pasien`.
class AlergiPasienModel {
  final int pasienId;
  final String namaAlergi;
  final String? keterangan;

  const AlergiPasienModel({
    required this.pasienId,
    required this.namaAlergi,
    this.keterangan,
  });

  factory AlergiPasienModel.fromJson(Map<String, dynamic> json) {
    return AlergiPasienModel(
      pasienId: json['pasien_id'] is int ? json['pasien_id'] : int.parse(json['pasien_id'].toString()),
      namaAlergi: json['nama_alergi'].toString(),
      keterangan: json['keterangan']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'pasien_id': pasienId,
      'nama_alergi': namaAlergi,
      'keterangan': keterangan,
    };
  }
}
