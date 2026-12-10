import 'dart:async';

import 'package:firebase_core/firebase_core.dart';

import '../../emotion_analysis/data/models/emotion_models.dart';
import '../../emotion_analysis/data/repositories/emotion_repository.dart';
import 'mock_therapy_data.dart';
import 'models/therapy_models.dart';
import 'repositories/adaptive_therapy_repository.dart';
import 'therapy_progress.dart';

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

  /// The activity and page for each kind of therapy.
  static TherapyActivity activityFor(TherapyKind kind) => switch (kind) {
    TherapyKind.relaxation => MockTherapyCatalog.breathing,
    TherapyKind.mindfulness => MockTherapyCatalog.mindfulness,
    TherapyKind.game => MockTherapyCatalog.cognitiveGame,
    TherapyKind.reminiscence => MockTherapyCatalog.reminiscence,
    TherapyKind.routine => MockTherapyCatalog.routine,
  };

  /// Games and the memory exercise open straight away; the others show
  /// their detail page first.
  static String routeFor(TherapyKind kind) => switch (kind) {
    TherapyKind.game => TherapyRouteNames.cognitiveGame,
    TherapyKind.reminiscence => TherapyRouteNames.memoryExercise,
    _ => TherapyRouteNames.activityDetail,
  };

  /// What to offer instead when [kind] was already done today, keeping the
  /// same purpose (calming stays calming, memory practice stays memory).
  static TherapyKind alternativeTo(TherapyKind kind) => switch (kind) {
    TherapyKind.relaxation => TherapyKind.mindfulness,
    TherapyKind.mindfulness => TherapyKind.relaxation,
    TherapyKind.game => TherapyKind.reminiscence,
    TherapyKind.reminiscence => TherapyKind.game,
    TherapyKind.routine => TherapyKind.mindfulness,
  };

  /// What comes well after finishing [kind].
  static TherapyKind nextAfter(TherapyKind kind) => switch (kind) {
    TherapyKind.relaxation => TherapyKind.mindfulness,
    TherapyKind.mindfulness => TherapyKind.routine,
    TherapyKind.game => TherapyKind.reminiscence,
    TherapyKind.reminiscence => TherapyKind.relaxation,
    TherapyKind.routine => TherapyKind.game,
  };

  /// Check-up scores below this get gentle memory practice instead of a
  /// game.
  static const int lowCheckupScore = 50;

  /// Full decision (Module 5):
  /// 1. a recent mood check-in decides first (see [forMood]);
  /// 2. without one, the latest memory check-up decides: a low score gets
  ///    gentle reminiscence, a good score a memory game;
  /// 3. with neither, a gentle relaxation start;
  /// 4. an activity already done today is swapped for one with the same
  ///    purpose ([alternativeTo]).
  static MoodRecommendation decide({
    EmotionState? mood,
    DateTime? moodAt,
    int? checkupScore,
    Set<TherapyKind> doneToday = const {},
    String patientName = '',
  }) {
    var base = forMood(mood, at: moodAt, patientName: patientName);
    if (mood == null && checkupScore != null) {
      final low = checkupScore < lowCheckupScore;
      final kind = low ? TherapyKind.reminiscence : TherapyKind.game;
      base = MoodRecommendation(
        activity: activityFor(kind),
        route: routeFor(kind),
        reason: low
            ? 'The last memory check-up score was $checkupScore / 100. '
                  'Gentle memory practice helps a little every day.'
            : 'The last memory check-up went well ($checkupScore / 100). '
                  'A memory game keeps the mind active.',
      );
    }
    final kind = TherapyKind.fromCategory(base.activity.category);
    if (kind == null || !doneToday.contains(kind)) return base;
    final other = alternativeTo(kind);
    if (doneToday.contains(other)) return base;
    return MoodRecommendation(
      activity: activityFor(other),
      route: routeFor(other),
      reason:
          '${base.reason} ${base.activity.title} is already done today, so '
          'here is something different with the same aim.',
      mood: base.mood,
      moodAt: base.moodAt,
    );
  }

  /// Newest completed check-up score of the last two weeks, or null.
  static Future<int?> latestCheckupScore(String? patientId) async {
    final id = patientId?.trim() ?? '';
    if (id.isEmpty || Firebase.apps.isEmpty) return null;
    try {
      final reports = await AdaptiveTherapyRepository.fetchAssessmentReports(
        patientId: id,
      ).timeout(const Duration(seconds: 8));
      if (reports.isEmpty) return null;
      final done = reports.first.completedAt;
      if (done == null ||
          DateTime.now().difference(done) > const Duration(days: 14)) {
        return null;
      }
      return reports.first.overallScore;
    } catch (_) {
      return null;
    }
  }

  /// Reads the latest check-in of [patientId] and recommends from it.
  static Future<MoodRecommendation> load(
    String? patientId, {
    String patientName = '',
    EmotionRepository? repository,
  }) async {
    final entry = await latestMood(patientId, repository: repository);
    return forMood(
      entry?.state,
      at: entry?.createdAt,
      patientName: patientName,
    );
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

/// Everything the patient's therapy page shows, loaded in one go.
class TherapyOverview {
  const TherapyOverview({
    required this.recommendation,
    this.sessions = const [],
    this.savedIds = const {},
  });

  final MoodRecommendation recommendation;

  /// Finished activities of the last 30 days, newest first.
  final List<TherapySessionRecord> sessions;
  final Set<String> savedIds;

  List<TherapyActivity> get savedActivities => [
    for (final a in MockTherapyCatalog.all)
      if (savedIds.contains(a.id)) a,
  ];

  /// Loads mood, check-up, history and saved activities in parallel.
  static Future<TherapyOverview> load(
    String? patientId, {
    String patientName = '',
  }) async {
    final id = patientId?.trim() ?? '';
    final moodF = TherapyRecommender.latestMood(id);
    final checkupF = TherapyRecommender.latestCheckupScore(id);
    final sessionsF = TherapyProgress.recent(id);
    final savedF = _saved(id);
    final mood = await moodF;
    final checkup = await checkupF;
    final sessions = await sessionsF;
    final saved = await savedF;
    return TherapyOverview(
      recommendation: TherapyRecommender.decide(
        mood: mood?.state,
        moodAt: mood?.createdAt,
        checkupScore: checkup,
        doneToday: TherapyProgress.doneToday(sessions),
        patientName: patientName,
      ),
      sessions: sessions,
      savedIds: saved,
    );
  }

  static Future<Set<String>> _saved(String id) async {
    final store = TherapyProgress.store;
    if (id.isEmpty || store == null) return const {};
    try {
      return await store
          .savedActivityIds(id)
          .timeout(const Duration(seconds: 6));
    } catch (_) {
      return const {};
    }
  }
}
