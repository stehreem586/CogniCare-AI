import 'dart:math';
import '../models/memory_model.dart';
import '../models/recall_prompt_model.dart';
import 'recall_session_service.dart';

class RecallPromptService {
  /// One instance per screen: prompts belong to one patient and must never
  /// be shared between patients (Module 4 data isolation).
  RecallPromptService();

  List<RecallPromptModel> _prompts = [];

  // The caregiver's chosen daily time; app-wide preference (not patient data).
  static String _smartScheduleTime = '5:00 PM';
  String get smartScheduleTime => _smartScheduleTime;
  set smartScheduleTime(String value) => _smartScheduleTime = value;

  List<RecallPromptModel> get prompts => List.unmodifiable(_prompts);

  /// Initializes seeded prompts matching design mockup (media_1795109518619_1f82d867.jpg)
  void initializeWithDefaults() {
    _prompts = [
      RecallPromptModel(
        id: 'prompt_1',
        memoryId: 'mem_1',
        memoryTitle: "Eid at Nani's house",
        illustrationKey: 'eid_house',
        question: 'Do you remember who made sheer khurma on Eid morning?',
        difficulty: 'Easy',
        scheduledTime: smartScheduleTime,
        status: 'pending',
        targetEntity: "Nani",
        suggestedAnswers: ['Nani', 'Ayesha', 'Ammi', 'Auntie'],
        createdAt: DateTime.now().subtract(const Duration(hours: 2)),
      ),
      RecallPromptModel(
        id: 'prompt_2',
        memoryId: 'mem_2',
        memoryTitle: 'Lahore Fort',
        illustrationKey: 'lahore_fort',
        question: 'Which city did you visit with Ayesha?',
        difficulty: 'Medium',
        scheduledTime: smartScheduleTime,
        status: 'pending',
        targetEntity: 'Lahore',
        suggestedAnswers: ['Lahore', 'Karachi', 'Islamabad', 'Murree'],
        createdAt: DateTime.now().subtract(const Duration(hours: 4)),
      ),
      RecallPromptModel(
        id: 'prompt_3',
        memoryId: 'mem_5',
        memoryTitle: 'Wedding day',
        illustrationKey: 'wedding',
        question: 'What colour was your wedding sherwani?',
        difficulty: 'Medium',
        scheduledTime: smartScheduleTime,
        status: 'pending',
        targetEntity: 'Wedding',
        suggestedAnswers: [
          'Off-white / Gold',
          'Navy Blue',
          'Black',
          'Emerald Green',
        ],
        createdAt: DateTime.now().subtract(const Duration(hours: 6)),
      ),
    ];
  }

  /// Detects old fabricated prompt templates that asked about unentered facts.
  static bool isLegacyInvalidQuestion(String question) {
    final lower = question.toLowerCase();
    return lower.contains('favorite dish that was cooked') ||
        lower.contains('loved laughing about') ||
        lower.contains("teacher's name on your first day") ||
        lower.contains('weather like when you visited') ||
        lower.contains('journey you took to get to') ||
        (lower.contains('can you remember when ') &&
            lower.contains(' visited you in '));
  }

  List<_PromptCandidate> _candidatesForMemory(
    MemoryModel memory, {
    required List<MemoryModel> allMemories,
    required Random random,
  }) {
    final peoplePool = allMemories.expand((m) => m.taggedPeople).toList();
    final placePool = allMemories.map((m) => m.place).toList();
    final titlePool = allMemories.map((m) => m.title).toList();

    final title = memory.title.trim();
    final place = memory.place.trim();
    final era = memory.era.trim();
    final titleIncludesPlace =
        title.isNotEmpty &&
        place.isNotEmpty &&
        title.toLowerCase().contains(place.toLowerCase());
    final candidates = <_PromptCandidate>[];

    if (memory.taggedPeople.isNotEmpty) {
      for (final rawPerson in memory.taggedPeople) {
        final person = rawPerson.trim();
        if (person.isEmpty) continue;
        final question = place.isNotEmpty && !titleIncludesPlace && title.isNotEmpty
            ? 'Who was with you during "$title" in $place?'
            : (title.isNotEmpty
                  ? 'Who was with you during "$title"?'
                  : 'Who is in this memory photo?');
        candidates.add(
          _PromptCandidate(
            memory: memory,
            question: question,
            difficulty: 'Easy',
            target: person,
            suggestedAnswers: RecallSessionService.buildOptions(
              correct: person,
              pool: peoplePool,
              exclude: memory.taggedPeople.toSet(),
              fallback: RecallSessionService.fallbackNames,
              random: random,
            ),
          ),
        );
      }
    }

    if (place.isNotEmpty && !titleIncludesPlace) {
      final question = title.isNotEmpty
          ? 'Where did "$title" take place?'
          : 'Where was this memory photo taken?';
      candidates.add(
        _PromptCandidate(
          memory: memory,
          question: question,
          difficulty: 'Medium',
          target: place,
          suggestedAnswers: RecallSessionService.buildOptions(
            correct: place,
            pool: placePool,
            exclude: {place},
            fallback: RecallSessionService.fallbackPlaces,
            random: random,
          ),
        ),
      );
    }

    if (title.isNotEmpty) {
      candidates.add(
        _PromptCandidate(
          memory: memory,
          question: 'What event is shown in this memory photo?',
          difficulty: 'Medium',
          target: title,
          suggestedAnswers: RecallSessionService.buildOptions(
            correct: title,
            pool: titlePool,
            exclude: {title},
            fallback: RecallSessionService.fallbackEvents,
            random: random,
          ),
        ),
      );
    }

    if (RecallSessionService.lifeStages.contains(era) && title.isNotEmpty) {
      candidates.add(
        _PromptCandidate(
          memory: memory,
          question: 'Which stage of life was "$title" from?',
          difficulty: 'Medium',
          target: era,
          suggestedAnswers: [...RecallSessionService.lifeStages]
            ..shuffle(random),
        ),
      );
    }

    return candidates;
  }

  RecallPromptModel _materializeCandidate(
    _PromptCandidate candidate, {
    String? id,
  }) {
    final m = candidate.memory;
    return RecallPromptModel(
      id: id ?? 'prompt_${DateTime.now().microsecondsSinceEpoch}',
      memoryId: m.id,
      memoryTitle: m.title,
      illustrationKey: m.illustrationKey,
      localImagePath: m.localImagePath,
      photoBase64: m.photoBase64,
      photoUrl: m.photoUrl,
      question: candidate.question,
      difficulty: candidate.difficulty,
      scheduledTime: smartScheduleTime,
      targetEntity: candidate.target,
      suggestedAnswers: candidate.suggestedAnswers,
      createdAt: DateTime.now(),
    );
  }

  /// Generates a factual, unambiguous recall prompt strictly from the
  /// caregiver-entered data in [memories], with same-category answer options.
  RecallPromptModel generatePromptFromMemories(
    List<MemoryModel> memories, {
    Random? random,
  }) {
    if (memories.isEmpty) {
      final fallback = RecallPromptModel(
        id: 'prompt_${DateTime.now().millisecondsSinceEpoch}',
        memoryId: 'mem_default',
        memoryTitle: 'Family memories',
        illustrationKey: 'eid_house',
        question: 'Which stage of life do you remember most fondly?',
        difficulty: 'Easy',
        scheduledTime: smartScheduleTime,
        targetEntity: 'Childhood',
        suggestedAnswers: const ['Childhood', 'Adulthood', 'Recent'],
        createdAt: DateTime.now(),
      );
      _prompts.insert(0, fallback);
      return fallback;
    }

    final rng = random ?? Random();
    final allCandidates = <_PromptCandidate>[
      for (final memory in memories)
        ..._candidatesForMemory(memory, allMemories: memories, random: rng),
    ];

    if (allCandidates.isEmpty) {
      return generatePromptFromMemories(const [], random: rng);
    }

    final existingKeys = _prompts
        .map((p) => '${p.memoryId}::${p.question.trim().toLowerCase()}')
        .toSet();
    final unseen = allCandidates
        .where(
          (c) => !existingKeys.contains(
            '${c.memory.id}::${c.question.trim().toLowerCase()}',
          ),
        )
        .toList();
    if (unseen.isEmpty) {
      // Every question for these memories is already listed: bring one back
      // to the top instead of adding a duplicate.
      final again = _prompts.removeAt(rng.nextInt(_prompts.length));
      _prompts.insert(0, again);
      return again;
    }
    final chosen = unseen[rng.nextInt(unseen.length)];

    final newPrompt = _materializeCandidate(chosen);
    _prompts.insert(0, newPrompt);
    return newPrompt;
  }

  /// Removes every prompt (used when loading a different patient).
  void clear() => _prompts = [];

  /// Replaces the in-memory list with prompts loaded from Firestore.
  /// Duplicates (same memory and question, e.g. saved by older versions)
  /// are dropped, keeping the first one.
  void replaceAll(List<RecallPromptModel> items) {
    final seen = <String>{};
    _prompts = [
      for (final p in items)
        if (seen.add('${p.memoryId}::${p.question.trim().toLowerCase()}')) p,
    ];
  }

  /// Builds one accurate prompt for a specific [memory] using [allMemories] for
  /// same-category distractors.
  RecallPromptModel promptForMemory(
    MemoryModel memory, {
    List<MemoryModel>? allMemories,
    Random? random,
  }) {
    final rng = random ?? Random();
    final candidates = _candidatesForMemory(
      memory,
      allMemories: allMemories ?? [memory],
      random: rng,
    );
    if (candidates.isNotEmpty) {
      return _materializeCandidate(
        candidates.first,
        id: 'prompt_${memory.id}_${rng.nextInt(99999)}',
      );
    }
    final title = memory.title.trim();
    return RecallPromptModel(
      id: 'prompt_${memory.id}_${rng.nextInt(99999)}',
      memoryId: memory.id,
      memoryTitle: memory.title,
      illustrationKey: memory.illustrationKey,
      localImagePath: memory.localImagePath,
      photoBase64: memory.photoBase64,
      photoUrl: memory.photoUrl,
      question: title.isNotEmpty
          ? 'What event is shown in this memory photo?'
          : 'Which stage of life is this memory from?',
      difficulty: 'Medium',
      scheduledTime: smartScheduleTime,
      targetEntity: title.isNotEmpty ? title : memory.era,
      suggestedAnswers: title.isNotEmpty
          ? RecallSessionService.buildOptions(
              correct: title,
              pool: (allMemories ?? [memory]).map((m) => m.title),
              exclude: {title},
              fallback: RecallSessionService.fallbackEvents,
              random: rng,
            )
          : RecallSessionService.lifeStages,
      createdAt: DateTime.now(),
    );
  }

  /// Starter prompts built from the patient's REAL memories (never demo data).
  List<RecallPromptModel> seedFromMemories(
    List<MemoryModel> memories, {
    List<RecallPromptModel> existing = const [],
    int minCount = 3,
  }) {
    final result = [...existing];
    final used = existing.map((p) => p.memoryId).toSet();
    for (final memory in memories) {
      if (result.length >= minCount) break;
      if (used.contains(memory.id)) continue;
      result.add(promptForMemory(memory, allMemories: memories));
      used.add(memory.id);
    }
    return result;
  }

  void updatePrompt(RecallPromptModel prompt) {
    final idx = _prompts.indexWhere((p) => p.id == prompt.id);
    if (idx >= 0) {
      _prompts[idx] = prompt;
    } else {
      _prompts.insert(0, prompt);
    }
  }

  void removePrompt(String promptId) {
    _prompts.removeWhere((p) => p.id == promptId);
  }

  void sendPrompt(String promptId) {
    final idx = _prompts.indexWhere((p) => p.id == promptId);
    if (idx >= 0) {
      _prompts[idx] = _prompts[idx].copyWith(status: 'sent');
    }
  }
}

class _PromptCandidate {
  const _PromptCandidate({
    required this.memory,
    required this.question,
    required this.difficulty,
    required this.target,
    required this.suggestedAnswers,
  });

  final MemoryModel memory;
  final String question;
  final String difficulty;
  final String target;
  final List<String> suggestedAnswers;
}
