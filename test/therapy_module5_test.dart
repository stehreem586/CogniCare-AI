// Module 5: adaptive therapy. Results are saved, the game level follows
// recent scores, suggestions use mood, check-up and today's activities,
// and every activity type opens its own exercise.
import 'package:cognicare_ai/features/adaptive_therapy/data/mock_therapy_data.dart';
import 'package:cognicare_ai/features/adaptive_therapy/data/therapy_progress.dart';
import 'package:cognicare_ai/features/adaptive_therapy/data/therapy_recommender.dart';
import 'package:cognicare_ai/features/adaptive_therapy/presentation/screens/activity_complete_screen.dart';
import 'package:cognicare_ai/features/adaptive_therapy/presentation/screens/activity_detail_screen.dart';
import 'package:cognicare_ai/features/adaptive_therapy/presentation/screens/caregiver_therapy_dashboard_screen.dart';
import 'package:cognicare_ai/features/adaptive_therapy/presentation/screens/cognitive_game_screen.dart';
import 'package:cognicare_ai/features/adaptive_therapy/presentation/screens/daily_routine_screen.dart';
import 'package:cognicare_ai/features/adaptive_therapy/presentation/screens/mindfulness_exercise_screen.dart';
import 'package:cognicare_ai/features/adaptive_therapy/presentation/screens/recommendation_home_screen.dart';
import 'package:cognicare_ai/features/emotion_analysis/data/models/emotion_models.dart';
import 'package:cognicare_ai/features/profile/data/models/user_profile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

TherapySessionRecord _game(double score, {int daysAgo = 0}) =>
    TherapySessionRecord(
      id: 'g$score$daysAgo',
      activityId: 'card-matching',
      title: 'Card Matching',
      category: 'Games',
      difficulty: TherapyDifficulty.easy,
      score: score,
      scored: true,
      durationSeconds: 120,
      completedAt: DateTime.now().subtract(Duration(days: daysAgo)),
    );

TherapyActivityResult _result({
  String category = 'Games',
  int correct = 3,
  int total = 3,
  bool scored = true,
  String title = 'Card Matching',
}) => TherapyActivityResult(
  activityId: 'x',
  activityTitle: title,
  category: category,
  correctAnswers: correct,
  totalQuestions: total,
  elapsedSeconds: 125,
  difficulty: TherapyDifficulty.easy,
  scored: scored,
);

void main() {
  late MemoryTherapyProgressStore store;

  setUp(() => TherapyProgress.store = store = MemoryTherapyProgressStore());
  tearDown(() => TherapyProgress.store = null);

  group('adaptive game level', () {
    test('new players start easy', () {
      expect(TherapyProgress.gameDifficulty([]), TherapyDifficulty.easy);
    });

    test('follows the last three game scores', () {
      expect(
        TherapyProgress.gameDifficulty([_game(.9), _game(.85), _game(.8)]),
        TherapyDifficulty.hard,
      );
      expect(
        TherapyProgress.gameDifficulty([_game(.6), _game(.6)]),
        TherapyDifficulty.medium,
      );
      expect(
        TherapyProgress.gameDifficulty([_game(.3), _game(.8), _game(.8)]),
        TherapyDifficulty.medium,
      );
      // Only the newest three count.
      expect(
        TherapyProgress.gameDifficulty([
          _game(.2),
          _game(.3),
          _game(.4),
          _game(1),
        ]),
        TherapyDifficulty.easy,
      );
    });

    testWidgets('board size follows the level', (tester) async {
      Future<void> pump(TherapyDifficulty d) => tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: CognitiveGameScreen(onComplete: (_) {}, difficulty: d),
        ),
      );
      await pump(TherapyDifficulty.easy);
      expect(find.textContaining('Easy level'), findsOneWidget);
      expect(find.textContaining('of 3'), findsOneWidget);
      await pump(TherapyDifficulty.hard);
      expect(find.textContaining('Hard level'), findsOneWidget);
      expect(find.textContaining('of 6'), findsOneWidget);
    });
  });

  group('recommendation', () {
    test('mood comes first, unchanged', () {
      final r = TherapyRecommender.decide(
        mood: EmotionState.anxious,
        checkupScore: 90,
      );
      expect(r.activity.id, MockTherapyCatalog.breathing.id);
    });

    test('without a mood, the check-up score decides', () {
      final low = TherapyRecommender.decide(checkupScore: 35);
      expect(low.route, TherapyRouteNames.memoryExercise);
      expect(low.reason, contains('35 / 100'));
      final good = TherapyRecommender.decide(checkupScore: 80);
      expect(good.route, TherapyRouteNames.cognitiveGame);
    });

    test('with neither, a gentle relaxation start', () {
      expect(
        TherapyRecommender.decide().activity.id,
        MockTherapyCatalog.breathing.id,
      );
    });

    test('something already done today is swapped for the same aim', () {
      final r = TherapyRecommender.decide(
        mood: EmotionState.anxious,
        doneToday: {TherapyKind.relaxation},
      );
      expect(r.activity.id, MockTherapyCatalog.mindfulness.id);
      expect(r.reason, contains('already done today'));
      final g = TherapyRecommender.decide(
        mood: EmotionState.calm,
        doneToday: {TherapyKind.game},
      );
      expect(g.route, TherapyRouteNames.memoryExercise);
    });

    test('done today counts only today', () {
      final kinds = TherapyProgress.doneToday([
        _game(1, daysAgo: 1),
        TherapySessionRecord(
          id: 'r',
          activityId: 'breathing',
          title: 'Deep Breathing Exercise',
          category: 'Relaxation',
          difficulty: TherapyDifficulty.easy,
          score: 1,
          scored: false,
          durationSeconds: 60,
          completedAt: DateTime.now(),
        ),
      ]);
      expect(kinds, {TherapyKind.relaxation});
    });
  });

  group('catalogue', () {
    test('each activity type opens its own exercise', () {
      final ids = {
        for (final t in MockTherapyCatalog.types)
          if (t.routeName == TherapyRouteNames.activityDetail) t.activityId,
      };
      expect(ids, {'breathing', 'grounding', 'daily-routine'});
      expect(
        TherapyRouteNames.runnerFor(MockTherapyCatalog.byId('grounding')!),
        TherapyRouteNames.mindfulness,
      );
      expect(
        TherapyRouteNames.runnerFor(MockTherapyCatalog.byId('daily-routine')!),
        TherapyRouteNames.routine,
      );
      expect(
        TherapyRouteNames.runnerFor(MockTherapyCatalog.breathing),
        TherapyRouteNames.relaxation,
      );
    });
  });

  group('saving progress', () {
    test('a result is saved with its score and feeling', () async {
      final id = await store.saveResult('p1', _result(correct: 2, total: 4));
      await store.saveFeeling(id, FeelingAfter.better);
      final list = await store.recentSessions('p1');
      expect(list, hasLength(1));
      expect(list.single.percentage, 50);
      expect(list.single.kind, TherapyKind.game);
      expect(list.single.feelingAfter, FeelingAfter.better);
      expect(await store.recentSessions('other'), isEmpty);
    });

    testWidgets('completion saves the result and the feeling', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ActivityCompleteScreen(
            patientId: 'p1',
            result: _result(
              category: 'Routine',
              correct: 4,
              total: 6,
              title: 'My Daily Routine',
            ),
            onViewNext: () {},
            onBackHome: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('4 of 6 habits done'), findsOneWidget);
      expect(find.text('Saved to your progress.'), findsOneWidget);
      await tester.tap(find.text('Better'));
      await tester.pumpAndSettle();
      final saved = (await store.recentSessions('p1')).single;
      expect(saved.feelingAfter, FeelingAfter.better);
      expect(saved.percentage, 67);
      // Next suggestion after the routine: a memory game.
      await tester.scrollUntilVisible(
        find.text(MockTherapyCatalog.cognitiveGame.title),
        200,
      );
      expect(find.text(MockTherapyCatalog.cognitiveGame.title), findsOneWidget);
    });

    testWidgets('breathing shows time spent, not a score', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ActivityCompleteScreen(
            patientId: 'p1',
            result: _result(
              category: 'Relaxation',
              correct: 0,
              total: 0,
              scored: false,
              title: 'Deep Breathing Exercise',
            ),
            onViewNext: () {},
            onBackHome: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Time spent'), findsOneWidget);
      expect(find.text('2 minutes of calm'), findsOneWidget);
      expect(find.text('Session score'), findsNothing);
    });

    testWidgets('Save for Later is stored for the patient', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ActivityDetailScreen(
            patientId: 'p1',
            activity: MockTherapyCatalog.mindfulness,
            onStart: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save for Later'));
      await tester.pumpAndSettle();
      expect(await store.savedActivityIds('p1'), {'grounding'});
      expect(find.textContaining('Saved'), findsWidgets);
    });
  });

  group('new activities', () {
    testWidgets('grounding walks through five steps', (tester) async {
      TherapyActivityResult? result;
      await tester.pumpWidget(
        MaterialApp(
          home: MindfulnessExerciseScreen(onComplete: (r) => result = r),
        ),
      );
      for (var i = 0; i < 4; i++) {
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
      }
      expect(find.text('Step 5 of 5'), findsOneWidget);
      await tester.tap(find.text('Finish'));
      expect(result?.category, 'Mindfulness');
      expect(result?.scored, isFalse);
    });

    testWidgets('routine counts the ticked habits', (tester) async {
      TherapyActivityResult? result;
      await tester.pumpWidget(
        MaterialApp(home: DailyRoutineScreen(onComplete: (r) => result = r)),
      );
      await tester.tap(find.text('Drank enough water'));
      await tester.tap(find.text('Went for a short walk'));
      await tester.pump();
      await tester.tap(find.text('Done (2 of 6)'));
      expect(result?.correctAnswers, 2);
      expect(result?.totalQuestions, 6);
      expect(result?.category, 'Routine');
    });
  });

  group('progress views', () {
    testWidgets('therapy home shows the week and saved activities', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RecommendationHomeScreen(
              onOpenTypes: () {},
              onStartRecommended: () {},
              onOpenWellness: () {},
              onOpenCognitive: () {},
              onOpenMemory: () {},
              sessions: [_game(.75), _game(1, daysAgo: 10)],
              savedActivities: const [MockTherapyCatalog.routine],
            ),
          ),
        ),
      );
      await tester.scrollUntilVisible(find.text('My week'), 200);
      expect(find.text('Saved for later'), findsOneWidget);
      expect(find.text('My Daily Routine'), findsOneWidget);
      // Only the session from this week counts.
      expect(find.text('activity'), findsOneWidget);
      expect(find.textContaining('75%'), findsOneWidget);
    });

    testWidgets('caregiver sees the activities when they can be read', (
      tester,
    ) async {
      const patient = UserProfile(
        uid: 'p1',
        role: 'patient',
        name: 'Amina Khan',
        email: 'amina@example.com',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: CaregiverTherapyDashboardScreen(
            patient: patient,
            caregiverName: 'Sara',
            latestMood: Future.value(null),
            sessions: Future.value([_game(.5)]),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Activities in the last 7 days'), findsOneWidget);
      expect(find.text('Card Matching'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: CaregiverTherapyDashboardScreen(
            key: UniqueKey(),
            patient: patient,
            caregiverName: 'Sara',
            latestMood: Future.value(null),
            sessions: Future.value(null),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Activities in the last 7 days'), findsNothing);
    });
  });
}
