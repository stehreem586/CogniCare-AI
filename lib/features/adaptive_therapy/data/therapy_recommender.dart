import 'dart:async';

import 'package:firebase_core/firebase_core.dart';

import '../../emotion_analysis/data/models/emotion_models.dart';
import '../../emotion_analysis/data/repositories/emotion_repository.dart';
import 'mock_therapy_data.dart';
import 'models/therapy_models.dart';

/// Today's therapy suggestion for one patient (Module 5).
class MoodRecommendation {
  const MoodRecommendation({
    required this.activity,
    required this.route,
    required this.reason,
    this.mood,
    this.moodAt,
  });

  final TherapyActivity activity;

  /// Where "Start" goes. Activities that open on their detail page get
  /// [activity] as the route argument.
  final String route;

  /// One plain sentence that says why this was suggested.
  final String reason;

  /// The latest mood check-in it was based on, if any.
  final EmotionState? mood;
  final DateTime? moodAt;
}

/// Picks the activity from the patient's most recent mood check-in:
///
/// * anxious, angry or confused: relaxation (scope FE-3: "recommend
///   relaxation exercises when stress or confusion is detected");
/// * sad: reminiscence with happy memories;
/// * calm or happy: a cognitive game (FE-1);
/// * no recent check-in: a gentle relaxation start.
class TherapyRecommender {
  TherapyRecommender._();

  /// Check-ins older than this no longer describe "how you feel now".
  static const Duration moodValidFor = Duration(days: 2);

  static MoodRecommendation forMood(
    EmotionState? mood, {
    DateTime? at,
    String patientName = '',
  }) {
    final you = patientName.trim().isEmpty ? 'you' : patientName.trim();
    switch (mood) {
      case EmotionState.anxious:
      case EmotionState.angry:
      case EmotionState.confused:
        return MoodRecommendation(
          activity: MockTherapyCatalog.breathing,
          route: TherapyRouteNames.activityDetail,
          reason:
              '${you == 'you' ? 'Your last mood check-in showed you' : 'The last mood check-in showed $you'} felt '
              '${mood!.label.toLowerCase()}. Slow breathing helps the mind '
              'settle.',
          mood: mood,
          moodAt: at,
        );
      case EmotionState.sad:
        return MoodRecommendation(
          activity: MockTherapyCatalog.reminiscence,
          route: TherapyRouteNames.memoryExercise,
          reason:
              '${you == 'you' ? 'Your last mood check-in showed you' : 'The last mood check-in showed $you'} felt sad. Looking at a calm, '
              'happy scene and remembering it can lift the mood.',
          mood: mood,
          moodAt: at,
        );
      case EmotionState.happy:
      case EmotionState.calm:
        return MoodRecommendation(
          activity: MockTherapyCatalog.cognitiveGame,
          route: TherapyRouteNames.cognitiveGame,
          reason:
              '${you == 'you' ? 'Your last mood check-in showed you' : 'The last mood check-in showed $you'} felt '
              '${mood!.label.toLowerCase()}. A good moment to train memory '
              'with a game.',
          mood: mood,
          moodAt: at,
        );
      case null:
        return const MoodRecommendation(
          activity: MockTherapyCatalog.breathing,
          route: TherapyRouteNames.activityDetail,
          reason:
              'A gentle start for today. After a mood check-in, suggestions '
              'follow how you feel.',
        );
    }
  }

  /// Reads the latest check-in of [patientId] and recommends from it.
  static Future<MoodRecommendation> load(
    String? patientId, {
    String patientName = '',
    EmotionRepository? repository,
  }) async {
    final entry = await latestMood(patientId, repository: repository);
    return forMood(entry?.state, at: entry?.createdAt, patientName: patientName);
  }

  /// The newest check-in of the last [moodValidFor], or null.
  static Future<EmotionLogEntry?> latestMood(
    String? patientId, {
    EmotionRepository? repository,
    Duration within = moodValidFor,
  }) async {
    final id = patientId?.trim() ?? '';
    if (id.isEmpty || (repository == null && Firebase.apps.isEmpty)) {
      return null;
    }
    try {
      final entries = await (repository ?? FirestoreEmotionRepository())
          .watchHistory(id, days: within.inDays.clamp(1, 60))
          .first
          .timeout(const Duration(seconds: 6));
      if (entries.isEmpty) return null;
      final sorted = [...entries]
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      final newest = sorted.first;
      if (DateTime.now().difference(newest.createdAt) > within) return null;
      return newest;
    } catch (_) {
      return null;
    }
  }
}
