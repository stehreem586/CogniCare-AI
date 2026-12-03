import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/constants/firestore_constants.dart';

/// Saves or removes the compressed profile picture (base64 JPEG) stored in
/// the user's own document: users/{uid}.photoBase64.
class ProfilePhotoService {
  ProfilePhotoService._();

  /// Pass null to remove the photo. Returns true when Firestore was updated.
  static Future<bool> save(String uid, String? photoBase64) async {
    if (Firebase.apps.isEmpty || uid.isEmpty) return false;
    try {
      await FirebaseFirestore.instance
          .collection(FirestoreConstants.usersCollection)
          .doc(uid)
          .update({'photoBase64': photoBase64 ?? FieldValue.delete()})
          .timeout(const Duration(seconds: 10));
      return true;
    } catch (error) {
      debugPrint('ProfilePhotoService.save failed: $error');
      return false;
    }
  }
}
