import 'dart:async';

import 'package:cognicare_ai/features/emotion_analysis/data/models/emotion_models.dart';
import 'package:cognicare_ai/features/emotion_analysis/data/repositories/emotion_repository.dart';
import 'package:cognicare_ai/features/emotion_analysis/presentation/screens/emotion_check_in_screen.dart';
import 'package:cognicare_ai/features/emotion_analysis/presentation/screens/emotion_history_screen.dart';
import 'package:cognicare_ai/features/emotion_analysis/services/emotion_analysis_service.dart';
import 'package:cognicare_ai/features/emotion_analysis/services/emotion_api_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _MemoryRepository implements EmotionRepository {
  final saved = <EmotionLogEntry>[];

  @override
  Future<String> saveEntry(EmotionLogEntry entry) async {
    saved.add(entry);
    return 'id${saved.length}';
  }

  @override
  Stream<List<EmotionLogEntry>> watchHistory(String patientId, {int days = 60}) =>
      Stream.value(saved);

  @override
  Future<void> deleteEntry(String patientId, String entryId) async {}
}

EmotionAnalysisService _offlineService() => EmotionAnalysisService(
  apiClient: EmotionApiClient(
    client: MockClient((_) async => throw http.ClientException('offline')),
    baseUrl: 'http://test',
  ),
);

void main() {
  testWidgets('patient check-in analyses words and saves the result', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    final repository = _MemoryRepository();
    await tester.pumpWidget(
      MaterialApp(
        home: EmotionCheckInScreen(
          patientId: 'patient-1',
          analysisService: _offlineService(),
          repository: repository,
        ),
      ),
    );

    expect(find.text('Say it in words'), findsOneWidget);
    expect(find.text('Show your face'), findsOneWidget);
    expect(find.text('Speak to me'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('emotion-text-field')),
      'Where am I? I do not know where my room is.',
    );
    await tester.tap(find.byKey(const ValueKey('emotion-analyze-button')));
    await tester.pumpAndSettle();

    final heading = tester.widget<Text>(
      find.byKey(const ValueKey('emotion-result-heading')),
    );
    expect(heading.data, contains('confused'));
    await tester.scrollUntilVisible(
      find.text('Saved to your mood diary'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Saved to your mood diary'), findsOneWidget);
    expect(repository.saved.single.state, EmotionState.confused);
    expect(repository.saved.single.patientId, 'patient-1');
  });

  testWidgets('check-in asks for input when nothing was given', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: EmotionCheckInScreen(
          patientId: 'patient-1',
          analysisService: _offlineService(),
          repository: _MemoryRepository(),
        ),
      ),
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('emotion-analyze-button')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey('emotion-analyze-button')));
    await tester.pump();
    expect(
      find.text('Please write a few words, show your face to the camera or record your voice.'),
      findsOneWidget,
    );
  });

  testWidgets('history shows well-being, insights and check-ins', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    final now = DateTime(2026, 12, 8, 12);
    EmotionLogEntry entry(EmotionState s, int daysAgo, int hour) =>
        EmotionLogEntry(
          id: '$daysAgo-$hour',
          patientId: 'p1',
          state: s,
          confidence: 0.8,
          distribution: {s: 1},
          modalities: const {},
          source: AnalysisSource.server,
          createdAt: DateTime(now.year, now.month, now.day - daysAgo, hour),
          textExcerpt: daysAgo == 0 ? 'Lovely visit from my son' : null,
        );

    await tester.pumpWidget(
      MaterialApp(
        home: EmotionHistoryScreen(
          patientId: 'p1',
          patientName: 'Amina',
          now: now,
          historyStream: Stream.value([
            entry(EmotionState.happy, 0, 10),
            entry(EmotionState.anxious, 1, 18),
            entry(EmotionState.anxious, 2, 19),
            entry(EmotionState.confused, 3, 17),
          ]),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text("Amina's Mood History"), findsOneWidget);
    expect(find.byKey(const ValueKey('emotion-wellbeing-score')), findsOneWidget);
    expect(find.text('Evening restlessness'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Check-ins (4)'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Check-ins (4)'), findsOneWidget);
  });
}
