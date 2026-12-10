import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../core/constants/firestore_constants.dart';
import '../../../../core/constants/role_constants.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../profile/data/models/health_profile.dart';
import '../../../profile/data/models/user_profile.dart';
import '../models/caregiver_patient_link.dart';
import '../models/link_request.dart';

abstract class CaregiverRemoteDataSource {
  Future<List<CaregiverPatientLink>> getLinkedPatients({
    required String caregiverId,
  });
  Future<List<UserProfile>> getLinkedPatientProfiles({
    required String caregiverId,
  });
  Future<UserProfile?> getPatientProfile({required String patientId});
  Future<HealthProfile?> getPatientHealthProfile({required String patientId});
  Future<void> updatePatientProfile({required UserProfile profile});
  Future<void> updatePatientHealthProfile({
    required String patientId,
    required HealthProfile profile,
  });
  /// Sends a link request. The caregiver gets NO access until the patient
  /// approves it.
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

class CaregiverRemoteDataSourceImpl implements CaregiverRemoteDataSource {
  final FirebaseFirestore _firestore;

  /// The caregiver's linked patients from the last fetch, so opening a
  /// patient's pages does not download the whole list again every time.
  /// Only used to route pages faster: Firestore rules still check the link
  /// on every read. Kept for [_linkedCacheLife]; cleared on sign-out and
  /// account switch (AuthStateService.clearPatientCaches).
  static final Map<String, (DateTime, List<UserProfile>)> _linkedCache = {};
  static const Duration _linkedCacheLife = Duration(minutes: 2);

  /// Fresh cached linked patients of [caregiverId], or null.
  static List<UserProfile>? cachedLinkedPatients(String caregiverId) {
    final entry = _linkedCache[caregiverId];
    if (entry == null) return null;
    if (DateTime.now().difference(entry.$1) > _linkedCacheLife) {
      _linkedCache.remove(caregiverId);
      return null;
    }
    return entry.$2;
  }

  static void clearLinkedCache() => _linkedCache.clear();

  CaregiverRemoteDataSourceImpl({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  @override
  Future<List<CaregiverPatientLink>> getLinkedPatients({
    required String caregiverId,
  }) async {
    try {
      final snapshot = await _firestore
          .collection(FirestoreConstants.caregiverPatientLinksCollection)
          .where(FirestoreConstants.fieldCaregiverId, isEqualTo: caregiverId)
          .get();

      return snapshot.docs
          .map((doc) => CaregiverPatientLink.fromMap(doc.data(), doc.id))
          .toList();
    } catch (e) {
      throw AppException.fromFirebaseException(e);
    }
  }

  @override
  Future<List<UserProfile>> getLinkedPatientProfiles({
    required String caregiverId,
  }) async {
    try {
      final links = await getLinkedPatients(caregiverId: caregiverId);
      if (links.isEmpty) {
        _linkedCache[caregiverId] = (DateTime.now(), const []);
        return [];
      }

      // All profiles at once instead of one after another.
      final profiles = await Future.wait([
        for (final link in links) getPatientProfile(patientId: link.patientId),
      ]);
      final patientProfiles = profiles.whereType<UserProfile>().toList();
      _linkedCache[caregiverId] = (DateTime.now(), patientProfiles);
      return patientProfiles;
    } catch (e) {
      throw AppException.fromFirebaseException(e);
    }
  }

  @override
  Future<UserProfile?> getPatientProfile({required String patientId}) async {
    try {
      final doc = await _firestore
          .collection(FirestoreConstants.usersCollection)
          .doc(patientId)
          .get();

      if (!doc.exists || doc.data() == null) {
        return null;
      }
      return UserProfile.fromMap(doc.data()!, doc.id);
    } catch (e) {
      throw AppException.fromFirebaseException(e);
    }
  }

  @override
  Future<HealthProfile?> getPatientHealthProfile({
    required String patientId,
  }) async {
    try {
      final doc = await _firestore
          .collection(FirestoreConstants.usersCollection)
          .doc(patientId)
          .collection(FirestoreConstants.healthProfileSubcollection)
          .doc(FirestoreConstants.healthProfileDocId)
          .get();

      if (!doc.exists || doc.data() == null) {
        return const HealthProfile();
      }
      return HealthProfile.fromMap(doc.data()!);
    } catch (e) {
      throw AppException.fromFirebaseException(e);
    }
  }

  @override
  Future<void> updatePatientProfile({required UserProfile profile}) async {
    try {
      if (profile.uid.isEmpty) {
        throw const AppException(
          'Patient ID is missing. Cannot update profile.',
        );
      }
      final profileMap = profile.toMap();
      profileMap.remove('createdAt');
      profileMap['updatedAt'] = FieldValue.serverTimestamp();
      profileMap['name'] = profile.name.trim();
      profileMap['displayName'] = profile.name.trim();
      profileMap['fullName'] = profile.name.trim();

      await _firestore
          .collection(FirestoreConstants.usersCollection)
          .doc(profile.uid)
          .set(profileMap, SetOptions(merge: true));
    } catch (e) {
      throw AppException.fromFirebaseException(e);
    }
  }

  @override
  Future<void> updatePatientHealthProfile({
    required String patientId,
    required HealthProfile profile,
  }) async {
    try {
      await _firestore
          .collection(FirestoreConstants.usersCollection)
          .doc(patientId)
          .collection(FirestoreConstants.healthProfileSubcollection)
          .doc(FirestoreConstants.healthProfileDocId)
          .set(profile.toMap(), SetOptions(merge: true));
    } catch (e) {
      throw AppException.fromFirebaseException(e);
    }
  }

  @override
  Future<void> sendLinkRequest({
    required String caregiverId,
    required String caregiverName,
    required String caregiverEmail,
    required String patientEmail,
  }) async {
    try {
      final normalizedEmail = patientEmail.trim().toLowerCase();
      if (normalizedEmail == caregiverEmail.trim().toLowerCase()) {
        throw const AppException('You cannot link to your own account.');
      }

      final lookup = await _firestore
          .collection(FirestoreConstants.userLookupCollection)
          .doc(normalizedEmail)
          .get();

      final lookupData = lookup.data();
      // One neutral message for "no such email" and "not a patient" so the
      // form cannot be used to discover which emails are registered.
      if (lookupData == null ||
          lookupData[FirestoreConstants.fieldRole] != RoleConstants.patient) {
        throw const AppException(
          'No patient account was found with this email address.',
        );
      }
      final patientId = lookupData[FirestoreConstants.fieldUid] as String?;
      if (patientId == null || patientId.isEmpty) {
        throw const AppException(
          'No patient account was found with this email address.',
        );
      }

      final linksRef = _firestore.collection(
        FirestoreConstants.caregiverPatientLinksCollection,
      );
      final existingLink = await linksRef
          .where(FirestoreConstants.fieldCaregiverId, isEqualTo: caregiverId)
          .where(FirestoreConstants.fieldPatientId, isEqualTo: patientId)
          .limit(1)
          .get();
      if (existingLink.docs.isNotEmpty) {
        throw const AppException('This patient is already linked to you.');
      }

      final requestsRef = _firestore.collection(
        FirestoreConstants.linkRequestsCollection,
      );
      final existingRequest = await requestsRef
          .where(FirestoreConstants.fieldCaregiverId, isEqualTo: caregiverId)
          .where(FirestoreConstants.fieldPatientId, isEqualTo: patientId)
          .limit(1)
          .get();
      if (existingRequest.docs.isNotEmpty) {
        throw const AppException(
          'A request is already waiting for this patient to approve.',
        );
      }

      await requestsRef
          .doc(LinkRequest.buildId(caregiverId, patientId))
          .set({
            FirestoreConstants.fieldCaregiverId: caregiverId,
            FirestoreConstants.fieldCaregiverName: caregiverName.trim(),
            FirestoreConstants.fieldCaregiverEmail:
                caregiverEmail.trim().toLowerCase(),
            FirestoreConstants.fieldPatientId: patientId,
            FirestoreConstants.fieldStatus:
                FirestoreConstants.requestStatusPending,
            FirestoreConstants.fieldCreatedAt: FieldValue.serverTimestamp(),
          });
    } catch (e) {
      throw AppException.fromFirebaseException(e);
    }
  }

  @override
  Stream<List<LinkRequest>> streamPendingRequests({required String patientId}) {
    return _firestore
        .collection(FirestoreConstants.linkRequestsCollection)
        .where(FirestoreConstants.fieldPatientId, isEqualTo: patientId)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => LinkRequest.fromMap(d.data(), d.id))
              .toList(),
        );
  }

  @override
  Stream<List<CaregiverPatientLink>> streamLinkedCaregivers({
    required String patientId,
  }) {
    return _firestore
        .collection(FirestoreConstants.caregiverPatientLinksCollection)
        .where(FirestoreConstants.fieldPatientId, isEqualTo: patientId)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => CaregiverPatientLink.fromMap(d.data(), d.id))
              .toList(),
        );
  }

  @override
  Future<void> approveRequest({required LinkRequest request}) async {
    try {
      // Link creation and request deletion succeed or fail together.
      final batch = _firestore.batch();
      batch.set(
        _firestore
            .collection(FirestoreConstants.caregiverPatientLinksCollection)
            .doc(request.id),
        {
          FirestoreConstants.fieldCaregiverId: request.caregiverId,
          FirestoreConstants.fieldPatientId: request.patientId,
          FirestoreConstants.fieldCaregiverName: request.caregiverName,
          FirestoreConstants.fieldCaregiverEmail: request.caregiverEmail,
          FirestoreConstants.fieldCreatedAt: FieldValue.serverTimestamp(),
        },
      );
      batch.delete(
        _firestore
            .collection(FirestoreConstants.linkRequestsCollection)
            .doc(request.id),
      );
      await batch.commit();
    } catch (e) {
      throw AppException.fromFirebaseException(e);
    }
  }

  @override
  Future<void> declineRequest({required String requestId}) async {
    try {
      await _firestore
          .collection(FirestoreConstants.linkRequestsCollection)
          .doc(requestId)
          .delete();
    } catch (e) {
      throw AppException.fromFirebaseException(e);
    }
  }

  @override
  Future<void> removeLink({required String linkId}) async {
    try {
      await _firestore
          .collection(FirestoreConstants.caregiverPatientLinksCollection)
          .doc(linkId)
          .delete();
    } catch (e) {
      throw AppException.fromFirebaseException(e);
    }
  }
}
