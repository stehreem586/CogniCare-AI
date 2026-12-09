import 'dart:typed_data';

import '../data/models/emotion_models.dart';
import 'emotion_api_client.dart';
import 'emotion_fusion.dart';
import 'text_emotion_analyzer.dart';

/// Inputs of one mood check-in. Any combination may be given.
class EmotionCheckInInput {
  const EmotionCheckInInput({
    this.text,
    this.faceFrames = const [],
    this.audioBytes,
    this.audioName = 'voice.wav',
  });

  final String? text;
  /// Camera frames of the face (the best frames from the live camera, or a
  /// single photo on devices without a live camera).
  final List<Uint8List> faceFrames;
  final Uint8List? audioBytes;
  final String audioName;

  bool get hasText => (text?.trim().isNotEmpty ?? false);
  bool get hasImage => faceFrames.any((f) => f.isNotEmpty);
  bool get hasAudio => audioBytes != null && audioBytes!.isNotEmpty;
  bool get isEmpty => !hasText && !hasImage && !hasAudio;
}

class EmotionAnalysisException implements Exception {
  const EmotionAnalysisException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Runs a check-in through the emotion service and falls back to on-device
/// analysis when the service cannot be reached (Module 2, FE-1..FE-4).
class EmotionAnalysisService {
  EmotionAnalysisService({
    EmotionApiClient? apiClient,
    TextEmotionAnalyzer textAnalyzer = const TextEmotionAnalyzer(),
  }) : _api = apiClient ?? EmotionApiClient(),
       _textAnalyzer = textAnalyzer;

  final EmotionApiClient _api;
  final TextEmotionAnalyzer _textAnalyzer;

  Future<EmotionAnalysisResult> analyze(EmotionCheckInInput input) async {
    if (input.isEmpty) {
      throw const EmotionAnalysisException(
        'Please write a few words, show your face to the camera or record your voice.',
      );
    }
    try {
      return await _api.analyzeMultimodal(
        text: input.text,
        images: input.faceFrames,
        audioBytes: input.hasAudio ? input.audioBytes : null,
        audioName: input.audioName,
      );
    } on EmotionServiceException catch (e) {
      if (e.isClientError) throw EmotionAnalysisException(e.message);
      return _onDevice(input);
    } on FormatException catch (e) {
      // The service ran but every input was unusable (e.g. no face found).
      if (!input.hasText) throw EmotionAnalysisException(e.message);
      return _onDevice(input);
    } catch (_) {
      // Network error or timeout: the service is unreachable.
      return _onDevice(input);
    }
  }

  /// Offline path. Text is analysed on the phone; photos and voice notes
  /// need the service's models, so they are reported as unavailable.
  EmotionAnalysisResult analyzeOnDevice(EmotionCheckInInput input) =>
      _onDevice(input);

  EmotionAnalysisResult _onDevice(EmotionCheckInInput input) {
    const offline = 'Needs a connection to the CogniCare emotion service.';
    final modalities = <EmotionModality, ModalityEmotion>{
      if (input.hasText)
        EmotionModality.text: _textAnalyzer.analyze(input.text!),
      if (input.hasImage)
        EmotionModality.face: ModalityEmotion.unavailable(
          EmotionModality.face,
          offline,
        ),
      if (input.hasAudio)
        EmotionModality.voice: ModalityEmotion.unavailable(
          EmotionModality.voice,
          offline,
        ),
    };
    final result = EmotionFusion.fuse(
      modalities,
      source: AnalysisSource.onDevice,
      modelVersion: 'on-device-lexicon-1',
    );
    if (result == null) {
      throw const EmotionAnalysisException(
        'The emotion service is not reachable right now. '
        'Please write a few words instead, or try again later.',
      );
    }
    return result;
  }
}
