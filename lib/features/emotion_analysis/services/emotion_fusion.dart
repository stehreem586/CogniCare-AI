import '../data/models/emotion_models.dart';

/// Multimodal fusion (Module 2, FE-4).
///
/// Mirrors `emotion_service/app/fusion.py` so on-device results fuse exactly
/// like server results. Each modality's vote is weighted by
///   prior (how accurate that kind of model is) x input quality x confidence,
/// and each state is fused only over the modalities able to observe it.
class EmotionFusion {
  EmotionFusion._();

  static const Map<EmotionModality, double> priors = {
    EmotionModality.text: 1.0,
    EmotionModality.face: 0.85,
    EmotionModality.voice: 0.6,
  };

  static const Map<EmotionModality, Set<EmotionState>> coverage = {
    EmotionModality.text: {...EmotionState.values},
    EmotionModality.face: {...EmotionState.values},
    EmotionModality.voice: {
      EmotionState.happy,
      EmotionState.calm,
      EmotionState.sad,
      EmotionState.angry,
      EmotionState.anxious,
    },
  };

  static const double _minWeight = 0.05;

  static double weightOf(ModalityEmotion m, {double priorScale = 1.0}) {
    final prior = (priors[m.modality] ?? 0.5) * priorScale;
    final w = prior * m.quality * (0.25 + 0.75 * m.confidence);
    return w < _minWeight ? _minWeight : w;
  }

  /// Returns null when no modality is usable.
  static EmotionAnalysisResult? fuse(
    Map<EmotionModality, ModalityEmotion> modalities, {
    AnalysisSource source = AnalysisSource.onDevice,
    String? transcript,
    String? modelVersion,
  }) {
    final usable = modalities.values
        .where((m) => m.available && m.distribution.isNotEmpty)
        .toList();
    if (usable.isEmpty) return null;

    final weights = {for (final m in usable) m.modality: weightOf(m)};
    final fused = <EmotionState, double>{};
    for (final state in EmotionState.values) {
      var num = 0.0;
      var den = 0.0;
      for (final m in usable) {
        if (coverage[m.modality]?.contains(state) ?? true) {
          num += weights[m.modality]! * (m.distribution[state] ?? 0);
          den += weights[m.modality]!;
        }
      }
      fused[state] = den == 0 ? 0 : num / den;
    }
    final distribution = normalizeDistribution(fused);
    final state = topState(distribution);
    final probability = distribution[state] ?? 0;
    final agreement =
        usable.where((m) => m.state == state).length / usable.length;

    return EmotionAnalysisResult(
      state: state,
      confidence: probability * (0.8 + 0.2 * agreement),
      agreement: agreement,
      distribution: distribution,
      modalities: modalities,
      source: source,
      transcript: transcript,
      modelVersion: modelVersion,
    );
  }
}
