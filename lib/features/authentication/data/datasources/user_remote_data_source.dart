import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../../core/constants/firestore_constants.dart';
import '../../../../core/errors/app_exception.dart';
import '../models/app_user.dart';

abstract class UserRemoteDataSource {
  Future<void> createUserProfile(AppUser user);
  Future<AppUser?> getUserById(String uid);
  Future<String?> getUserRole(String uid);
  Future<void> updateUserProfile(AppUser user);
}

class UserRemoteDataSourceImpl implements UserRemoteDataSource {
  final FirebaseFirestore? _customFirestore;

  UserRemoteDataSourceImpl({FirebaseFirestore? firestore})
    : _customFirestore = firestore;

  FirebaseFirestore get _firestore => _customFirestore ?? FirebaseFirestore.instance;

  @override
  Future<void> createUserProfile(AppUser user) async {
    try {
      final normalizedEmail = user.email.trim().toLowerCase();
      final userMap = user.toMap();
      userMap['email'] = normalizedEmail;
      userMap['name'] = user.name.trim();
      userMap['displayName'] = user.name.trim();
      userMap['fullName'] = user.name.trim();
      userMap['role'] = user.role;
      final phone = user.phone?.trim();
      if (phone == null || phone.isEmpty) {
        userMap.remove('phone');
      } else {
        userMap['phone'] = phone;
      }
      userMap['createdAt'] = FieldValue.serverTimestamp();
      userMap['updatedAt'] = FieldValue.serverTimestamp();

      await _firestore
          .collection(FirestoreConstants.usersCollection)
          .doc(user.uid)
          .set(userMap, SetOptions(merge: true));

      // Keep the email lookup separate from the protected user profile. This
      // lets a caregiver find a patient without exposing patient documents.
      try {
        await _firestore
            .collection(FirestoreConstants.userLookupCollection)
            .doc(normalizedEmail)
            .set({
              FirestoreConstants.fieldUid: user.uid,
              FirestoreConstants.fieldEmail: normalizedEmail,
              FirestoreConstants.fieldRole: user.role,
            }, SetOptions(merge: true));
      } catch (lookupErr) {
        debugPrint('userLookup write non-fatal warning: $lookupErr');
      }

      // If patient, initialize default empty health profile document
      if (user.role == 'patient') {
        try {
          await _firestore
              .collection(FirestoreConstants.usersCollection)
              .doc(user.uid)
              .collection(FirestoreConstants.healthProfileSubcollection)
              .doc(FirestoreConstants.healthProfileDocId)
              .set({
                FirestoreConstants.fieldDementiaStage: 'Unspecified',
                FirestoreConstants.fieldMedicalHistory: '',
                FirestoreConstants.fieldCareNotes: '',
                FirestoreConstants.fieldUpdatedAt: FieldValue.serverTimestamp(),
              }, SetOptions(merge: true));
        } catch (healthErr) {
          debugPrint('Health profile initialization non-fatal warning: $healthErr');
        }
      }
    } catch (e) {
      debugPrint('Firestore error during profile creation: $e');
      throw AppException.fromFirebaseException(e);
    }
  }

  @override
  Future<AppUser?> getUserById(String uid) async {
    try {
      final doc = await _firestore
          .collection(FirestoreConstants.usersCollection)
          .doc(uid)
          .get();

      if (!doc.exists || doc.data() == null) {
        return null;
      }
      final appUser = AppUser.fromMap(doc.data()!, doc.id);

      // Backfill the lookup entry for accounts created before the lookup
      // collection existed. Only writes when it is missing, and never breaks
      // the user read if it fails.
      try {
        final lookupRef = _firestore
            .collection(FirestoreConstants.userLookupCollection)
            .doc(appUser.email.trim().toLowerCase());
        final lookupSnap = await lookupRef.get();
        if (!lookupSnap.exists) {
          await lookupRef.set({
            FirestoreConstants.fieldUid: appUser.uid,
            FirestoreConstants.fieldEmail: appUser.email.trim().toLowerCase(),
            FirestoreConstants.fieldRole: appUser.role,
          });
        }
      } catch (e) {
        debugPrint('userLookup backfill non-fatal warning: $e');
      }

      return appUser;
    } catch (e) {
      throw AppException.fromFirebaseException(e);
    }
  }

  @override
  Future<String?> getUserRole(String uid) async {
    try {
      final doc = await _firestore
          .collection(FirestoreConstants.usersCollection)
          .doc(uid)
          .get();

      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        final role = data[FirestoreConstants.fieldRole] as String?;
        return role;
      }
      return null;
    } catch (e) {
      throw AppException.fromFirebaseException(e);
    }
  }

  @override
  Future<void> updateUserProfile(AppUser user) async {
    try {
      final targetUid = user.uid.isNotEmpty
          ? user.uid
          : FirebaseAuth.instance.currentUser?.uid;

      if (targetUid == null || targetUid.isEmpty) {
        throw const AppException(
          'User ID is missing. Cannot update user profile.',
        );
      }

      final userMap = user.copyWith(uid: targetUid).toMap();
      userMap['updatedAt'] = FieldValue.serverTimestamp();

      await _firestore
          .collection(FirestoreConstants.usersCollection)
          .doc(targetUid)
          .set(userMap, SetOptions(merge: true));
    } catch (e) {
      throw AppException.fromFirebaseException(e);
    }
  }
}
