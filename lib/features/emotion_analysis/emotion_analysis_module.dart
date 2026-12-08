import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../profile/data/models/user_profile.dart';
import 'presentation/screens/emotion_check_in_screen.dart';
import 'presentation/screens/emotion_history_screen.dart';

/// Module 2: Emotion Detection and Mental State Analysis System.
///
/// Route arguments for `AppRoutes.emotionCheckIn` / `AppRoutes.emotionHistory`:
///   * a [UserProfile] (caregiver opening a linked patient), or
///   * a map `{'patientId': ..., 'patientName': ...}`, or
///   * nothing: the signed-in user is the patient.
class EmotionAnalysisModule {
  EmotionAnalysisModule._();

  static (String, String?) _patientFrom(BuildContext context) {
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is UserProfile) return (args.uid, args.name);
    if (args is Map && args['patientId'] != null) {
      return (args['patientId'].toString(), args['patientName']?.toString());
    }
    final user = FirebaseAuth.instance.currentUser;
    return (user?.uid ?? '', user?.displayName);
  }

  static Widget checkInFromRoute(BuildContext context) {
    final (patientId, name) = _patientFrom(context);
    if (patientId.isEmpty) return const _SignInRequired();
    return EmotionCheckInScreen(patientId: patientId, patientName: name);
  }

  static Widget historyFromRoute(BuildContext context) {
    final (patientId, name) = _patientFrom(context);
    if (patientId.isEmpty) return const _SignInRequired();
    return EmotionHistoryScreen(patientId: patientId, patientName: name);
  }
}

class _SignInRequired extends StatelessWidget {
  const _SignInRequired();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Mood Check-in')),
    body: const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Text(
          'Please sign in to use mood check-ins.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 18),
        ),
      ),
    ),
  );
}
