import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/constants/firestore_constants.dart';
import '../models/recall_prompt_model.dart';
import '../models/recall_session_models.dart';

CollectionReference<Map<String, dynamic>> _patientCollection(
  String patientId,
  String name,
) => FirebaseFirestore.instance
    .collection(FirestoreConstants.usersCollection)
    .doc(patientId)
    .collection(name);

/// Saves and loads FE-5 session results: users/{patientId}/recallSessions.
class RecallSessionRepository {
  RecallSessionRepository._();

  static const String collection = 'recallSessions';

  /// Returns true when the result was stored in Firestore.
  static Future<bool> save(RecallSessionResult result) async {
    if (Firebase.apps.isEmpty) return false;
    try {
      await _patientCollection(result.patientId, collection)
          .doc(result.id)
          .set(result.toMap())
          .timeout(const Duration(seconds: 8));
      return true;
    } catch (error) {
      debugPrint('RecallSessionRepository.save failed: $error');
      return false;
    }
  }

  /// Newest first.
  static Future<List<RecallSessionResult>> fetch(
    String patientId, {
    int limit = 30,
  }) async {
    if (Firebase.apps.isEmpty) return const [];
    try {
      final snapshot = await _patientCollection(patientId, collection)
          .orderBy('completedAt', descending: true)
          .limit(limit)
          .get()
          .timeout(const Duration(seconds: 8));
      return snapshot.docs
          .map((doc) => RecallSessionResult.fromMap(doc.data(), doc.id))
          .toList();
    } catch (error) {
      debugPrint('RecallSessionRepository.fetch failed: $error');
      return const [];
    }
  }
}

/// Saves caregiver recall prompts (FE-4): users/{patientId}/recallPrompts.
/// Prompts with status "sent" are used as extra questions in the patient's
/// "Do you remember?" sessions.
class RecallPromptRepository {
  RecallPromptRepository._();

  static const String collection = 'recallPrompts';

  static Future<bool> save(String patientId, RecallPromptModel prompt) async {
    if (Firebase.apps.isEmpty) return false;
    try {
      // Photos stay on the memory document; never copy large images here.
      final data = prompt.toMap()
        ..['photoBase64'] = null
        ..['localImagePath'] = null;
      await _patientCollection(patientId, collection)
          .doc(prompt.id)
          .set(data)
          .timeout(const Duration(seconds: 8));
      return true;
    } catch (error) {
      debugPrint('RecallPromptRepository.save failed: $error');
      return false;
    }
  }

  static Future<bool> delete(String patientId, String promptId) async {
    if (Firebase.apps.isEmpty) return false;
    try {
      await _patientCollection(patientId, collection)
          .doc(promptId)
          .delete()
          .timeout(const Duration(seconds: 8));
      return true;
    } catch (error) {
      debugPrint('RecallPromptRepository.delete failed: $error');
      return false;
    }
  }

  /// Newest first.
  static Future<List<RecallPromptModel>> fetchAll(String patientId) async {
    if (Firebase.apps.isEmpty) return const [];
    try {
      final snapshot = await _patientCollection(patientId, collection)
          .get()
          .timeout(const Duration(seconds: 8));
      final list = snapshot.docs
          .map((doc) => RecallPromptModel.fromMap(doc.data(), doc.id))
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    } catch (error) {
      debugPrint('RecallPromptRepository.fetchAll failed: $error');
      return const [];
    }
  }

  static Future<List<RecallPromptModel>> fetchSent(String patientId) async {
    final all = await fetchAll(patientId);
    return all.where((p) => p.status == 'sent').toList();
  }
}
