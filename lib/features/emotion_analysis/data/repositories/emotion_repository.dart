import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../../core/constants/firestore_constants.dart';
import '../models/emotion_models.dart';

/// Reads and writes the emotion history (Module 2, FE-5).
abstract class EmotionRepository {
  Future<String> saveEntry(EmotionLogEntry entry);
  Stream<List<EmotionLogEntry>> watchHistory(String patientId, {int days = 60});
  Future<void> deleteEntry(String patientId, String entryId);
}

/// Stored at `users/{patientId}/emotionLogs/{logId}`, next to the rest of the
/// patient's data, so the existing caregiver-link rules apply.
class FirestoreEmotionRepository implements EmotionRepository {
  FirestoreEmotionRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> _logs(String patientId) => _firestore
      .collection(FirestoreConstants.usersCollection)
      .doc(patientId)
      .collection(FirestoreConstants.emotionLogsSubcollection);

  @override
  Future<String> saveEntry(EmotionLogEntry entry) async {
    final map = entry.toMap();
    final uid = _auth.currentUser?.uid;
    if (uid != null) map['recordedBy'] = uid;
    final doc = await _logs(entry.patientId).add(map);
    return doc.id;
  }

  @override
  Stream<List<EmotionLogEntry>> watchHistory(String patientId, {int days = 60}) {
    final since = DateTime.now().subtract(Duration(days: days));
    return _logs(patientId)
        .where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(since))
        .orderBy('createdAt', descending: true)
        .limit(500)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => EmotionLogEntry.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  @override
  Future<void> deleteEntry(String patientId, String entryId) =>
      _logs(patientId).doc(entryId).delete();
}
