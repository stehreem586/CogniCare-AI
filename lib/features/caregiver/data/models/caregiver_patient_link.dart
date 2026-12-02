import '../../../../core/utils/date_utils.dart';

class CaregiverPatientLink {
  final String id;
  final String caregiverId;
  final String patientId;
  final String caregiverName;
  final String caregiverEmail;
  final DateTime? createdAt;

  const CaregiverPatientLink({
    required this.id,
    required this.caregiverId,
    required this.patientId,
    this.caregiverName = '',
    this.caregiverEmail = '',
    this.createdAt,
  });

  factory CaregiverPatientLink.fromMap(Map<String, dynamic> map, [String? docId]) {
    return CaregiverPatientLink(
      id: docId ?? map['id'] ?? '',
      caregiverId: map['caregiverId'] ?? '',
      patientId: map['patientId'] ?? '',
      caregiverName: map['caregiverName'] ?? '',
      caregiverEmail: map['caregiverEmail'] ?? '',
      createdAt: AppDateUtils.fromTimestamp(map['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'caregiverId': caregiverId,
      'patientId': patientId,
      'caregiverName': caregiverName,
      'caregiverEmail': caregiverEmail,
      'createdAt': AppDateUtils.toTimestamp(createdAt),
    };
  }
}
