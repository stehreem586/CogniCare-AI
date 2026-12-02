import 'package:cloud_firestore/cloud_firestore.dart';

import 'memory_model.dart';

/// The two interactive session types required by FE-5.
enum RecallSessionMode { whoIsThis, doYouRemember }

extension RecallSessionModeX on RecallSessionMode {
  String get label =>
      this == RecallSessionMode.whoIsThis ? 'Who is this?' : 'Do you remember?';

  String get key => this == RecallSessionMode.whoIsThis ? 'who' : 'remember';

  static RecallSessionMode fromKey(String? key) => key == 'who'
      ? RecallSessionMode.whoIsThis
      : RecallSessionMode.doYouRemember;
}

/// What a question is testing (used for the caregiver progress insights).
enum QuestionKind { person, place, event, prompt }

QuestionKind _kindFromName(String? name) => QuestionKind.values.firstWhere(
  (kind) => kind.name == name,
  orElse: () => QuestionKind.person,
);

DateTime _parseDate(dynamic raw) {
  if (raw is Timestamp) return raw.toDate();
  if (raw is String) return DateTime.tryParse(raw) ?? DateTime.now();
  return DateTime.now();
}

/// One multiple-choice question built from a stored memory.
class SessionQuestion {
  const SessionQuestion({
    required this.id,
    required this.memory,
    required this.kind,
    required this.prompt,
    required this.options,
    required this.correctAnswer,
    required this.hint,
    required this.reveal,
    this.askSelfReport = false,
  });

  final String id;
  final MemoryModel memory;
  final QuestionKind kind;
  final String prompt;
  final List<String> options;
  final String correctAnswer;
  final String hint;

  /// Gentle explanation shown after answering (reminiscence reinforcement).
  final String reveal;

  /// "Do you remember?" sessions first ask Yes / A little / Not sure.
  final bool askSelfReport;

  /// A hint removes all but one wrong option (50/50).
  List<String> get hintOptions {
    String? firstWrong;
    for (final option in options) {
      if (option != correctAnswer) {
        firstWrong = option;
        break;
      }
    }
    return options
        .where((option) => option == correctAnswer || option == firstWrong)
        .toList();
  }
}

/// The patient's answer to one question.
class QuestionOutcome {
  const QuestionOutcome({
    required this.questionId,
    required this.memoryId,
    required this.kind,
    required this.selected,
    required this.correct,
    required this.usedHint,
    this.selfReport,
  });

  final String questionId;
  final String memoryId;
  final QuestionKind kind;
  final String selected;
  final bool correct;
  final bool usedHint;

  /// 'yes', 'little' or 'unsure' (only for "Do you remember?" sessions).
  final String? selfReport;

  /// Full credit when correct, half credit when a hint was needed.
  double get credit => correct ? (usedHint ? 0.5 : 1.0) : 0.0;

  Map<String, dynamic> toMap() => {
    'questionId': questionId,
    'memoryId': memoryId,
    'kind': kind.name,
    'selected': selected,
    'correct': correct,
    'usedHint': usedHint,
    'selfReport': selfReport,
  };

  factory QuestionOutcome.fromMap(Map<String, dynamic> map) => QuestionOutcome(
    questionId: '${map['questionId'] ?? ''}',
    memoryId: '${map['memoryId'] ?? ''}',
    kind: _kindFromName(map['kind'] as String?),
    selected: '${map['selected'] ?? ''}',
    correct: map['correct'] == true,
    usedHint: map['usedHint'] == true,
    selfReport: map['selfReport'] as String?,
  );
}

/// A finished session, saved to users/{patientId}/recallSessions.
class RecallSessionResult {
  const RecallSessionResult({
    required this.id,
    required this.patientId,
    required this.mode,
    required this.startedAt,
    required this.completedAt,
    required this.outcomes,
  });

  final String id;
  final String patientId;
  final RecallSessionMode mode;
  final DateTime startedAt;
  final DateTime completedAt;
  final List<QuestionOutcome> outcomes;

  int get total => outcomes.length;
  int get correctCount => outcomes.where((o) => o.correct).length;
  int get hintCount => outcomes.where((o) => o.usedHint).length;
  int get durationSeconds => completedAt.difference(startedAt).inSeconds;

  /// 0-100. Hints earn half credit.
  int get score {
    if (outcomes.isEmpty) return 0;
    final earned = outcomes.fold<double>(0, (sum, o) => sum + o.credit);
    return ((earned / outcomes.length) * 100).round().clamp(0, 100);
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'patientId': patientId,
    'mode': mode.key,
    'startedAt': Timestamp.fromDate(startedAt),
    'completedAt': Timestamp.fromDate(completedAt),
    'score': score,
    'total': total,
    'correct': correctCount,
    'hints': hintCount,
    'outcomes': outcomes.map((o) => o.toMap()).toList(),
  };

  factory RecallSessionResult.fromMap(Map<String, dynamic> map, String docId) {
    final rawOutcomes = map['outcomes'];
    return RecallSessionResult(
      id: docId,
      patientId: '${map['patientId'] ?? ''}',
      mode: RecallSessionModeX.fromKey(map['mode'] as String?),
      startedAt: _parseDate(map['startedAt']),
      completedAt: _parseDate(map['completedAt']),
      outcomes: rawOutcomes is List
          ? rawOutcomes
                .whereType<Map>()
                .map((m) => QuestionOutcome.fromMap(Map<String, dynamic>.from(m)))
                .toList()
          : const [],
    );
  }
}
