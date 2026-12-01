/// Model tabel `personal_access_tokens`.
class PersonalAccessTokensModel {
  final int id;
  final String tokenableType;
  final int tokenableId;
  final String name;
  final String token;
  final String? abilities;
  final DateTime? lastUsedAt;
  final DateTime? expiresAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const PersonalAccessTokensModel({
    required this.id,
    required this.tokenableType,
    required this.tokenableId,
    required this.name,
    required this.token,
    this.abilities,
    this.lastUsedAt,
    this.expiresAt,
    this.createdAt,
    this.updatedAt,
  });

  factory PersonalAccessTokensModel.fromJson(Map<String, dynamic> json) {
    return PersonalAccessTokensModel(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      tokenableType: json['tokenable_type'].toString(),
      tokenableId: json['tokenable_id'] is int ? json['tokenable_id'] : int.parse(json['tokenable_id'].toString()),
      name: json['name'].toString(),
      token: json['token'].toString(),
      abilities: json['abilities']?.toString(),
      lastUsedAt: json['last_used_at'] == null ? null : DateTime.parse(json['last_used_at'].toString()),
      expiresAt: json['expires_at'] == null ? null : DateTime.parse(json['expires_at'].toString()),
      createdAt: json['created_at'] == null ? null : DateTime.parse(json['created_at'].toString()),
      updatedAt: json['updated_at'] == null ? null : DateTime.parse(json['updated_at'].toString()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'tokenable_type': tokenableType,
      'tokenable_id': tokenableId,
      'name': name,
      'token': token,
      'abilities': abilities,
      'last_used_at': lastUsedAt?.toIso8601String(),
      'expires_at': expiresAt?.toIso8601String(),
      'created_at': createdAt?.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
    };
  }
}
