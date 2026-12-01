/// Model tabel `pengguna`.
class PenggunaModel {
  final int id;
  final int peranId;
  final String nama;
  final String username;
  final String kataSandi;
  final String? noHp;
  final bool aktif;

  const PenggunaModel({
    required this.id,
    required this.peranId,
    required this.nama,
    required this.username,
    required this.kataSandi,
    this.noHp,
    required this.aktif,
  });

  factory PenggunaModel.fromJson(Map<String, dynamic> json) {
    return PenggunaModel(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      peranId: json['peran_id'] is int ? json['peran_id'] : int.parse(json['peran_id'].toString()),
      nama: json['nama'].toString(),
      username: json['username'].toString(),
      kataSandi: json['kata_sandi'].toString(),
      noHp: json['no_hp']?.toString(),
      aktif: json['aktif'] == true || json['aktif'] == 1 || json['aktif'] == '1',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'peran_id': peranId,
      'nama': nama,
      'username': username,
      'kata_sandi': kataSandi,
      'no_hp': noHp,
      'aktif': aktif,
    };
  }
}
