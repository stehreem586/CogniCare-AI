import 'package:flutter_test/flutter_test.dart';
import 'package:cognicare_ai/features/caregiver/data/models/caregiver_patient_link.dart';
import 'package:cognicare_ai/features/caregiver/data/models/link_request.dart';

void main() {
  group('LinkRequest', () {
    test('buildId matches the id convention used by firestore.rules', () {
      expect(LinkRequest.buildId('cg1', 'pt1'), 'cg1_pt1');
    });

    test('round-trips through a map and defaults to pending', () {
      const request = LinkRequest(
        id: 'cg1_pt1',
        caregiverId: 'cg1',
        caregiverName: 'Sara Khan',
        caregiverEmail: 'sara@example.com',
        patientId: 'pt1',
      );
      final map = request.toMap();
      expect(map['status'], 'pending');
      expect(map['caregiverId'], 'cg1');
      expect(map['patientId'], 'pt1');
      expect(map.containsKey('id'), isFalse); // id is the document id

      final restored = LinkRequest.fromMap(map, 'cg1_pt1');
      expect(restored.id, 'cg1_pt1');
      expect(restored.caregiverName, 'Sara Khan');
      expect(restored.status, 'pending');
    });

    test('tolerates missing fields', () {
      final restored = LinkRequest.fromMap({}, 'x');
      expect(restored.caregiverName, '');
      expect(restored.status, 'pending');
    });
  });

  group('CaregiverPatientLink', () {
    test('keeps caregiver name and email for the patient screen', () {
      const link = CaregiverPatientLink(
        id: 'cg1_pt1',
        caregiverId: 'cg1',
        patientId: 'pt1',
        caregiverName: 'Sara Khan',
        caregiverEmail: 'sara@example.com',
      );
      final restored = CaregiverPatientLink.fromMap(link.toMap(), 'cg1_pt1');
      expect(restored.caregiverName, 'Sara Khan');
      expect(restored.caregiverEmail, 'sara@example.com');
    });

    test('old links without name/email still load', () {
      final restored = CaregiverPatientLink.fromMap(
        {'caregiverId': 'a', 'patientId': 'b'},
        'a_b',
      );
      expect(restored.caregiverName, '');
    });
  });
}
