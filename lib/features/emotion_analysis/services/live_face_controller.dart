import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../data/models/emotion_models.dart';
import 'emotion_api_client.dart';

/// Supplies JPEG frames from a camera (or a test double).
abstract class FaceFrameSource {
  /// The next frame, or null if none could be captured right now.
  Future<Uint8List?> nextFrame();

  /// The service reported that frames arrive turned by [degrees]
  /// (counter-clockwise); the source should turn later frames back.
  void correctRotation(int degrees) {}
}

enum LiveFaceStatus {
  /// Camera not running.
  idle,

  /// Camera running, waiting for the first answer.
  starting,

  /// No face in view.
  noFace,

  /// A face is in view and being read.
  reading,

  /// The emotion service cannot be reached.
  offline,
}

/// Runs the live facial-expression loop (Module 2, FE-1).
///
/// Frames are sent one at a time (the next is captured when the previous
/// answer arrives, so slow networks never build a queue). Readings are
/// smoothed over time so the on-screen emotion does not flicker, and the
/// best frames of the last [window] are kept: the check-in sends those, and
/// the service combines them, which is more accurate than any single photo.
class LiveFaceController extends ChangeNotifier {
  LiveFaceController({
    EmotionApiClient? apiClient,
    this.minInterval = const Duration(milliseconds: 350),
    this.window = const Duration(seconds: 15),
    this.framesForCheckIn = 6,
    this.framesNeeded = 3,
    DateTime Function()? clock,
  }) : _api = apiClient ?? EmotionApiClient(),
       _clock = clock ?? DateTime.now;

  final EmotionApiClient _api;
  final DateTime Function() _clock;
  final Duration minInterval;
  final Duration window;
  final int framesForCheckIn;

  /// Good frames needed before the reading is considered ready.
  final int framesNeeded;

  LiveFaceStatus _status = LiveFaceStatus.idle;
  EmotionDistribution _smoothed = const {};
  LiveFaceReading? _last;
  String? _message;
  int _missesInRow = 0;
  int _runId = 0;
  final List<_KeptFrame> _frames = [];

  LiveFaceStatus get status => _status;
  bool get isRunning => _status != LiveFaceStatus.idle;

  /// Time-smoothed distribution over the six states (empty until a face
  /// has been read).
  EmotionDistribution get smoothed => _smoothed;
  EmotionState? get state => _smoothed.isEmpty ? null : topState(_smoothed);
  double get stateProbability => state == null ? 0 : (_smoothed[state] ?? 0);

  /// The latest per-frame answer (face box, notes).
  LiveFaceReading? get lastReading => _last;

  /// A short hint for the patient ("Please look at the camera").
  String? get message => _message;

  int get goodFrames => _recentFrames().length;
  bool get isReady => goodFrames >= framesNeeded;

  /// The best recent frames, for the check-in request.
  List<Uint8List> bestFrames() {
    final recent = _recentFrames()..sort((a, b) => b.score.compareTo(a.score));
    return [for (final f in recent.take(framesForCheckIn)) f.jpeg];
  }

  /// Starts reading frames from [source] until [stop] is called.
  Future<void> start(FaceFrameSource source) async {
    final run = ++_runId;
    _status = LiveFaceStatus.starting;
    _message = null;
    notifyListeners();
    while (run == _runId) {
      final began = _clock();
      Uint8List? frame;
      try {
        frame = await source.nextFrame();
      } catch (_) {
        frame = null;
      }
      if (run != _runId) break;
      if (frame == null || frame.isEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        continue;
      }
      try {
        final reading = await _api.analyzeFaceFrame(frame);
        if (run != _runId) break;
        if (reading.rotation != 0) source.correctRotation(reading.rotation);
        _accept(frame, reading);
      } on EmotionServiceException catch (e) {
        if (run != _runId) break;
        _status = LiveFaceStatus.offline;
        _message = e.isClientError
            ? e.message
            : 'The emotion service is busy. Trying again…';
        notifyListeners();
        await Future<void>.delayed(const Duration(seconds: 2));
      } catch (_) {
        if (run != _runId) break;
        _status = LiveFaceStatus.offline;
        _message =
            'Cannot reach the emotion service. Check the connection; trying again…';
        notifyListeners();
        await Future<void>.delayed(const Duration(seconds: 3));
      }
      final spent = _clock().difference(began);
      if (spent < minInterval) {
        await Future<void>.delayed(minInterval - spent);
      }
    }
  }

  /// Stops the loop. Collected frames are kept for the check-in.
  void stop() {
    _runId++;
    if (_status != LiveFaceStatus.idle) {
      _status = LiveFaceStatus.idle;
      notifyListeners();
    }
  }

  /// Forgets everything (after a check-in, or "start again").
  void reset() {
    _runId++;
    _status = LiveFaceStatus.idle;
    _smoothed = const {};
    _last = null;
    _message = null;
    _missesInRow = 0;
    _frames.clear();
    notifyListeners();
  }

  /// Feeds one answer in (public for tests).
  @visibleForTesting
  void accept(Uint8List frame, LiveFaceReading reading) => _accept(frame, reading);

  void _accept(Uint8List frame, LiveFaceReading reading) {
    _last = reading;
    if (!reading.faceFound) {
      _missesInRow++;
      if (_missesInRow >= 2 || _smoothed.isEmpty) {
        _status = LiveFaceStatus.noFace;
        _message = reading.reason ?? 'Please look at the camera.';
      }
      notifyListeners();
      return;
    }
    _missesInRow = 0;
    _status = LiveFaceStatus.reading;
    _message = reading.notes.isEmpty ? null : reading.notes.first;

    // Exponential smoothing; clearer frames move the reading faster.
    final alpha = 0.15 + 0.2 * reading.quality.clamp(0.0, 1.0);
    _smoothed = _smoothed.isEmpty
        ? reading.distribution
        : normalizeDistribution({
            for (final s in EmotionState.values)
              s: (1 - alpha) * (_smoothed[s] ?? 0) +
                  alpha * (reading.distribution[s] ?? 0),
          });

    final confidence = distributionConfidence(reading.distribution);
    _frames.add(
      _KeptFrame(
        jpeg: frame,
        score: reading.quality * (0.25 + 0.75 * confidence),
        at: _clock(),
      ),
    );
    // Bound memory: keep the newest 24 usable frames.
    if (_frames.length > 24) _frames.removeAt(0);
    notifyListeners();
  }

  List<_KeptFrame> _recentFrames() {
    final cutoff = _clock().subtract(window);
    return _frames.where((f) => f.at.isAfter(cutoff) && f.score > 0.05).toList();
  }

  @override
  void dispose() {
    _runId++;
    super.dispose();
  }
}

class _KeptFrame {
  _KeptFrame({required this.jpeg, required this.score, required this.at});
  final Uint8List jpeg;
  final double score;
  final DateTime at;
}

/// Clockwise degrees that turn a camera frame upright, from the sensor
/// orientation (Android/iOS report how the sensor is mounted).
int uprightRotation(int sensorOrientation) =>
    ((sensorOrientation % 360) + 360) % 360;

/// Used by widgets to show how sure the live reading is, 0..100.
int percent(double value) => (math.max(0, math.min(1, value)) * 100).round();
