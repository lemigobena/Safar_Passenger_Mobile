/// Authenticated passenger profile model.
class UserModel {
  final String id;
  final String name;
  final String phone;
  final String preferredLang;
  final String role;

  const UserModel({
    required this.id,
    required this.name,
    required this.phone,
    this.preferredLang = 'EN',
    this.role = 'PASSENGER',
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: (json['id'] ?? json['userId'] ?? '').toString(),
      name: (json['name'] ?? json['fullName'] ?? 'Passenger').toString(),
      phone: (json['phone'] ?? '').toString(),
      preferredLang:
          (json['preferredLang'] ?? json['language'] ?? 'EN').toString().toUpperCase(),
      role: (json['role'] ?? 'PASSENGER').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'phone': phone,
      'preferredLang': preferredLang,
      'role': role,
    };
  }

  UserModel copyWith({
    String? id,
    String? name,
    String? phone,
    String? preferredLang,
    String? role,
  }) {
    return UserModel(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      preferredLang: preferredLang ?? this.preferredLang,
      role: role ?? this.role,
    );
  }

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'P';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
}
