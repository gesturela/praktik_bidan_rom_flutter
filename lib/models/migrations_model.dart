/// Model tabel `migrations`.
class MigrationsModel {
  final int id;
  final String migration;
  final int batch;

  const MigrationsModel({
    required this.id,
    required this.migration,
    required this.batch,
  });

  factory MigrationsModel.fromJson(Map<String, dynamic> json) {
    return MigrationsModel(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      migration: json['migration'].toString(),
      batch: json['batch'] is int ? json['batch'] : int.parse(json['batch'].toString()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'migration': migration,
      'batch': batch,
    };
  }
}
