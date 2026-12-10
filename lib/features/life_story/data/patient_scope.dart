import 'package:firebase_core/firebase_core.dart';

import '../../../services/auth_state_service.dart';

/// Decides whose life story a screen shows (Module 4).
///
/// Every life-story screen (hub, library, timeline, relationship map, recall
/// prompts, recall sessions, new memory) asks this one place, so they always
/// agree. The rules are strict on purpose:
///
/// 1. A patient id passed in by navigation wins. A caregiver always opens a
///    life story *for* a specific linked patient, so the id is always passed.
/// 2. A signed-in patient sees their own story.
/// 3. Otherwise there is no patient: the screen shows an empty state. It never
///    guesses (for example "the caregiver's first linked patient"), because a
///    guess shows, or saves into, another patient's life story.
///
/// Without Firebase (widget tests and offline demos) [demoPatientId] is used.
class PatientScope {
  PatientScope._();

  static const String demoPatientId = 'patient_rahim_khan';

  /// The patient id to read and write, or null when no patient is known.
  static String? resolve(String? requested) {
    final id = requested?.trim();
    if (id != null && id.isNotEmpty) return id;
    if (Firebase.apps.isEmpty) return demoPatientId;

    final auth = AuthStateService.instance;
    final uid = auth.currentFirebaseUser?.uid;
    final profile = auth.currentUserProfile;
    if (uid != null && profile != null && profile.uid == uid && profile.role == 'patient') {
      return uid;
    }
    return null;
  }

  /// True when the signed-in user is a patient (their own, read-only view).
  static bool get viewerIsPatient =>
      Firebase.apps.isNotEmpty &&
      AuthStateService.instance.currentUserProfile?.role == 'patient';

  /// Message for a screen opened without a patient.
  static const String noPatientMessage =
      'Choose a patient from your dashboard to see their life story.';
}
