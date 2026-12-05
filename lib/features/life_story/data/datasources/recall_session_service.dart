import 'dart:math';

import '../models/memory_model.dart';
import '../models/recall_prompt_model.dart';
import '../models/recall_session_models.dart';
import 'recall_prompt_service.dart';

/// Pure logic for FE-5 (no Flutter or Firebase), so it is easy to unit test.
///
/// Questions are generated from the patient's REAL stored memories. Wrong
/// options come from the patient's other memories of the SAME category first,
/// and from generic fallback lists only when there is not enough real data.
class RecallSessionService {
  RecallSessionService._();

  static const List<String> fallbackNames = [
    'Ahmed', 'Fatima', 'Hassan', 'Zainab', 'Bilal', 'Maryam', 'Usman', 'Sana',
  ];
  static const List<String> fallbackPlaces = [
    'Karachi', 'Lahore', 'Islamabad', 'Murree', 'Multan', 'Peshawar', 'Quetta',
  ];
  static const List<String> fallbackEvents = [
    'A birthday party', 'A school day', 'A family trip', 'A wedding',
    'A festival meal', 'A garden walk',
  ];
  static const List<String> lifeStages = ['Childhood', 'Adulthood', 'Recent'];

  static String _norm(String value) => value.trim().toLowerCase();

  /// Builds same-category options matching [target] so people, places, and
  /// events are never mixed together in a single multiple-choice question.
  static List<String> buildCategoryOptions({
    required String target,
    required MemoryModel memory,
    required List<String> people,
    required List<String> places,
    required List<String> titles,
    required Random random,
  }) {
    final normTarget = _norm(target);
    if (lifeStages.any((s) => _norm(s) == normTarget)) {
      return [...lifeStages]..shuffle(random);
    }

    final isPerson =
        memory.taggedPeople.any((p) => _norm(p) == normTarget) ||
        people.any((p) => _norm(p) == normTarget);
    if (isPerson) {
      return buildOptions(
        correct: target,
        pool: people,
        exclude: memory.taggedPeople.toSet(),
        fallback: fallbackNames,
        random: random,
      );
    }

    final isPlace =
        _norm(memory.place) == normTarget ||
        places.any((p) => _norm(p) == normTarget);
    if (isPlace) {
      return buildOptions(
        correct: target,
        pool: places,
        exclude: {target},
        fallback: fallbackPlaces,
        random: random,
      );
    }

    return buildOptions(
      correct: target,
      pool: titles,
      exclude: {target},
      fallback: fallbackEvents,
      random: random,
    );
  }

  /// [correct] plus up to [total] - 1 distractors, shuffled.
  static List<String> buildOptions({
    required String correct,
    required Iterable<String> pool,
    required Iterable<String> fallback,
    required Random random,
    Set<String> exclude = const {},
    int total = 4,
  }) {
    final banned = {...exclude, correct}.map(_norm).toSet();
    final seen = <String>{};
    final candidates = <String>[];

    void collect(Iterable<String> values) {
      final shuffled = values.toList()..shuffle(random);
      for (final value in shuffled) {
        final key = _norm(value);
        if (key.isEmpty || banned.contains(key) || !seen.add(key)) continue;
        candidates.add(value.trim());
      }
    }

    collect(pool);
    collect(fallback);
    return [correct, ...candidates.take(total - 1)]..shuffle(random);
  }

  static List<SessionQuestion> build({
    required RecallSessionMode mode,
    required List<MemoryModel> memories,
    List<RecallPromptModel> sentPrompts = const [],
    Random? random,
    int count = 6,
  }) {
    if (memories.isEmpty &&
        (mode != RecallSessionMode.doYouRemember || sentPrompts.isEmpty)) {
      return const [];
    }
    final rng = random ?? Random();
    final people = memories.expand((m) => m.taggedPeople).toList();
    final places = memories.map((m) => m.place).toList();
    final titles = memories.map((m) => m.title).toList();
    final questions = <SessionQuestion>[];
    final usedMemoryIds = <String>{};

    if (mode == RecallSessionMode.whoIsThis) {
      final candidates = memories.where((m) => m.taggedPeople.isNotEmpty).toList()
        ..shuffle(rng);
      for (final memory in candidates) {
        final person = memory.taggedPeople[rng.nextInt(memory.taggedPeople.length)];
        questions.add(
          SessionQuestion(
            id: 'who-${memory.id}',
            memory: memory,
            kind: QuestionKind.person,
            prompt: 'Who is in this photo?',
            correctAnswer: person,
            options: buildOptions(
              correct: person,
              pool: people,
              exclude: memory.taggedPeople.toSet(),
              fallback: fallbackNames,
              random: rng,
            ),
            hint: memory.place.trim().isNotEmpty
                ? 'This photo was taken in ${memory.place}.'
                : 'Look at the photo and take your time.',
            reveal: '$person is in this memory: ${memory.title}.',
          ),
        );
      }
    } else {
      // 1. Prompts the caregiver chose to send (FE-4 -> FE-5), up to count.
      for (final rawPrompt in sentPrompts) {
        if (questions.length >= count) break;
        final matches = memories.where((m) => m.id == rawPrompt.memoryId);
        final memory = matches.isNotEmpty
            ? matches.first
            : MemoryModel(
                id: rawPrompt.memoryId.isNotEmpty
                    ? rawPrompt.memoryId
                    : rawPrompt.id,
                patientId: '',
                title: rawPrompt.memoryTitle,
                illustrationKey: rawPrompt.illustrationKey,
                localImagePath: rawPrompt.localImagePath,
                photoBase64: rawPrompt.photoBase64,
                photoUrl: rawPrompt.photoUrl,
                date: rawPrompt.createdAt,
                place: '',
                createdAt: rawPrompt.createdAt,
              );

        // Replace legacy fabricated templates with an accurate memory-grounded
        // question so the patient never sees unanswerable prompts.
        final prompt = RecallPromptService.isLegacyInvalidQuestion(
          rawPrompt.question,
        )
            ? RecallPromptService().promptForMemory(
                memory,
                allMemories: memories.isNotEmpty ? memories : [memory],
                random: rng,
              )
            : rawPrompt;

        final rawTarget = prompt.targetEntity?.trim() ?? '';
        final target = rawTarget.isNotEmpty
            ? rawTarget
            : (memory.title.trim().isNotEmpty
                  ? memory.title.trim()
                  : prompt.memoryTitle.trim());
        if (target.isEmpty) continue;

        final saved = prompt.suggestedAnswers;
        final options = saved.length >= 2 && saved.contains(target)
            ? ([...saved]..shuffle(rng))
            : buildCategoryOptions(
                target: target,
                memory: memory,
                people: people,
                places: places,
                titles: titles,
                random: rng,
              );
        usedMemoryIds.add(memory.id);
        questions.add(
          SessionQuestion(
            id: 'prompt-${rawPrompt.id}',
            memory: memory,
            kind: QuestionKind.prompt,
            prompt: prompt.question,
            correctAnswer: target,
            options: options,
            hint: memory.place.trim().isNotEmpty
                ? 'Think about ${memory.place}.'
                : 'Look at the photo and take your time.',
            reveal: 'This was "${memory.title}". The answer is $target.',
            askSelfReport: true,
          ),
        );
      }

      // 2. Factual questions generated strictly from remaining memories.
      final candidates = memories.where((m) => !usedMemoryIds.contains(m.id)).toList()
        ..shuffle(rng);
      for (final memory in candidates) {
        final place = memory.place.trim();
        final title = memory.title.trim();
        final titleIncludesPlace =
            title.isNotEmpty &&
            place.isNotEmpty &&
            title.toLowerCase().contains(place.toLowerCase());
        final withPerson = memory.taggedPeople.isNotEmpty
            ? 'You were with ${memory.taggedPeople.first}.'
            : 'Think about ${memory.era.toLowerCase()} times.';

        final possible = <SessionQuestion>[];

        if (place.isNotEmpty) {
          possible.add(
            SessionQuestion(
              id: 'place-${memory.id}',
              memory: memory,
              kind: QuestionKind.place,
              prompt: title.isNotEmpty && !titleIncludesPlace
                  ? 'Where did "$title" take place?'
                  : 'Where was this photo taken?',
              correctAnswer: place,
              options: buildOptions(
                correct: place,
                pool: places,
                exclude: {place},
                fallback: fallbackPlaces,
                random: rng,
              ),
              hint: withPerson,
              reveal: 'This was "$title" in $place.',
              askSelfReport: true,
            ),
          );
        }

        if (memory.taggedPeople.isNotEmpty && title.isNotEmpty) {
          final person =
              memory.taggedPeople[rng.nextInt(memory.taggedPeople.length)];
          possible.add(
            SessionQuestion(
              id: 'person-${memory.id}',
              memory: memory,
              kind: QuestionKind.person,
              prompt: place.isNotEmpty && !titleIncludesPlace
                  ? 'Who was with you during "$title" in $place?'
                  : 'Who was with you during "$title"?',
              correctAnswer: person,
              options: buildOptions(
                correct: person,
                pool: people,
                exclude: memory.taggedPeople.toSet(),
                fallback: fallbackNames,
                random: rng,
              ),
              hint: place.isNotEmpty
                  ? 'This memory took place in $place.'
                  : 'Think about ${memory.era.toLowerCase()} times.',
              reveal: '$person was with you during "$title".',
              askSelfReport: true,
            ),
          );
        }

        if (title.isNotEmpty) {
          possible.add(
            SessionQuestion(
              id: 'event-${memory.id}',
              memory: memory,
              kind: QuestionKind.event,
              prompt: 'What was happening in this photo?',
              correctAnswer: title,
              options: buildOptions(
                correct: title,
                pool: titles,
                exclude: {title},
                fallback: fallbackEvents,
                random: rng,
              ),
              hint: withPerson,
              reveal: 'This was "$title".',
              askSelfReport: true,
            ),
          );
        }

        if (possible.isNotEmpty) {
          questions.add(possible[rng.nextInt(possible.length)]);
        }
      }
    }
    return questions.take(count).toList();
  }

  // ---------------------------------------------------------------------
  // Progress insights (caregiver view)
  // ---------------------------------------------------------------------

  static String kindLabel(QuestionKind kind) {
    switch (kind) {
      case QuestionKind.person:
        return 'Recognising people';
      case QuestionKind.place:
        return 'Remembering places';
      case QuestionKind.event:
        return 'Recalling events';
      case QuestionKind.prompt:
        return 'Caregiver prompts';
    }
  }

  /// Accuracy (0-100, hints count half) per question kind across sessions.
  static Map<QuestionKind, int> accuracyByKind(List<RecallSessionResult> sessions) {
    final earned = <QuestionKind, double>{};
    final total = <QuestionKind, int>{};
    for (final session in sessions) {
      for (final outcome in session.outcomes) {
        total[outcome.kind] = (total[outcome.kind] ?? 0) + 1;
        earned[outcome.kind] = (earned[outcome.kind] ?? 0) + outcome.credit;
      }
    }
    return {
      for (final entry in total.entries)
        entry.key: ((earned[entry.key]! / entry.value) * 100).round(),
    };
  }

  static int averageScore(List<RecallSessionResult> sessions) {
    if (sessions.isEmpty) return 0;
    final sum = sessions.fold<int>(0, (total, s) => total + s.score);
    return (sum / sessions.length).round();
  }

  /// [sessions] must be newest first.
  static List<String> insights(List<RecallSessionResult> sessions) {
    final out = <String>[];
    if (sessions.isEmpty) return out;

    if (sessions.length >= 2) {
      final delta = sessions[0].score - sessions[1].score;
      if (delta >= 5) {
        out.add('Improving: the latest session is $delta points higher than the previous one.');
      } else if (delta <= -5) {
        out.add('The latest session was ${-delta} points lower than the previous one. A calmer time of day may help.');
      } else {
        out.add('Performance is steady compared with the previous session.');
      }
    }

    final byKind = accuracyByKind(sessions).entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    if (byKind.isNotEmpty) {
      final weakest = byKind.first;
      final strongest = byKind.last;
      if (strongest.value >= 80) {
        out.add('Strength: ${kindLabel(strongest.key)} (${strongest.value}%).');
      }
      if (weakest.value < 70 && weakest.key != strongest.key) {
        out.add('Needs practice: ${kindLabel(weakest.key)} (${weakest.value}%). Add more tagged photos for this area.');
      }
    }

    var questionCount = 0;
    var hintCount = 0;
    var overconfident = 0;
    for (final session in sessions) {
      for (final outcome in session.outcomes) {
        questionCount++;
        if (outcome.usedHint) hintCount++;
        if (outcome.selfReport == 'yes' && !outcome.correct) overconfident++;
      }
    }
    if (questionCount > 0 && hintCount / questionCount > 0.4) {
      out.add('Hints were needed often. Consider easier photos with familiar faces.');
    }
    if (overconfident >= 2) {
      out.add('Sometimes says "Yes, I remember" but picks a different answer. Gentle reminiscence with the photo can help.');
    }
    return out;
  }
}
