import '../../../../core/utils/date_utils.dart';

class UserProfile {
  final String uid;
  final String role;
  final String name;
  final String email;
  final String? phone;
  final String? dateOfBirth;
  final DateTime? createdAt;

  /// Compressed profile picture (base64 JPEG) stored in the user document.
  final String? photoBase64;

  const UserProfile({
    required this.uid,
    required this.role,
    required this.name,
    required this.email,
    this.phone,
    this.dateOfBirth,
    this.createdAt,
    this.photoBase64,
  });

  factory UserProfile.fromMap(Map<String, dynamic> map, [String? docId]) {
    return UserProfile(
      uid: docId ?? map['uid'] ?? '',
      role: map['role'] ?? 'patient',
      name: map['name'] ?? map['fullName'] ?? '',
      email: map['email'] ?? '',
      phone: map['phone'] ?? map['phoneNumber'],
      dateOfBirth: map['dateOfBirth'],
      createdAt: AppDateUtils.fromTimestamp(map['createdAt']),
      photoBase64: map['photoBase64'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'role': role,
      'name': name,
      'email': email,
      'phone': phone,
      'dateOfBirth': dateOfBirth,
      'createdAt': AppDateUtils.toTimestamp(createdAt),
      // Only written when present, so saving a profile never erases the photo.
      if (photoBase64 != null) 'photoBase64': photoBase64,
    };
  }

  UserProfile copyWith({
    String? uid,
    String? role,
    String? name,
    String? email,
    String? phone,
    String? dateOfBirth,
    DateTime? createdAt,
    String? photoBase64,
  }) {
    return UserProfile(
      uid: uid ?? this.uid,
      role: role ?? this.role,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      createdAt: createdAt ?? this.createdAt,
      photoBase64: photoBase64 ?? this.photoBase64,
    );
  }
}
