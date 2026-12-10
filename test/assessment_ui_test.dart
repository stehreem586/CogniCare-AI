import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cognicare_ai/features/adaptive_therapy/data/assessment_catalog.dart';
import 'package:cognicare_ai/features/adaptive_therapy/presentation/screens/assessment_activities_screen.dart';
import 'package:cognicare_ai/features/adaptive_therapy/presentation/screens/assessment_home_screen.dart';
import 'package:cognicare_ai/features/adaptive_therapy/presentation/screens/assessment_activity_screen.dart';
import 'package:cognicare_ai/features/adaptive_therapy/data/models/therapy_models.dart';

void main() {
  testWidgets('Activities page exposes only the three selected activities', (tester) async {
    final selected = AssessmentCatalog.activities.take(3).toList();
    await tester.pumpWidget(MaterialApp(
      home: AssessmentActivitiesScreen(selectedActivities: selected, onStart: () {}),
    ));

    expect(find.text(selected[0].title), findsOneWidget);
    expect(find.text(selected[1].title), findsOneWidget);
    expect(find.text(selected[2].title), findsOneWidget);
    expect(find.text(AssessmentCatalog.activities[3].title), findsNothing);
    expect(find.text('Activity 1 of 3'), findsNothing);
  });

  testWidgets('Home dashboard does not render the seven-game catalogue', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: AssessmentHomeScreen(reports: const [], onStart: () {}, onReports: () {}),
    ));

    // The page title now comes from the check-up module's shared header.
    expect(find.text('Your cognitive dashboard'), findsNothing);
    expect(find.text('Available activities'), findsNothing);
    expect(find.text('Start check-up'), findsOneWidget);
    expect(find.text('How it works'), findsOneWidget);
  });

  for (final activity in AssessmentCatalog.activities) {
    testWidgets('${activity.title} fits a small phone and its button can be tapped', (tester) async {
      tester.view.physicalSize = const Size(360, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      AssessmentActivityScore? finished;
      await tester.pumpWidget(MaterialApp(
        home: AssessmentActivityScreen(
          definition: activity,
          activityNumber: 2,
          totalActivities: 3,
          onComplete: (score) => finished = score,
        ),
      ));
      await tester.pump(const Duration(seconds: 6)); // study timers
      await tester.pump();
      expect(tester.takeException(), isNull);

      if (activity.kind == AssessmentActivityKind.cardMatching) return;
      // Delayed recall moves on by itself when its timer ends.
      if (find.text('Begin questions').evaluate().isNotEmpty) {
        await tester.tap(find.text('Begin questions'));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);

      // Answer every question with its first option; the button is always on screen.
      for (var q = 0; q < 20 && finished == null; q++) {
        final options = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_AnswerButton');
        if (options.evaluate().isEmpty) {
          // Number sequences: a new sequence to study before each question.
          await tester.tap(find.text('Begin questions'));
          await tester.pumpAndSettle();
          continue;
        }
        await tester.ensureVisible(options.first); // scroll, like a user
        await tester.pumpAndSettle();
        await tester.tap(options.first);
        await tester.pump();
        final next = find.text('Next question').evaluate().isNotEmpty
            ? find.text('Next question')
            : find.text('Finish activity');
        await tester.tap(next);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      expect(finished, isNotNull);
    });
  }
}
