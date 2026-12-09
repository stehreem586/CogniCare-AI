import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// Module 2 (FE-3): the emotional states CogniCare AI recognises.
///
/// Calm, happy and sad come from the proposal; angry, anxious (stress) and
/// confused come from its scope section and matter most in dementia care.
enum EmotionState {
  happy('Happy', '😊', Color(0xFF1DB978), 1.0),
  calm('Calm', '😌', Color(0xFF2B9FE0), 0.6),
  sad('Sad', '😢', Color(0xFF6C7BD9), -0.8),
  angry('Angry', '😠', Color(0xFFE5484D), -0.9),
  anxious('Anxious', '😟', Color(0xFFF59E0B), -0.6),
  confused('Confused', '😕', Color(0xFF9B6BD6), -0.3);

  const EmotionState(this.label, this.emoji, this.color, this.valence);

  final String label;
  final String emoji;
  final Color color;

  /// -1 (very negative) .. 1 (very positive). Used for trends.
  final double valence;

  bool get isNegative => valence < 0;

  static EmotionState? tryParse(Object? value) {
    final name = value?.toString().trim().toLowerCase();
    for (final state in EmotionState.values) {
      if (state.name == name) return state;
    }
    return null;
  }
}

enum EmotionModality {
  text('Words', Icons.chat_bubble_outline_rounded),
  face('Face', Icons.face_retouching_natural_rounded),
  voice('Voice', Icons.mic_none_rounded);

  const EmotionModality(this.label, this.icon);
  final String label;
  final IconData icon;

  static EmotionModality? tryParse(Object? value) {
    final name = value?.toString().trim().toLowerCase();
    for (final modality in EmotionModality.values) {
      if (modality.name == name) return modality;
    }
    return null;
  }
}

/// Where the analysis ran.
enum AnalysisSource {
  /// The Python emotion service (transformer models, all modalities).
  server,

  /// The built-in on-device analyser (text only), used when offline.
  onDevice,
}

typedef EmotionDistribution = Map<EmotionState, double>;

EmotionDistribution normalizeDistribution(Map<EmotionState, double> raw) {
  var total = 0.0;
  for (final state in EmotionState.values) {
    total += math.max(0, raw[state] ?? 0);
  }
  if (total <= 0) {
    return {
      for (final state in EmotionState.values)
        state: 1 / EmotionState.values.length,
    };
  }
  return {
    for (final state in EmotionState.values)
      state: math.max(0, raw[state] ?? 0) / total,
  };
}

EmotionState topState(EmotionDistribution distribution) {
  var best = EmotionState.calm;
  var bestValue = -1.0;
  for (final state in EmotionState.values) {
    final value = distribution[state] ?? 0;
    if (value > bestValue) {
      best = state;
      bestValue = value;
    }
  }
  return best;
}

/// 1 - normalised entropy: 0 = no idea, 1 = completely certain.
double distributionConfidence(EmotionDistribution distribution) {
  var entropy = 0.0;
  for (final state in EmotionState.values) {
    final p = math.max(1e-12, distribution[state] ?? 0);
    entropy -= p * math.log(p);
  }
  return math.max(0, 1 - entropy / math.log(EmotionState.values.length));
}

EmotionDistribution _parseDistribution(Object? raw) {
  final map = raw is Map ? raw : const {};
  final parsed = <EmotionState, double>{};
  map.forEach((key, value) {
    final state = EmotionState.tryParse(key);
    if (state != null && value is num) parsed[state] = value.toDouble();
  });
  return normalizeDistribution(parsed);
}

Map<String, double> _distributionToJson(EmotionDistribution distribution) => {
  for (final entry in distribution.entries)
    entry.key.name: double.parse(entry.value.toStringAsFixed(4)),
};

/// Result of one modality (text, face or voice).
class ModalityEmotion {
  const ModalityEmotion({
    required this.modality,
    required this.available,
    this.distribution = const {},
    this.quality = 1.0,
    this.reason,
    this.notes = const [],
  });

  final EmotionModality modality;
  final bool available;
  final EmotionDistribution distribution;

  /// 0..1 - how usable the input was (lighting, length, loudness).
  final double quality;

  /// Why the modality could not be used, when [available] is false.
  final String? reason;
  final List<String> notes;

  EmotionState? get state =>
      available && distribution.isNotEmpty ? topState(distribution) : null;

  double get probability =>
      state == null ? 0 : (distribution[state] ?? 0).toDouble();

  double get confidence => available && distribution.isNotEmpty
      ? distributionConfidence(distribution)
      : 0;

  factory ModalityEmotion.unavailable(EmotionModality modality, String reason) =>
      ModalityEmotion(modality: modality, available: false, reason: reason);

  factory ModalityEmotion.fromApi(EmotionModality modality, Map json) {
    final available = json['available'] == true;
    final details = json['details'] is Map ? json['details'] as Map : const {};
    final notes = details['notes'] is List
        ? (details['notes'] as List).map((e) => e.toString()).toList()
        : const <String>[];
    return ModalityEmotion(
      modality: modality,
      available: available,
      distribution: available
          ? _parseDistribution(json['distribution'])
          : const {},
      quality: (json['quality'] as num?)?.toDouble() ?? 1.0,
      reason: json['reason']?.toString(),
      notes: notes,
    );
  }

  Map<String, dynamic> toMap() => {
    'available': available,
    if (state != null) 'state': state!.name,
    'probability': double.parse(probability.toStringAsFixed(4)),
    'quality': double.parse(quality.toStringAsFixed(3)),
    if (available) 'distribution': _distributionToJson(distribution),
    if (reason != null) 'reason': reason,
  };

  factory ModalityEmotion.fromMap(EmotionModality modality, Map map) =>
      ModalityEmotion(
        modality: modality,
        available: map['available'] == true,
        distribution: map['distribution'] == null
            ? const {}
            : _parseDistribution(map['distribution']),
        quality: (map['quality'] as num?)?.toDouble() ?? 1.0,
        reason: map['reason']?.toString(),
      );
}

/// The service's reading of one live camera frame.
class LiveFaceReading {
  const LiveFaceReading({
    required this.faceFound,
    this.distribution = const {},
    this.quality = 0,
    this.faceBox,
    this.reason,
    this.notes = const [],
    this.rotation = 0,
  });

  final bool faceFound;
  final EmotionDistribution distribution;

  /// 0..1 - lighting, sharpness, face size and how straight the head is.
  final double quality;

  /// Face position as fractions (0..1) of the frame that was sent.
  final Rect? faceBox;
  final String? reason;
  final List<String> notes;

  /// Degrees (counter-clockwise) the service had to turn the frame to find
  /// the face; 0 when the frame was already upright.
  final int rotation;

  factory LiveFaceReading.fromApi(Map json) {
    final found = json['available'] == true;
    final details = json['details'] is Map ? json['details'] as Map : const {};
    Rect? box;
    final raw = details['faceBox'];
    if (raw is List && raw.length == 4 && raw.every((v) => v is num)) {
      final v = raw.cast<num>().map((e) => e.toDouble()).toList();
      box = Rect.fromLTWH(v[0], v[1], v[2], v[3]);
    }
    return LiveFaceReading(
      faceFound: found,
      distribution: found ? _parseDistribution(json['distribution']) : const {},
      quality: (json['quality'] as num?)?.toDouble() ?? 0,
      faceBox: box,
      reason: json['reason']?.toString(),
      notes: details['notes'] is List
          ? (details['notes'] as List).map((e) => e.toString()).toList()
          : const [],
      rotation: (details['rotation'] as num?)?.toInt() ?? 0,
    );
  }
}

/// The fused (FE-4) outcome of one check-in.
class EmotionAnalysisResult {
  const EmotionAnalysisResult({
    required this.state,
    required this.confidence,
    required this.distribution,
    required this.modalities,
    required this.source,
    this.agreement = 1.0,
    this.transcript,
    this.modelVersion,
  });

  final EmotionState state;

  /// 0..1 confidence in [state].
  final double confidence;
  final EmotionDistribution distribution;
  final Map<EmotionModality, ModalityEmotion> modalities;
  final AnalysisSource source;

  /// Share of the used modalities that agree with [state].
  final double agreement;

  /// What the patient said in the voice note, when it was transcribed.
  final String? transcript;
  final String? modelVersion;

  List<ModalityEmotion> get usedModalities =>
      modalities.values.where((m) => m.available).toList();

  /// Results below this are shown as "might be" rather than "seem".
  bool get isUncertain => confidence < 0.45;

  factory EmotionAnalysisResult.fromApi(Map<String, dynamic> json) {
    final result = json['result'] is Map ? json['result'] as Map : const {};
    if (result['available'] != true) {
      throw FormatException(
        result['reason']?.toString() ?? 'The emotion service returned no result.',
      );
    }
    final modalities = <EmotionModality, ModalityEmotion>{};
    final rawModalities = json['modalities'] is Map
        ? json['modalities'] as Map
        : const {};
    rawModalities.forEach((key, value) {
      final modality = EmotionModality.tryParse(key);
      if (modality != null && value is Map) {
        modalities[modality] = ModalityEmotion.fromApi(modality, value);
      }
    });
    final distribution = _parseDistribution(result['distribution']);
    return EmotionAnalysisResult(
      state: EmotionState.tryParse(result['state']) ?? topState(distribution),
      confidence: (result['confidence'] as num?)?.toDouble() ?? 0,
      agreement: (result['agreement'] as num?)?.toDouble() ?? 1,
      distribution: distribution,
      modalities: modalities,
      source: AnalysisSource.server,
      transcript: json['transcript']?.toString(),
      modelVersion: json['modelVersion']?.toString(),
    );
  }
}

/// A saved check-in in `users/{patientId}/emotionLogs` (FE-5).
class EmotionLogEntry {
  const EmotionLogEntry({
    required this.id,
    required this.patientId,
    required this.state,
    required this.confidence,
    required this.distribution,
    required this.modalities,
    required this.source,
    required this.createdAt,
    this.recordedBy,
    this.textExcerpt,
    this.transcript,
    this.modelVersion,
  });

  final String id;
  final String patientId;
  final EmotionState state;
  final double confidence;
  final EmotionDistribution distribution;
  final Map<EmotionModality, ModalityEmotion> modalities;
  final AnalysisSource source;
  final DateTime createdAt;
  final String? recordedBy;
  final String? textExcerpt;
  final String? transcript;
  final String? modelVersion;

  static const int maxExcerptLength = 280;

  factory EmotionLogEntry.fromResult({
    required String patientId,
    required EmotionAnalysisResult result,
    String? recordedBy,
    String? text,
    DateTime? createdAt,
  }) {
    final trimmed = text?.trim();
    return EmotionLogEntry(
      id: '',
      patientId: patientId,
      state: result.state,
      confidence: result.confidence,
      distribution: result.distribution,
      modalities: result.modalities,
      source: result.source,
      createdAt: createdAt ?? DateTime.now(),
      recordedBy: recordedBy,
      textExcerpt: trimmed == null || trimmed.isEmpty
          ? null
          : (trimmed.length > maxExcerptLength
                ? '${trimmed.substring(0, maxExcerptLength)}…'
                : trimmed),
      transcript: result.transcript,
      modelVersion: result.modelVersion,
    );
  }

  Map<String, dynamic> toMap({bool serverTimestamp = true}) => {
    'patientId': patientId,
    'state': state.name,
    'valence': state.valence,
    'confidence': double.parse(confidence.toStringAsFixed(4)),
    'distribution': _distributionToJson(distribution),
    'modalities': {
      for (final entry in modalities.entries) entry.key.name: entry.value.toMap(),
    },
    'modalitiesUsed': [
      for (final entry in modalities.entries)
        if (entry.value.available) entry.key.name,
    ],
    'source': source.name,
    'createdAt': serverTimestamp
        ? FieldValue.serverTimestamp()
        : Timestamp.fromDate(createdAt),
    'clientCreatedAt': Timestamp.fromDate(createdAt),
    if (recordedBy != null) 'recordedBy': recordedBy,
    if (textExcerpt != null) 'textExcerpt': textExcerpt,
    if (transcript != null) 'transcript': transcript,
    if (modelVersion != null) 'modelVersion': modelVersion,
  };

  factory EmotionLogEntry.fromMap(String id, Map<String, dynamic> map) {
    DateTime readTime(Object? value) {
      if (value is Timestamp) return value.toDate();
      if (value is DateTime) return value;
      if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
      return DateTime.now();
    }

    final modalities = <EmotionModality, ModalityEmotion>{};
    final rawModalities = map['modalities'] is Map
        ? map['modalities'] as Map
        : const {};
    rawModalities.forEach((key, value) {
      final modality = EmotionModality.tryParse(key);
      if (modality != null && value is Map) {
        modalities[modality] = ModalityEmotion.fromMap(modality, value);
      }
    });
    final distribution = _parseDistribution(map['distribution']);
    return EmotionLogEntry(
      id: id,
      patientId: (map['patientId'] ?? '').toString(),
      state: EmotionState.tryParse(map['state']) ?? topState(distribution),
      confidence: (map['confidence'] as num?)?.toDouble() ?? 0,
      distribution: distribution,
      modalities: modalities,
      source: map['source'] == AnalysisSource.onDevice.name
          ? AnalysisSource.onDevice
          : AnalysisSource.server,
      // Pending server timestamps are null locally; fall back to the client time.
      createdAt: readTime(map['createdAt'] ?? map['clientCreatedAt']),
      recordedBy: map['recordedBy']?.toString(),
      textExcerpt: map['textExcerpt']?.toString(),
      transcript: map['transcript']?.toString(),
      modelVersion: map['modelVersion']?.toString(),
    );
  }
}
