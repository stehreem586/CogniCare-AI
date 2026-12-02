import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:cognicare_ai/features/life_story/data/datasources/recall_session_service.dart';
import 'package:cognicare_ai/features/life_story/data/models/memory_model.dart';
import 'package:cognicare_ai/features/life_story/data/models/recall_session_models.dart';

MemoryModel _memory(
  String id,
  String title,
  String place,
  List<String> people,
) => MemoryModel(
  id: id,
  patientId: 'p1',
  title: title,
  date: DateTime(2000, 1, 1),
  place: place,
  taggedPeople: people,
  createdAt: DateTime(2024, 1, 1),
);

QuestionOutcome _outcome(bool correct, {bool hint = false, String? self}) =>
    QuestionOutcome(
      questionId: 'q',
      memoryId: 'm',
      kind: QuestionKind.person,
      selected: 'x',
      correct: correct,
      usedHint: hint,
      selfReport: self,
    );

RecallSessionResult _session(List<QuestionOutcome> outcomes) =>
    RecallSessionResult(
      id: 's',
      patientId: 'p1',
      mode: RecallSessionMode.whoIsThis,
      startedAt: DateTime(2026, 1, 1, 10, 0),
      completedAt: DateTime(2026, 1, 1, 10, 5),
      outcomes: outcomes,
    );

void main() {
  final memories = [
    _memory('1', "Eid at Nani's house", 'Lahore', ['Ayesha', 'Nani']),
    _memory('2', 'Lahore Fort', 'Lahore', ['Hamza']),
    _memory('3', 'Picnic', 'Murree', ['Zainab']),
    _memory('4', 'Graduation', '', []),
  ];

  test('Who is this builds only from memories with tagged people', () {
    final questions = RecallSessionService.build(
      mode: RecallSessionMode.whoIsThis,
      memories: memories,
      random: Random(1),
    );
    expect(questions.length, 3);
    for (final q in questions) {
      expect(q.options.length, 4);
      expect(q.options.contains(q.correctAnswer), isTrue);
      expect(q.memory.taggedPeople.contains(q.correctAnswer), isTrue);
      expect(q.options.toSet().length, 4);
    }
  });

  test('Distractors never include other people from the same photo', () {
    final questions = RecallSessionService.build(
      mode: RecallSessionMode.whoIsThis,
      memories: memories,
      random: Random(2),
    );
    for (final q in questions) {
      final others = q.memory.taggedPeople.where((p) => p != q.correctAnswer);
      for (final other in others) {
        expect(q.options.contains(other), isFalse);
      }
    }
  });

  test('Do you remember asks about place or event with a self report', () {
    final questions = RecallSessionService.build(
      mode: RecallSessionMode.doYouRemember,
      memories: memories,
      random: Random(3),
    );
    expect(questions.length, 4);
    expect(questions.every((q) => q.askSelfReport), isTrue);
    final graduation = questions.firstWhere((q) => q.memory.id == '4');
    expect(graduation.kind, QuestionKind.event);
    expect(graduation.correctAnswer, 'Graduation');
  });

  test('A hint keeps the correct answer and leaves two options', () {
    final q = RecallSessionService.build(
      mode: RecallSessionMode.whoIsThis,
      memories: memories,
      random: Random(4),
    ).first;
    expect(q.hintOptions.length, 2);
    expect(q.hintOptions.contains(q.correctAnswer), isTrue);
  });

  test('No memories gives no questions', () {
    expect(
      RecallSessionService.build(
        mode: RecallSessionMode.whoIsThis,
        memories: const [],
      ),
      isEmpty,
    );
  });

  test('Score: hints earn half credit and wrong answers earn none', () {
    // 1 + 0.5 + 0 + 1 = 2.5 of 4 = 62.5 -> 63
    final result = _session([
      _outcome(true),
      _outcome(true, hint: true),
      _outcome(false),
      _outcome(true),
    ]);
    expect(result.score, 63);
    expect(result.correctCount, 3);
    expect(result.hintCount, 1);
    expect(result.durationSeconds, 300);
  });

  test('Session result survives a map round trip', () {
    final original = _session([_outcome(true, self: 'yes'), _outcome(false)]);
    final copy = RecallSessionResult.fromMap(original.toMap(), 's');
    expect(copy.score, original.score);
    expect(copy.outcomes.length, 2);
    expect(copy.outcomes.first.selfReport, 'yes');
    expect(copy.mode, RecallSessionMode.whoIsThis);
  });

  test('Insights report the trend and overconfidence', () {
    final older = _session([_outcome(false), _outcome(false)]);
    final newer = _session([
      _outcome(true),
      _outcome(true),
      _outcome(false, self: 'yes'),
      _outcome(false, self: 'yes'),
    ]);
    final lines = RecallSessionService.insights([newer, older]);
    expect(lines.any((l) => l.startsWith('Improving')), isTrue);
    expect(lines.any((l) => l.contains('Yes, I remember')), isTrue);
  });
}
