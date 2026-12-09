import 'dart:convert';

import 'package:cognicare_ai/features/emotion_analysis/data/models/emotion_models.dart';
import 'package:cognicare_ai/features/emotion_analysis/services/emotion_analysis_service.dart';
import 'package:cognicare_ai/features/emotion_analysis/services/emotion_api_client.dart';
import 'package:cognicare_ai/features/emotion_analysis/services/emotion_fusion.dart';
import 'package:cognicare_ai/features/emotion_analysis/services/emotion_trend_service.dart';
import 'package:cognicare_ai/features/emotion_analysis/services/text_emotion_analyzer.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

ModalityEmotion _m(
  EmotionModality modality,
  Map<EmotionState, double> dist, {
  double quality = 1,
}) => ModalityEmotion(
  modality: modality,
  available: true,
  distribution: normalizeDistribution(dist),
  quality: quality,
);

EmotionLogEntry _entry(EmotionState state, DateTime at, {double c = 0.8}) =>
    EmotionLogEntry(
      id: '${at.microsecondsSinceEpoch}',
      patientId: 'p1',
      state: state,
      confidence: c,
      distribution: {state: 1},
      modalities: const {},
      source: AnalysisSource.server,
      createdAt: at,
    );

void main() {
  group('TextEmotionAnalyzer (on-device fallback)', () {
    const analyzer = TextEmotionAnalyzer();

    final cases = <String, EmotionState>{
      'I am so happy my daughter visited today': EmotionState.happy,
      'We laughed a lot, it was wonderful': EmotionState.happy,
      'I feel calm and relaxed this morning': EmotionState.calm,
      "I'm fine, just resting": EmotionState.calm,
      'I feel lonely and I miss my husband': EmotionState.sad,
      'I have been crying all day': EmotionState.sad,
      'I am angry, stop taking my things!': EmotionState.angry,
      'I am so frustrated and annoyed': EmotionState.angry,
      'I am scared and worried about tonight': EmotionState.anxious,
      'I feel nervous and restless': EmotionState.anxious,
      'Where am I? Who are you?': EmotionState.confused,
      "I can't remember what day it is, I'm confused": EmotionState.confused,
      'I am not happy today': EmotionState.sad,
      'I am not worried any more': EmotionState.calm,
      'I was happy this morning but now I feel very scared':
          EmotionState.anxious,
    };

    cases.forEach((text, expected) {
      test('"$text" -> ${expected.name}', () {
        final result = analyzer.analyze(text);
        expect(result.available, isTrue);
        expect(result.state, expected);
      });
    });

    test('empty text is unavailable', () {
      final result = analyzer.analyze('   ');
      expect(result.available, isFalse);
      expect(result.reason, isNotNull);
    });

    test('text without feeling words is low-confidence calm', () {
      final result = analyzer.analyze('The kettle is in the kitchen');
      expect(result.state, EmotionState.calm);
      expect(result.quality, lessThan(0.5));
    });
  });

  group('EmotionFusion', () {
    test('agreeing modalities give a confident result', () {
      final result = EmotionFusion.fuse({
        EmotionModality.text: _m(EmotionModality.text, {
          EmotionState.happy: 0.8,
          EmotionState.calm: 0.2,
        }),
        EmotionModality.face: _m(EmotionModality.face, {
          EmotionState.happy: 0.7,
          EmotionState.calm: 0.3,
        }),
      })!;
      expect(result.state, EmotionState.happy);
      expect(result.agreement, 1.0);
      expect(result.confidence, greaterThan(0.6));
    });

    test('a confident modality outweighs an uncertain one', () {
      final result = EmotionFusion.fuse({
        EmotionModality.text: _m(EmotionModality.text, {
          EmotionState.sad: 0.9,
          EmotionState.calm: 0.1,
        }),
        EmotionModality.face: _m(EmotionModality.face, {
          EmotionState.calm: 0.3,
          EmotionState.happy: 0.25,
          EmotionState.sad: 0.2,
          EmotionState.anxious: 0.25,
        }),
      })!;
      expect(result.state, EmotionState.sad);
      expect(result.agreement, 0.5);
    });

    test('voice cannot outvote text on states it cannot observe', () {
      final result = EmotionFusion.fuse({
        EmotionModality.text: _m(EmotionModality.text, {
          EmotionState.confused: 0.8,
          EmotionState.calm: 0.2,
        }),
        EmotionModality.voice: _m(EmotionModality.voice, {
          EmotionState.calm: 0.9,
          EmotionState.sad: 0.1,
        }),
      })!;
      expect(result.state, EmotionState.confused);
    });

    test('low-quality input counts for less', () {
      final good = _m(EmotionModality.face, {EmotionState.happy: 1});
      final dark = _m(EmotionModality.face, {EmotionState.happy: 1}, quality: 0.3);
      expect(EmotionFusion.weightOf(dark), lessThan(EmotionFusion.weightOf(good)));
    });

    test('returns null when nothing is usable', () {
      expect(
        EmotionFusion.fuse({
          EmotionModality.face: ModalityEmotion.unavailable(
            EmotionModality.face,
            'No face',
          ),
        }),
        isNull,
      );
    });
  });

  group('Models', () {
    test('parses a service response', () {
      final result = EmotionAnalysisResult.fromApi({
        'modelVersion': 'm2',
        'transcript': 'I feel good',
        'result': {
          'available': true,
          'state': 'happy',
          'confidence': 0.82,
          'agreement': 1.0,
          'distribution': {'happy': 0.8, 'calm': 0.2},
        },
        'modalities': {
          'face': {
            'available': true,
            'distribution': {'happy': 0.9, 'calm': 0.1},
            'quality': 0.9,
            'details': {
              'notes': ['The photo is dark.'],
            },
          },
          'voice': {'available': false, 'reason': 'Silent'},
        },
      });
      expect(result.state, EmotionState.happy);
      expect(result.confidence, 0.82);
      expect(result.modalities[EmotionModality.face]!.state, EmotionState.happy);
      expect(result.modalities[EmotionModality.face]!.notes, isNotEmpty);
      expect(result.modalities[EmotionModality.voice]!.available, isFalse);
      expect(result.transcript, 'I feel good');
    });

    test('unavailable service result throws', () {
      expect(
        () => EmotionAnalysisResult.fromApi({
          'result': {'available': false, 'reason': 'No usable input.'},
        }),
        throwsFormatException,
      );
    });

    test('log entry round-trips through a map', () {
      final result = EmotionFusion.fuse({
        EmotionModality.text: _m(EmotionModality.text, {
          EmotionState.anxious: 0.7,
          EmotionState.calm: 0.3,
        }),
      })!;
      final entry = EmotionLogEntry.fromResult(
        patientId: 'p1',
        result: result,
        text: 'x' * 400,
        createdAt: DateTime(2026, 12, 1, 18),
      );
      expect(entry.textExcerpt!.length, EmotionLogEntry.maxExcerptLength + 1);
      final map = entry.toMap(serverTimestamp: false);
      expect(map['state'], 'anxious');
      expect(map['modalitiesUsed'], ['text']);
      final back = EmotionLogEntry.fromMap('id1', map);
      expect(back.state, EmotionState.anxious);
      expect(back.createdAt, DateTime(2026, 12, 1, 18));
      expect(back.source, AnalysisSource.onDevice);
      expect(back.modalities[EmotionModality.text]!.state, EmotionState.anxious);
    });
  });

  group('EmotionTrendService', () {
    const service = EmotionTrendService();
    final now = DateTime(2026, 12, 8, 12);

    test('summarises counts, dominant mood and well-being', () {
      final entries = [
        _entry(EmotionState.happy, now.subtract(const Duration(days: 1))),
        _entry(EmotionState.happy, now.subtract(const Duration(days: 2))),
        _entry(EmotionState.calm, now.subtract(const Duration(days: 3))),
      ];
      final summary = service.summarize(entries, days: 7, now: now);
      expect(summary.total, 3);
      expect(summary.dominant, EmotionState.happy);
      expect(summary.daily, hasLength(3));
      expect(summary.wellbeing, greaterThan(70));
      expect(summary.insights.single.title, 'Stable mood');
    });

    test('flags frequent distress and a sad streak', () {
      final entries = [
        for (var i = 0; i < 4; i++)
          _entry(EmotionState.sad, now.subtract(Duration(hours: i * 5))),
      ];
      final titles = service
          .summarize(entries, now: now)
          .insights
          .map((i) => i.title);
      expect(titles, containsAll(['Frequent distress', 'Low mood in a row']));
    });

    test('detects evening restlessness (sundowning pattern)', () {
      final entries = [
        for (var d = 1; d <= 4; d++)
          _entry(
            EmotionState.anxious,
            DateTime(now.year, now.month, now.day - d, 18),
          ),
        _entry(EmotionState.happy, DateTime(now.year, now.month, now.day, 9)),
      ];
      final titles = service
          .summarize(entries, now: now)
          .insights
          .map((i) => i.title);
      expect(titles, contains('Evening restlessness'));
    });

    test('detects a decline against the previous period', () {
      final entries = [
        for (var d = 8; d <= 12; d++)
          _entry(EmotionState.happy, now.subtract(Duration(days: d))),
        _entry(EmotionState.calm, now.subtract(const Duration(days: 1))),
        _entry(EmotionState.sad, now.subtract(const Duration(days: 2))),
      ];
      final summary = service.summarize(entries, days: 7, now: now);
      expect(summary.insights.map((i) => i.title), contains('Mood is declining'));
    });

    test('notes when there are no recent check-ins', () {
      final entries = [
        _entry(EmotionState.calm, now.subtract(const Duration(days: 5))),
      ];
      final titles = service
          .summarize(entries, now: now)
          .insights
          .map((i) => i.title);
      expect(titles, contains('No recent check-ins'));
    });
  });

  group('EmotionAnalysisService', () {
    final serverBody = jsonEncode({
      'modelVersion': 'm2-test',
      'result': {
        'available': true,
        'state': 'calm',
        'confidence': 0.7,
        'agreement': 1,
        'distribution': {'calm': 0.7, 'happy': 0.3},
      },
      'modalities': {
        'text': {
          'available': true,
          'distribution': {'calm': 0.7, 'happy': 0.3},
        },
      },
    });

    test('uses the emotion service when it is reachable', () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/analyze/multimodal');
        return http.Response(serverBody, 200);
      });
      final service = EmotionAnalysisService(
        apiClient: EmotionApiClient(client: client, baseUrl: 'http://test'),
      );
      final result = await service.analyze(
        const EmotionCheckInInput(text: 'I am fine'),
      );
      expect(result.source, AnalysisSource.server);
      expect(result.state, EmotionState.calm);
    });

    test('falls back to on-device analysis when offline', () async {
      final client = MockClient(
        (_) async => throw http.ClientException('offline'),
      );
      final service = EmotionAnalysisService(
        apiClient: EmotionApiClient(client: client, baseUrl: 'http://test'),
      );
      final result = await service.analyze(
        EmotionCheckInInput(
          text: 'I feel scared and worried',
          faceFrames: [Uint8List.fromList([1, 2, 3])],
        ),
      );
      expect(result.source, AnalysisSource.onDevice);
      expect(result.state, EmotionState.anxious);
      expect(result.modalities[EmotionModality.face]!.available, isFalse);
    });

    test('offline with only a photo explains what to do', () async {
      final client = MockClient(
        (_) async => throw http.ClientException('offline'),
      );
      final service = EmotionAnalysisService(
        apiClient: EmotionApiClient(client: client, baseUrl: 'http://test'),
      );
      expect(
        () => service.analyze(
          EmotionCheckInInput(faceFrames: [Uint8List.fromList([1, 2, 3])]),
        ),
        throwsA(isA<EmotionAnalysisException>()),
      );
    });

    test('shows the service message for bad input (4xx)', () async {
      final client = MockClient(
        (_) async => http.Response(jsonEncode({'detail': 'File is too large.'}), 413),
      );
      final service = EmotionAnalysisService(
        apiClient: EmotionApiClient(client: client, baseUrl: 'http://test'),
      );
      expect(
        () => service.analyze(const EmotionCheckInInput(text: 'hello')),
        throwsA(
          isA<EmotionAnalysisException>().having(
            (e) => e.message,
            'message',
            'File is too large.',
          ),
        ),
      );
    });

    test('rejects an empty check-in', () {
      final service = EmotionAnalysisService(
        apiClient: EmotionApiClient(
          client: MockClient((_) async => http.Response('', 500)),
          baseUrl: 'http://test',
        ),
      );
      expect(
        () => service.analyze(const EmotionCheckInInput()),
        throwsA(isA<EmotionAnalysisException>()),
      );
    });
  });
}
