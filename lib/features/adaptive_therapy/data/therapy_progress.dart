import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../services/adaptive_therapy_service.dart';
import 'models/therapy_models.dart';

/// How the patient felt right after an activity.
enum FeelingAfter {
  better('Better', '😊'),
  same('The same', '😐'),
  worse('Worse', '😟');

  const FeelingAfter(this.label, this.emoji);

  final String label;
  final String emoji;

  static FeelingAfter? fromName(Object? name) {
    for (final f in values) {
      if (f.name == name) return f;
    }
    return null;
  }
}

/// The five kinds of therapy activity (Module 5). Saved sessions store the
/// category text; [TherapyKind.fromCategory] maps it back.
enum TherapyKind {
  relaxation('Relaxation'),
  mindfulness('Mindfulness'),
  game('Games'),
  reminiscence('Memory'),
  routine('Routine');

  const TherapyKind(this.category);

  /// Category written to Firestore for sessions of this kind.
  final String category;

  static TherapyKind? fromCategory(String category) {
    final c = category.toLowerCase();
    for (final k in values) {
      if (k.category.toLowerCase() == c) return k;
    }
    if (c.contains('relax')) return relaxation;
    if (c.contains('mind')) return mindfulness;
    if (c.contains('game') || c.contains('cognitive')) return game;
    if (c.contains('memory') || c.contains('remin')) return reminiscence;
    if (c.contains('routine')) return routine;
    return null;
  }
}

/// One finished therapy activity, as saved in `activitySessions`.
class TherapySessionRecord {
  const TherapySessionRecord({
    required this.id,
    required this.activityId,
    required this.title,
    required this.category,
    required this.difficulty,
    required this.score,
    required this.scored,
    required this.durationSeconds,
    required this.completedAt,
    this.feelingAfter,
  });

  final String id;
  final String activityId;
  final String title;
  final String category;
  final TherapyDifficulty difficulty;

  /// 0..1; only meaningful when [scored] (games and memory exercises).
  final double score;
  final bool scored;
  final int durationSeconds;
  final DateTime completedAt;
  final FeelingAfter? feelingAfter;

  TherapyKind? get kind => TherapyKind.fromCategory(category);

  int get percentage => (score * 100).round();

  factory TherapySessionRecord.fromMap(String id, Map<String, dynamic> map) {
    final difficultyName = '${map['difficulty'] ?? ''}';
    return TherapySessionRecord(
      id: id,
      activityId: '${map['activityId'] ?? ''}',
      title: '${map['activityTitle'] ?? 'Activity'}',
      category: '${map['category'] ?? ''}',
      difficulty: TherapyDifficulty.values.firstWhere(
        (d) => d.name == difficultyName,
        orElse: () => TherapyDifficulty.easy,
      ),
      score: (map['performanceScore'] as num? ?? 0).toDouble().clamp(0.0, 1.0),
      scored: map['scored'] as bool? ?? true,
      durationSeconds: (map['durationSeconds'] as num? ?? 0).toInt(),
      completedAt:
          DateTime.tryParse('${map['completedAt'] ?? ''}')?.toLocal() ??
          DateTime.fromMillisecondsSinceEpoch(0),
      feelingAfter: FeelingAfter.fromName(map['feelingAfter']),
    );
  }
}

/// Where therapy progress is kept. Firestore in the app; tests use
/// [MemoryTherapyProgressStore].
abstract class TherapyProgressStore {
  /// Saves a finished activity; returns its id.
  Future<String> saveResult(String patientId, TherapyActivityResult result);

  Future<void> saveFeeling(String sessionId, FeelingAfter feeling);

  /// Sessions of the last [days] days, newest first.
  Future<List<TherapySessionRecord>> recentSessions(
    String patientId, {
    int days = 30,
  });

  Future<Set<String>> savedActivityIds(String patientId);

  Future<void> setSaved(String patientId, String activityId, bool saved);
}

/// Uses the existing `activitySessions` and `patientPreferences`
/// collections (and their Firestore rules).
class FirestoreTherapyProgressStore implements TherapyProgressStore {
  FirestoreTherapyProgressStore([FirebaseFirestore? firestore])
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _sessions =>
      _db.collection('activitySessions');

  @override
  Future<String> saveResult(
    String patientId,
    TherapyActivityResult result,
  ) async {
    final now = DateTime.now();
    final session = ActivitySession(
      patientId: patientId,
      activityId: result.activityId,
      category: result.category,
      activityTitle: result.activityTitle,
      startedAt: now.subtract(Duration(seconds: result.elapsedSeconds)),
      completedAt: now,
      difficulty: result.difficulty,
      performanceScore: result.scored
          ? AdaptiveTherapyService.calculatePerformanceScore(
              correctAnswers: result.correctAnswers,
              totalQuestions: result.totalQuestions,
            )
          : 1.0,
      durationSeconds: result.elapsedSeconds,
    );
    final doc = await _sessions.add({
      ...session.toFirestore(),
      'scored': result.scored,
    });
    return doc.id;
  }

  @override
  Future<void> saveFeeling(String sessionId, FeelingAfter feeling) =>
      _sessions.doc(sessionId).update({'feelingAfter': feeling.name});

  @override
  Future<List<TherapySessionRecord>> recentSessions(
    String patientId, {
    int days = 30,
  }) async {
    // Only an equality filter: no composite index needed. Old sessions are
    // dropped here.
    final snap = await _sessions.where('patientId', isEqualTo: patientId).get();
    final since = DateTime.now().subtract(Duration(days: days));
    final list =
        snap.docs
            .map((d) => TherapySessionRecord.fromMap(d.id, d.data()))
            .where((r) => r.completedAt.isAfter(since))
            .toList()
          ..sort((a, b) => b.completedAt.compareTo(a.completedAt));
    return list;
  }

  @override
  Future<Set<String>> savedActivityIds(String patientId) async {
    final doc = await _db.collection('patientPreferences').doc(patientId).get();
    final ids = doc.data()?['savedActivities'] as List<dynamic>? ?? const [];
    return ids.map((e) => '$e').toSet();
  }

  @override
  Future<void> setSaved(String patientId, String activityId, bool saved) =>
      _db.collection('patientPreferences').doc(patientId).set({
        'patientId': patientId,
        'savedActivities': saved
            ? FieldValue.arrayUnion([activityId])
            : FieldValue.arrayRemove([activityId]),
      }, SetOptions(merge: true));
}

/// In-memory store for tests and for running without Firebase.
class MemoryTherapyProgressStore implements TherapyProgressStore {
  final Map<String, Map<String, dynamic>> sessions = {};
  final Map<String, Set<String>> saved = {};
  int _next = 0;

  @override
  Future<String> saveResult(
    String patientId,
    TherapyActivityResult result,
  ) async {
    final id = 's${_next++}';
    sessions[id] = {
      'patientId': patientId,
      'activityId': result.activityId,
      'activityTitle': result.activityTitle,
      'category': result.category,
      'difficulty': result.difficulty.name,
      'performanceScore': result.scored
          ? AdaptiveTherapyService.calculatePerformanceScore(
              correctAnswers: result.correctAnswers,
              totalQuestions: result.totalQuestions,
            )
          : 1.0,
      'scored': result.scored,
      'durationSeconds': result.elapsedSeconds,
      'completedAt': DateTime.now().toUtc().toIso8601String(),
    };
    return id;
  }

  @override
  Future<void> saveFeeling(String sessionId, FeelingAfter feeling) async {
    sessions[sessionId]?['feelingAfter'] = feeling.name;
  }

  @override
  Future<List<TherapySessionRecord>> recentSessions(
    String patientId, {
    int days = 30,
  }) async {
    final since = DateTime.now().subtract(Duration(days: days));
    return sessions.entries
        .where((e) => e.value['patientId'] == patientId)
        .map((e) => TherapySessionRecord.fromMap(e.key, e.value))
        .where((r) => r.completedAt.isAfter(since))
        .toList()
      ..sort((a, b) => b.completedAt.compareTo(a.completedAt));
  }

  @override
  Future<Set<String>> savedActivityIds(String patientId) async => {
    ...?saved[patientId],
  };

  @override
  Future<void> setSaved(String patientId, String activityId, bool on) async {
    final set = saved.putIfAbsent(patientId, () => {});
    on ? set.add(activityId) : set.remove(activityId);
  }
}

/// Module 5 progress: one place to save results and read history.
class TherapyProgress {
  TherapyProgress._();

  static TherapyProgressStore? _store;

  /// Tests replace this with a [MemoryTherapyProgressStore].
  static set store(TherapyProgressStore? value) => _store = value;

  /// The store, or null when Firebase is not available (nothing is saved).
  static TherapyProgressStore? get store {
    if (_store != null) return _store;
    if (Firebase.apps.isEmpty) return null;
    return _store = FirestoreTherapyProgressStore();
  }

  /// The signed-in user's id, or null (also when Firebase is not set up).
  static String? signedInUid() {
    if (Firebase.apps.isEmpty) return null;
    try {
      return FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {
      return null;
    }
  }

  /// Recent sessions, or null when they cannot be read (offline, or the
  /// Firestore rules do not allow this reader).
  static Future<List<TherapySessionRecord>?> tryRecent(
    String? patientId, {
    int days = 30,
  }) async {
    final id = patientId?.trim() ?? '';
    final s = store;
    if (id.isEmpty || s == null) return null;
    try {
      return await s
          .recentSessions(id, days: days)
          .timeout(const Duration(seconds: 8));
    } catch (_) {
      return null;
    }
  }

  /// Recent sessions; empty when they cannot be read.
  static Future<List<TherapySessionRecord>> recent(
    String? patientId, {
    int days = 30,
  }) async {
    final id = patientId?.trim() ?? '';
    final s = store;
    if (id.isEmpty || s == null) return const [];
    try {
      return await s
          .recentSessions(id, days: days)
          .timeout(const Duration(seconds: 8));
    } catch (_) {
      return const [];
    }
  }

  /// Game level from the last three card games (the same thresholds as
  /// [AdaptiveTherapyService.resolveDifficulty]): new players start easy.
  static TherapyDifficulty gameDifficulty(List<TherapySessionRecord> records) {
    final scores = records
        .where((r) => r.kind == TherapyKind.game && r.scored)
        .take(3)
        .map((r) => r.score)
        .toList();
    if (scores.isEmpty) return TherapyDifficulty.easy;
    return AdaptiveTherapyService.resolveDifficulty(
      recentScores: scores,
      category: 'games',
    );
  }

  /// Kinds already done today.
  static Set<TherapyKind> doneToday(
    List<TherapySessionRecord> records, {
    DateTime? now,
  }) {
    final n = now ?? DateTime.now();
    return {
      for (final r in records)
        if (r.kind != null &&
            r.completedAt.year == n.year &&
            r.completedAt.month == n.month &&
            r.completedAt.day == n.day)
          r.kind!,
    };
  }

  /// Sessions in the last 7 days.
  static List<TherapySessionRecord> thisWeek(
    List<TherapySessionRecord> records, {
    DateTime? now,
  }) {
    final since = (now ?? DateTime.now()).subtract(const Duration(days: 7));
    return records.where((r) => r.completedAt.isAfter(since)).toList();
  }

  /// Total minutes (rounded up per session, at least 1).
  static int minutes(List<TherapySessionRecord> records) => records.fold(
    0,
    (sum, r) => sum + ((r.durationSeconds + 59) ~/ 60).clamp(1, 600),
  );
}
