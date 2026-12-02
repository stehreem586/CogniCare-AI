import '../../../../core/utils/date_utils.dart';

class AppUser {
  final String uid;
  final String email;
  final String name;
  final String role;
  final String? phone;
  final DateTime? createdAt;

  const AppUser({
    required this.uid,
    required this.email,
    required this.name,
    required this.role,
    this.phone,
    this.createdAt,
  });

  factory AppUser.fromMap(Map<String, dynamic> map, [String? docId]) {
    return AppUser(
      uid: docId ?? map['uid'] ?? '',
      email: map['email'] ?? '',
      name: map['name'] ?? map['displayName'] ?? '',
      role: map['role'] ?? 'patient',
      phone: map['phone'] ?? map['phoneNumber'],
      createdAt: AppDateUtils.fromTimestamp(map['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'email': email,
      'name': name,
      'role': role,
      'phone': phone,
      'createdAt': AppDateUtils.toTimestamp(createdAt),
    };
  }

  AppUser copyWith({
    String? uid,
    String? email,
    String? name,
    String? role,
    String? phone,
    DateTime? createdAt,
  }) {
    return AppUser(
      uid: uid ?? this.uid,
      email: email ?? this.email,
      name: name ?? this.name,
      role: role ?? this.role,
      phone: phone ?? this.phone,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
