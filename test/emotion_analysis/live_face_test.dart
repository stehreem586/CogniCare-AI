import 'dart:convert';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:cognicare_ai/features/emotion_analysis/data/models/emotion_models.dart';
import 'package:cognicare_ai/features/emotion_analysis/data/repositories/emotion_repository.dart';
import 'package:cognicare_ai/features/emotion_analysis/presentation/screens/emotion_check_in_screen.dart';
import 'package:cognicare_ai/features/emotion_analysis/services/camera_frame_encoder.dart';
import 'package:cognicare_ai/features/emotion_analysis/services/emotion_analysis_service.dart';
import 'package:cognicare_ai/features/emotion_analysis/services/emotion_api_client.dart';
import 'package:cognicare_ai/features/emotion_analysis/services/live_face_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;

LiveFaceReading face(Map<EmotionState, double> d, {double quality = 1}) =>
    LiveFaceReading(
      faceFound: true,
      distribution: normalizeDistribution(d),
      quality: quality,
      faceBox: const Rect.fromLTWH(0.3, 0.2, 0.4, 0.5),
    );

const noFace = LiveFaceReading(faceFound: false, reason: 'No face was found.');

Uint8List bytes(int id) => Uint8List.fromList([id]);

class _MemoryRepository implements EmotionRepository {
  final saved = <EmotionLogEntry>[];
  @override
  Future<String> saveEntry(EmotionLogEntry entry) async {
    saved.add(entry);
    return 'id';
  }

  @override
  Stream<List<EmotionLogEntry>> watchHistory(String patientId, {int days = 60}) =>
      Stream.value(saved);

  @override
  Future<void> deleteEntry(String patientId, String entryId) async {}
}

class _ListSource extends FaceFrameSource {
  _ListSource(this.frames);
  final List<Uint8List> frames;
  var corrected = 0;
  @override
  Future<Uint8List?> nextFrame() async =>
      frames.isEmpty ? null : frames.removeAt(0);
  @override
  void correctRotation(int degrees) => corrected += degrees;
}

void main() {
  group('LiveFaceController', () {
    test('smooths readings so one odd frame does not flip the result', () {
      final c = LiveFaceController(apiClient: EmotionApiClient(baseUrl: 'http://x'));
      for (var i = 0; i < 4; i++) {
        c.accept(bytes(i), face({EmotionState.happy: 0.9, EmotionState.calm: 0.1}));
      }
      c.accept(bytes(9), face({EmotionState.sad: 0.95, EmotionState.calm: 0.05}));
      expect(c.state, EmotionState.happy);
      expect(c.status, LiveFaceStatus.reading);
    });

    test('a single missed frame keeps the reading; repeated misses ask for the face', () {
      final c = LiveFaceController(apiClient: EmotionApiClient(baseUrl: 'http://x'));
      c.accept(bytes(1), face({EmotionState.calm: 1}));
      c.accept(bytes(2), noFace);
      expect(c.status, LiveFaceStatus.reading);
      c.accept(bytes(3), noFace);
      expect(c.status, LiveFaceStatus.noFace);
      expect(c.message, 'No face was found.');
      expect(c.state, EmotionState.calm);
    });

    test('keeps the clearest recent frames for the check-in', () {
      var now = DateTime(2026, 12, 9, 10);
      final c = LiveFaceController(
        apiClient: EmotionApiClient(baseUrl: 'http://x'),
        framesForCheckIn: 2,
        clock: () => now,
      );
      c.accept(bytes(1), face({EmotionState.happy: 1}, quality: 0.3));
      c.accept(bytes(2), face({EmotionState.happy: 1}, quality: 0.9));
      c.accept(bytes(3), face({EmotionState.happy: 1}, quality: 0.6));
      c.accept(bytes(4), noFace);
      expect(c.goodFrames, 3);
      expect(c.isReady, isTrue);
      expect(c.bestFrames().map((f) => f.first), [2, 3]);

      // Frames older than the window are dropped.
      now = now.add(const Duration(seconds: 30));
      expect(c.goodFrames, 0);
      expect(c.bestFrames(), isEmpty);
    });

    test('runs the loop against the service and fixes rotation', () async {
      var calls = 0;
      final client = MockClient((request) async {
        calls++;
        expect(request.url.path, '/analyze/face/live');
        return http.Response(
          jsonEncode({
            'face': {
              'available': true,
              'distribution': {'happy': 0.8, 'calm': 0.2},
              'quality': 0.9,
              'details': {
                'faceBox': [0.2, 0.2, 0.5, 0.5],
                'rotation': calls == 1 ? 90 : 0,
                'notes': <String>[],
              },
            },
          }),
          200,
        );
      });
      final c = LiveFaceController(
        apiClient: EmotionApiClient(client: client, baseUrl: 'http://x'),
        minInterval: Duration.zero,
      );
      final source = _ListSource([bytes(1), bytes(2), bytes(3)]);
      final run = c.start(source);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      c.stop();
      await run;
      expect(calls, 3);
      expect(source.corrected, 90);
      expect(c.state, EmotionState.happy);
      expect(c.goodFrames, 3);
      expect(c.status, LiveFaceStatus.idle);
    });

    test('reports when the service cannot be reached', () async {
      final c = LiveFaceController(
        apiClient: EmotionApiClient(
          client: MockClient((_) async => throw http.ClientException('offline')),
          baseUrl: 'http://x',
        ),
      );
      final run = c.start(_ListSource([bytes(1)]));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(c.status, LiveFaceStatus.offline);
      c.stop();
      await run;
    });
  });

  group('CameraFrameEncoder', () {
    test('converts YUV420 frames to upright JPEGs', () {
      const w = 64, h = 48;
      final y = Uint8List(w * h)..fillRange(0, w * h, 200);
      final u = Uint8List((w ~/ 2) * (h ~/ 2))..fillRange(0, (w ~/ 2) * (h ~/ 2), 128);
      final v = Uint8List.fromList(u);
      final jpeg = CameraFrameEncoder.encodeSync(
        RawCameraFrame(
          width: w,
          height: h,
          format: ImageFormatGroup.yuv420,
          planes: [y, u, v],
          bytesPerRow: [w, w ~/ 2, w ~/ 2],
          bytesPerPixel: [1, 1, 1],
          rotation: 270,
        ),
      )!;
      final decoded = img.decodeJpg(jpeg)!;
      expect(decoded.width, h); // turned to portrait
      expect(decoded.height, w);
      final p = decoded.getPixel(10, 10);
      expect(p.r, closeTo(200, 6));
      expect(p.g, closeTo(200, 6));
    });

    test('converts BGRA frames and downscales large ones', () {
      const w = 1280, h = 720;
      final bgra = Uint8List(w * h * 4);
      for (var i = 0; i < bgra.length; i += 4) {
        bgra[i] = 10; // B
        bgra[i + 1] = 20; // G
        bgra[i + 2] = 230; // R
        bgra[i + 3] = 255;
      }
      final jpeg = CameraFrameEncoder.encodeSync(
        RawCameraFrame(
          width: w,
          height: h,
          format: ImageFormatGroup.bgra8888,
          planes: [bgra],
          bytesPerRow: [w * 4],
          bytesPerPixel: [4],
          rotation: 0,
        ),
      )!;
      final decoded = img.decodeJpg(jpeg)!;
      expect(decoded.width, lessThanOrEqualTo(640));
      expect(decoded.getPixel(5, 5).r, greaterThan(200));
    });
  });

  testWidgets('check-in sends the best live frames to the service', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    var imageParts = 0;
    final client = MockClient((request) async {
      final body = request.body;
      imageParts = 'name="image"'.allMatches(body).length;
      return http.Response(
        jsonEncode({
          'modelVersion': 'test',
          'result': {
            'available': true,
            'state': 'happy',
            'confidence': 0.8,
            'distribution': {'happy': 0.8, 'calm': 0.2},
          },
          'modalities': {
            'face': {
              'available': true,
              'distribution': {'happy': 0.8, 'calm': 0.2},
              'quality': 0.9,
              'details': {'framesUsed': 3, 'notes': <String>[]},
            },
          },
        }),
        200,
      );
    });
    final api = EmotionApiClient(client: client, baseUrl: 'http://test');
    final live = LiveFaceController(apiClient: api);
    for (var i = 0; i < 3; i++) {
      live.accept(bytes(i), face({EmotionState.happy: 0.9, EmotionState.calm: 0.1}));
    }
    final repository = _MemoryRepository();
    await tester.pumpWidget(
      MaterialApp(
        home: EmotionCheckInScreen(
          patientId: 'p1',
          analysisService: EmotionAnalysisService(apiClient: api),
          repository: repository,
          liveFaceController: live,
          useLiveCamera: true,
        ),
      ),
    );

    // The camera was used (and closed): the face reading is summarised.
    expect(find.text('Face read: Happy'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('emotion-analyze-button')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey('emotion-analyze-button')));
    await tester.pumpAndSettle();

    expect(imageParts, 3);
    expect(repository.saved.single.state, EmotionState.happy);
    live.dispose();
  });

  testWidgets('live camera offers to open the camera', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: EmotionCheckInScreen(
          patientId: 'p1',
          analysisService: EmotionAnalysisService(
            apiClient: EmotionApiClient(baseUrl: 'http://test'),
          ),
          repository: _MemoryRepository(),
          useLiveCamera: true,
        ),
      ),
    );
    expect(find.byKey(const ValueKey('emotion-camera-button')), findsOneWidget);
    expect(find.byKey(const ValueKey('emotion-photo-button')), findsNothing);
  });
}
