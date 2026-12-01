/// Model tabel `pasien`.
class PasienModel {
  final int id;
  final String nama;
  final DateTime tanggalLahir;
  final String alamat;
  final String noHpPribadi;
  final String namaKontakDarurat;
  final String hubunganKontakDarurat;
  final String noHpKontakDarurat;

  const PasienModel({
    required this.id,
    required this.nama,
    required this.tanggalLahir,
    required this.alamat,
    required this.noHpPribadi,
    required this.namaKontakDarurat,
    required this.hubunganKontakDarurat,
    required this.noHpKontakDarurat,
  });

  factory PasienModel.fromJson(Map<String, dynamic> json) {
    return PasienModel(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      nama: json['nama'].toString(),
      tanggalLahir: DateTime.parse(json['tanggal_lahir'].toString()),
      alamat: json['alamat'].toString(),
      noHpPribadi: json['no_hp_pribadi'].toString(),
      namaKontakDarurat: json['nama_kontak_darurat'].toString(),
      hubunganKontakDarurat: json['hubungan_kontak_darurat'].toString(),
      noHpKontakDarurat: json['no_hp_kontak_darurat'].toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nama': nama,
      'tanggal_lahir': tanggalLahir.toIso8601String().substring(0, 10),
      'alamat': alamat,
      'no_hp_pribadi': noHpPribadi,
      'nama_kontak_darurat': namaKontakDarurat,
      'hubungan_kontak_darurat': hubunganKontakDarurat,
      'no_hp_kontak_darurat': noHpKontakDarurat,
    };
  }
}
