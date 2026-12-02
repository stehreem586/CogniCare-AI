import '../../../../core/utils/date_utils.dart';

/// A caregiver's request to be linked to a patient. The patient must approve
/// it before the caregiver gets any access to the patient's data.
class LinkRequest {
  final String id;
  final String caregiverId;
  final String caregiverName;
  final String caregiverEmail;
  final String patientId;
  final String status;
  final DateTime? createdAt;

  const LinkRequest({
    required this.id,
    required this.caregiverId,
    required this.caregiverName,
    required this.caregiverEmail,
    required this.patientId,
    this.status = 'pending',
    this.createdAt,
  });

  /// Document id convention shared with firestore.rules.
  static String buildId(String caregiverId, String patientId) =>
      '${caregiverId}_$patientId';

  factory LinkRequest.fromMap(Map<String, dynamic> map, [String? docId]) {
    return LinkRequest(
      id: docId ?? map['id'] ?? '',
      caregiverId: map['caregiverId'] ?? '',
      caregiverName: map['caregiverName'] ?? '',
      caregiverEmail: map['caregiverEmail'] ?? '',
      patientId: map['patientId'] ?? '',
      status: map['status'] ?? 'pending',
      createdAt: AppDateUtils.fromTimestamp(map['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'caregiverId': caregiverId,
      'caregiverName': caregiverName,
      'caregiverEmail': caregiverEmail,
      'patientId': patientId,
      'status': status,
      'createdAt': AppDateUtils.toTimestamp(createdAt),
    };
  }
}
