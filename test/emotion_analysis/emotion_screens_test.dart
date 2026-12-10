import 'dart:async';
import 'dart:typed_data';

import 'package:cognicare_ai/features/emotion_analysis/data/models/emotion_models.dart';
import 'package:cognicare_ai/features/emotion_analysis/data/repositories/emotion_repository.dart';
import 'package:cognicare_ai/features/emotion_analysis/presentation/screens/emotion_check_in_screen.dart';
import 'package:cognicare_ai/features/emotion_analysis/presentation/screens/emotion_history_screen.dart';
import 'package:cognicare_ai/features/emotion_analysis/services/emotion_analysis_service.dart';
import 'package:cognicare_ai/features/emotion_analysis/services/emotion_api_client.dart';
import 'package:cognicare_ai/features/emotion_analysis/services/live_face_controller.dart';
import 'package:firebase_core/firebase_core.dart';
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

class _FailingRepository extends _MemoryRepository {
  bool fail = true;

  @override
  Future<String> saveEntry(EmotionLogEntry entry) async {
    if (fail) {
      throw FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied');
    }
    return super.saveEntry(entry);
  }
}

/// A camera reading whose readiness the test controls.
class _FakeLiveFace extends LiveFaceController {
  _FakeLiveFace() : super(apiClient: EmotionApiClient(baseUrl: 'http://test'));

  int frames = 0;

  @override
  int get goodFrames => frames;

  @override
  bool get isReady => frames >= framesNeeded;

  @override
  List<Uint8List> bestFrames() => [];

  @override
  Future<void> start(FaceFrameSource source) async {}

  @override
  void stop() {}

  @override
  void reset() => frames = 0;

  void becomeReady() {
    frames = framesNeeded;
    notifyListeners();
  }
}

Future<void> _tapVisible(WidgetTester tester, Key key) async {
  await tester.scrollUntilVisible(
    find.byKey(key),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.tap(find.byKey(key));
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

    expect(find.text("Amina's mood history"), findsOneWidget);
    expect(find.byKey(const ValueKey('emotion-wellbeing-score')), findsOneWidget);
    expect(find.text('Evening restlessness'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Check-ins (4)'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Check-ins (4)'), findsOneWidget);
  });

  testWidgets('camera closes and the mood is recorded once the face is read', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    final live = _FakeLiveFace();
    final repository = _MemoryRepository();
    await tester.pumpWidget(
      MaterialApp(
        home: EmotionCheckInScreen(
          patientId: 'patient-1',
          analysisService: _offlineService(),
          repository: repository,
          liveFaceController: live,
          useLiveCamera: true,
        ),
      ),
    );
    await tester.enterText(
      find.byKey(const ValueKey('emotion-text-field')),
      'I feel happy and relaxed today.',
    );
    await _tapVisible(tester, const ValueKey('emotion-camera-button'));
    await tester.pump();
    expect(find.byKey(const ValueKey('emotion-camera-stop')), findsOneWidget);

    live.becomeReady();
    await tester.pumpAndSettle();

    // No button pressed: the camera closed and the check-in was saved.
    expect(find.byKey(const ValueKey('emotion-camera-stop')), findsNothing);
    expect(repository.saved, hasLength(1));
  });

  testWidgets('camera closes by itself after the time limit', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: EmotionCheckInScreen(
          patientId: 'patient-1',
          analysisService: _offlineService(),
          repository: _MemoryRepository(),
          liveFaceController: _FakeLiveFace(),
          useLiveCamera: true,
        ),
      ),
    );
    await _tapVisible(tester, const ValueKey('emotion-camera-button'));
    await tester.pump();
    expect(find.byKey(const ValueKey('emotion-camera-stop')), findsOneWidget);

    await tester.pump(EmotionCheckInScreen.maxCameraTime);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('emotion-camera-stop')), findsNothing);
    expect(find.textContaining('closed the camera'), findsOneWidget);
  });

  testWidgets('a refused save says why and can be retried', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    final repository = _FailingRepository();
    await tester.pumpWidget(
      MaterialApp(
        home: EmotionCheckInScreen(
          patientId: 'patient-1',
          analysisService: _offlineService(),
          repository: repository,
        ),
      ),
    );
    await tester.enterText(
      find.byKey(const ValueKey('emotion-text-field')),
      'I feel calm.',
    );
    await _tapVisible(tester, const ValueKey('emotion-analyze-button'));
    await tester.pumpAndSettle();

    final retry = find.byKey(const ValueKey('emotion-save-retry'));
    await tester.scrollUntilVisible(
      retry,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('security rules'), findsOneWidget);

    repository.fail = false;
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(find.text('Saved to your mood diary'), findsOneWidget);
    expect(repository.saved, hasLength(1));
  });
}
