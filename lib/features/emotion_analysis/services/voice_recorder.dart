import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// Records a short voice note as 16 kHz mono WAV, the format the speech
/// emotion model was trained on, so the service never has to resample or
/// transcode (Module 2, FE-2).
abstract class VoiceRecorder {
  Future<bool> hasPermission();
  Future<void> start();

  /// Stops and returns the WAV bytes, or null if nothing was recorded.
  Future<Uint8List?> stop();
  Future<void> cancel();
  Future<void> dispose();
}

class WavVoiceRecorder implements VoiceRecorder {
  WavVoiceRecorder() : _recorder = AudioRecorder();

  final AudioRecorder _recorder;
  String? _path;

  static const RecordConfig config = RecordConfig(
    encoder: AudioEncoder.wav,
    sampleRate: 16000,
    numChannels: 1,
    noiseSuppress: true,
  );

  @override
  Future<bool> hasPermission() => _recorder.hasPermission();

  @override
  Future<void> start() async {
    if (kIsWeb) {
      _path = '';
    } else {
      final dir = await getTemporaryDirectory();
      _path =
          '${dir.path}${Platform.pathSeparator}cognicare_voice_${DateTime.now().millisecondsSinceEpoch}.wav';
    }
    await _recorder.start(config, path: _path!);
  }

  @override
  Future<Uint8List?> stop() async {
    final location = await _recorder.stop();
    if (location == null || location.isEmpty) return null;
    if (kIsWeb) {
      // On the web the recording is a blob: URL.
      final response = await http.get(Uri.parse(location));
      return response.bodyBytes;
    }
    final file = File(location);
    if (!await file.exists()) return null;
    final bytes = await file.readAsBytes();
    // The recording is only needed for this check-in.
    await file.delete().catchError((_) => file);
    return bytes;
  }

  @override
  Future<void> cancel() => _recorder.cancel();

  @override
  Future<void> dispose() => _recorder.dispose();
}
