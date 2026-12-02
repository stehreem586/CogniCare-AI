import '../../../profile/data/models/health_profile.dart';
import '../../../profile/data/models/user_profile.dart';
import '../../data/models/caregiver_patient_link.dart';
import '../../data/models/link_request.dart';

abstract class CaregiverRepository {
  Future<List<CaregiverPatientLink>> getLinkedPatients({required String caregiverId});
  Future<List<UserProfile>> getLinkedPatientProfiles({required String caregiverId});
  Future<UserProfile?> getPatientProfile({required String patientId});
  Future<HealthProfile?> getPatientHealthProfile({required String patientId});
  Future<void> updatePatientProfile({required UserProfile profile});
  Future<void> updatePatientHealthProfile({
    required String patientId,
    required HealthProfile profile,
  });
  Future<void> sendLinkRequest({
    required String caregiverId,
    required String caregiverName,
    required String caregiverEmail,
    required String patientEmail,
  });
  Stream<List<LinkRequest>> streamPendingRequests({required String patientId});
  Stream<List<CaregiverPatientLink>> streamLinkedCaregivers({
    required String patientId,
  });
  Future<void> approveRequest({required LinkRequest request});
  Future<void> declineRequest({required String requestId});
  Future<void> removeLink({required String linkId});
}
