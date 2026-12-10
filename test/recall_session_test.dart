import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:cognicare_ai/features/life_story/data/datasources/recall_prompt_service.dart';
import 'package:cognicare_ai/features/life_story/data/datasources/recall_session_service.dart';
import 'package:cognicare_ai/features/life_story/data/models/memory_model.dart';
import 'package:cognicare_ai/features/life_story/data/models/recall_prompt_model.dart';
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

  test('Do you remember includes sent prompts even without targetEntity or matching memory', () {
    final sent = [
      RecallPromptModel(
        id: 'p1',
        memoryId: '4',
        memoryTitle: 'Graduation',
        question: 'What was the most memorable part of Graduation?',
        status: 'sent',
        createdAt: DateTime(2026, 1, 1),
      ),
      RecallPromptModel(
        id: 'p2',
        memoryId: 'missing-mem',
        memoryTitle: 'Childhood Home',
        question: 'Do you remember your favorite childhood home?',
        targetEntity: 'Lahore',
        status: 'sent',
        createdAt: DateTime(2026, 1, 2),
      ),
      RecallPromptModel(
        id: 'p3',
        memoryId: '1',
        memoryTitle: "Eid at Nani's house",
        question: 'Who made sheer khurma?',
        targetEntity: 'Nani',
        status: 'sent',
        createdAt: DateTime(2026, 1, 3),
      ),
    ];

    final questions = RecallSessionService.build(
      mode: RecallSessionMode.doYouRemember,
      memories: memories,
      sentPrompts: sent,
      random: Random(5),
    );

    final promptQuestions =
        questions.where((q) => q.kind == QuestionKind.prompt).toList();
    expect(promptQuestions.length, 3);
    expect(promptQuestions[0].correctAnswer, 'Graduation');
    expect(promptQuestions[1].correctAnswer, 'Lahore');
    expect(promptQuestions[2].correctAnswer, 'Nani');
  });

  test('RecallPromptService generates factual same-category prompts without fabricated facts', () {
    final service = RecallPromptService()..clear();
    final testMemories = [
      _memory('m1', 'Family Dinner', 'Islamabad', ['Sana', 'Papa', 'Zunnorain']),
      _memory('m2', 'Lahore Fort', 'Lahore', ['Hamza']),
      _memory('m3', 'Beach Walk', 'Karachi', ['Ayesha']),
    ];

    final allPeople = testMemories.expand((m) => m.taggedPeople).toSet();
    final allPlaces = testMemories.map((m) => m.place).toSet();
    final allTitles = testMemories.map((m) => m.title).toSet();

    for (var i = 0; i < 12; i++) {
      final p = service.generatePromptFromMemories(
        testMemories,
        random: Random(i),
      );
      expect(RecallPromptService.isLegacyInvalidQuestion(p.question), isFalse);
      expect(p.targetEntity, isNotNull);
      expect(p.suggestedAnswers.contains(p.targetEntity), isTrue);

      final mem = testMemories.firstWhere((m) => m.id == p.memoryId);
      if (mem.taggedPeople.contains(p.targetEntity)) {
        // Person question: no places or titles in options, and no other people from same photo.
        for (final opt in p.suggestedAnswers) {
          expect(allPlaces.contains(opt), isFalse);
          expect(allTitles.contains(opt), isFalse);
          if (opt != p.targetEntity) {
            expect(mem.taggedPeople.contains(opt), isFalse);
          }
        }
      } else if (mem.place == p.targetEntity) {
        // Place question: no people or titles in options.
        for (final opt in p.suggestedAnswers) {
          expect(allPeople.contains(opt), isFalse);
          expect(allTitles.contains(opt), isFalse);
        }
      } else if (mem.title == p.targetEntity) {
        // Event question: no people or places in options.
        for (final opt in p.suggestedAnswers) {
          expect(allPeople.contains(opt), isFalse);
          expect(allPlaces.contains(opt), isFalse);
        }
      }
    }
  });

  test('Legacy invalid sent prompts are replaced with accurate memory questions', () {
    final testMemories = [
      _memory('m1', 'Family Dinner', 'Islamabad', ['Sana', 'Papa', 'Zunnorain']),
    ];
    final legacySent = [
      RecallPromptModel(
        id: 'legacy-1',
        memoryId: 'm1',
        memoryTitle: 'Family Dinner',
        question: "What was Sana's favorite dish that was cooked during family gatherings?",
        targetEntity: 'Sana',
        status: 'sent',
        createdAt: DateTime(2026, 1, 1),
      ),
    ];

    final questions = RecallSessionService.build(
      mode: RecallSessionMode.doYouRemember,
      memories: testMemories,
      sentPrompts: legacySent,
      random: Random(7),
    );

    expect(questions.length, 1);
    final q = questions.first;
    expect(RecallPromptService.isLegacyInvalidQuestion(q.prompt), isFalse);
    expect(q.options.contains(q.correctAnswer), isTrue);
    expect(q.options.contains('Islamabad'), isFalse);
    expect(q.options.contains('Papa'), isFalse);
    expect(q.options.contains('Zunnorain'), isFalse);
  });

  test('Generated questions do not repeat place when title already contains it', () {
    final service = RecallPromptService()..clear();
    final universityMemory = [
      _memory(
        'u1',
        'Visit to Islamic University',
        'Islamic University',
        ['Wajeeha'],
      ),
    ];

    for (var i = 0; i < 6; i++) {
      final prompt = service.generatePromptFromMemories(
        universityMemory,
        random: Random(i),
      );
      expect(
        prompt.question.contains('in Islamic University'),
        isFalse,
      );
      if (prompt.targetEntity == 'Islamic University') {
        expect(prompt.question.contains('Islamic University'), isFalse);
      }
    }

    final sessionQuestions = RecallSessionService.build(
      mode: RecallSessionMode.doYouRemember,
      memories: universityMemory,
      random: Random(1),
    );
    expect(sessionQuestions.length, 1);
    final sq = sessionQuestions.first;
    expect(sq.prompt.contains('in Islamic University'), isFalse);
    if (sq.kind == QuestionKind.place) {
      expect(sq.prompt, 'Where was this photo taken?');
    }
  });

  test('Generate never adds the same question twice, and loading drops duplicates', () {
    final service = RecallPromptService()..clear();
    final memories = [_memory('m1', 'Eid', 'Islamabad', ['Sana'])];
    for (var i = 0; i < 25; i++) {
      service.generatePromptFromMemories(memories, random: Random(i));
    }
    String key(RecallPromptModel p) =>
        '${p.memoryId}::${p.question.trim().toLowerCase()}';
    final keys = service.prompts.map(key).toList();
    expect(keys.toSet().length, keys.length);

    final first = service.prompts.first;
    service.replaceAll([first, first.copyWith(id: 'saved-twice'), first]);
    expect(service.prompts.length, 1);
  });
}
