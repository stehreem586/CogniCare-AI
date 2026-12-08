import '../data/models/emotion_models.dart';

/// On-device text emotion analyser (Module 2, FE-1 fallback).
///
/// The transformer models on the emotion service are far more accurate; this
/// lexicon analyser keeps check-ins working with no connection. It handles
/// negation ("not happy"), intensifiers ("very"), contrast ("..., but I'm
/// scared") and the dementia-specific disorientation phrases the server also
/// detects ("where am I", "who are you").
class TextEmotionAnalyzer {
  const TextEmotionAnalyzer();

  static final RegExp _token = RegExp(r"[a-z']+|[\u{1F300}-\u{1FAFF}☀-➿]", unicode: true);

  static const Map<String, Map<EmotionState, double>> _lexicon = {
    // happy
    'happy': {EmotionState.happy: 1}, 'glad': {EmotionState.happy: 1},
    'joy': {EmotionState.happy: 1}, 'joyful': {EmotionState.happy: 1},
    'great': {EmotionState.happy: 0.8}, 'good': {EmotionState.happy: 0.6, EmotionState.calm: 0.4},
    'wonderful': {EmotionState.happy: 1}, 'lovely': {EmotionState.happy: 0.9},
    'love': {EmotionState.happy: 0.9}, 'loved': {EmotionState.happy: 0.9},
    'enjoy': {EmotionState.happy: 0.9}, 'enjoyed': {EmotionState.happy: 0.9},
    'fun': {EmotionState.happy: 0.9}, 'excited': {EmotionState.happy: 1},
    'cheerful': {EmotionState.happy: 1}, 'delighted': {EmotionState.happy: 1},
    'grateful': {EmotionState.happy: 0.9}, 'thankful': {EmotionState.happy: 0.9},
    'smile': {EmotionState.happy: 0.8}, 'smiling': {EmotionState.happy: 0.8},
    'laugh': {EmotionState.happy: 0.9}, 'laughed': {EmotionState.happy: 0.9},
    'nice': {EmotionState.happy: 0.7}, 'beautiful': {EmotionState.happy: 0.8},
    'amazing': {EmotionState.happy: 1}, 'fantastic': {EmotionState.happy: 1},
    'pleased': {EmotionState.happy: 0.9}, 'proud': {EmotionState.happy: 0.8},
    'visit': {EmotionState.happy: 0.3}, 'visited': {EmotionState.happy: 0.4},
    '😊': {EmotionState.happy: 1}, '😀': {EmotionState.happy: 1},
    '😄': {EmotionState.happy: 1}, '🙂': {EmotionState.happy: 0.7},
    '❤': {EmotionState.happy: 0.9},
    // calm
    'calm': {EmotionState.calm: 1}, 'relaxed': {EmotionState.calm: 1},
    'peaceful': {EmotionState.calm: 1}, 'fine': {EmotionState.calm: 0.8},
    'okay': {EmotionState.calm: 0.8}, 'ok': {EmotionState.calm: 0.8},
    'rested': {EmotionState.calm: 0.9}, 'comfortable': {EmotionState.calm: 0.9},
    'quiet': {EmotionState.calm: 0.6}, 'safe': {EmotionState.calm: 0.8},
    'content': {EmotionState.calm: 0.8, EmotionState.happy: 0.2},
    'alright': {EmotionState.calm: 0.8}, 'steady': {EmotionState.calm: 0.7},
    'well': {EmotionState.calm: 0.4}, 'normal': {EmotionState.calm: 0.6},
    'slept': {EmotionState.calm: 0.4}, '😌': {EmotionState.calm: 1},
    // sad
    'sad': {EmotionState.sad: 1}, 'unhappy': {EmotionState.sad: 1},
    'down': {EmotionState.sad: 0.6}, 'depressed': {EmotionState.sad: 1},
    'lonely': {EmotionState.sad: 1}, 'alone': {EmotionState.sad: 0.7},
    'miss': {EmotionState.sad: 0.8}, 'missing': {EmotionState.sad: 0.7},
    'cry': {EmotionState.sad: 1}, 'crying': {EmotionState.sad: 1},
    'cried': {EmotionState.sad: 1}, 'tears': {EmotionState.sad: 0.9},
    'tired': {EmotionState.sad: 0.5, EmotionState.calm: 0.2},
    'exhausted': {EmotionState.sad: 0.6}, 'hopeless': {EmotionState.sad: 1},
    'empty': {EmotionState.sad: 0.8}, 'grief': {EmotionState.sad: 1},
    'lost': {EmotionState.sad: 0.4, EmotionState.confused: 0.6},
    'hurt': {EmotionState.sad: 0.7, EmotionState.angry: 0.3},
    'pain': {EmotionState.sad: 0.7}, 'bad': {EmotionState.sad: 0.6, EmotionState.angry: 0.2},
    'awful': {EmotionState.sad: 0.7, EmotionState.angry: 0.3},
    'terrible': {EmotionState.sad: 0.7, EmotionState.anxious: 0.3},
    'useless': {EmotionState.sad: 0.9}, 'sorry': {EmotionState.sad: 0.6},
    'died': {EmotionState.sad: 0.9}, 'passed': {EmotionState.sad: 0.3},
    'nobody': {EmotionState.sad: 0.6}, 'bored': {EmotionState.sad: 0.5},
    '😢': {EmotionState.sad: 1}, '😭': {EmotionState.sad: 1},
    '☹': {EmotionState.sad: 0.9}, '🙁': {EmotionState.sad: 0.8},
    // angry
    'angry': {EmotionState.angry: 1}, 'mad': {EmotionState.angry: 1},
    'furious': {EmotionState.angry: 1}, 'annoyed': {EmotionState.angry: 0.9},
    'irritated': {EmotionState.angry: 0.9}, 'frustrated': {EmotionState.angry: 0.8, EmotionState.sad: 0.2},
    'hate': {EmotionState.angry: 1}, 'upset': {EmotionState.angry: 0.5, EmotionState.sad: 0.5},
    'shout': {EmotionState.angry: 0.9}, 'shouting': {EmotionState.angry: 0.9},
    'yelled': {EmotionState.angry: 0.9}, 'stupid': {EmotionState.angry: 0.8},
    'leave': {EmotionState.angry: 0.3}, 'stop': {EmotionState.angry: 0.4},
    'fed': {EmotionState.angry: 0.5}, 'enough': {EmotionState.angry: 0.3},
    'stole': {EmotionState.angry: 0.6, EmotionState.anxious: 0.4},
    'stealing': {EmotionState.angry: 0.5, EmotionState.anxious: 0.5},
    '😠': {EmotionState.angry: 1}, '😡': {EmotionState.angry: 1},
    // anxious
    'anxious': {EmotionState.anxious: 1}, 'worried': {EmotionState.anxious: 1},
    'worry': {EmotionState.anxious: 0.9}, 'scared': {EmotionState.anxious: 1},
    'afraid': {EmotionState.anxious: 1}, 'frightened': {EmotionState.anxious: 1},
    'nervous': {EmotionState.anxious: 1}, 'stressed': {EmotionState.anxious: 1},
    'stress': {EmotionState.anxious: 0.9}, 'panic': {EmotionState.anxious: 1},
    'fear': {EmotionState.anxious: 1}, 'tense': {EmotionState.anxious: 0.9},
    'restless': {EmotionState.anxious: 0.9}, 'uneasy': {EmotionState.anxious: 0.9},
    'overwhelmed': {EmotionState.anxious: 0.8, EmotionState.sad: 0.2},
    'danger': {EmotionState.anxious: 0.9}, 'unsafe': {EmotionState.anxious: 1},
    'shaking': {EmotionState.anxious: 0.8}, 'trouble': {EmotionState.anxious: 0.5},
    '😟': {EmotionState.anxious: 1}, '😰': {EmotionState.anxious: 1},
    '😨': {EmotionState.anxious: 1},
    // confused
    'confused': {EmotionState.confused: 1}, 'confusing': {EmotionState.confused: 0.9},
    'muddled': {EmotionState.confused: 1}, 'forgot': {EmotionState.confused: 0.8},
    'forget': {EmotionState.confused: 0.7}, 'forgetting': {EmotionState.confused: 0.8},
    'remember': {EmotionState.confused: 0.3}, 'strange': {EmotionState.confused: 0.6},
    'unfamiliar': {EmotionState.confused: 0.9}, 'puzzled': {EmotionState.confused: 1},
    'disoriented': {EmotionState.confused: 1}, 'why': {EmotionState.confused: 0.2},
    '😕': {EmotionState.confused: 1}, '🤔': {EmotionState.confused: 0.7},
  };

  static const Set<String> _negators = {
    'not', 'no', 'never', "don't", 'dont', "didn't", 'didnt', "isn't",
    "wasn't", "can't", 'cant', 'cannot', "won't", 'nothing', 'hardly',
    "aren't", "doesn't", 'without', "ain't", "haven't",
  };

  static const Map<String, double> _intensifiers = {
    'very': 1.5, 'so': 1.4, 'really': 1.4, 'extremely': 1.8, 'too': 1.3,
    'quite': 1.2, 'totally': 1.5, 'completely': 1.5, 'awfully': 1.6,
    'bit': 0.6, 'little': 0.6, 'slightly': 0.6, 'somewhat': 0.7,
  };

  static final List<RegExp> _confusionPhrases = [
    r"\bwhere am i\b",
    r"\bwhere (is|are) (my|the)\b",
    r"\bwhat (day|year|month|time) is it\b",
    r"\bwhat is (today|happening|going on)\b",
    r"\bwhat'?s (happening|going on)\b",
    r"\bwho are you\b",
    r"\bwho (is|was) (this|that|he|she)\b",
    r"\bi (do not|don'?t|can'?t|cannot) (remember|recall|recognise|recognize)\b",
    r"\bi (do not|don'?t) know (where|what|who|how)\b",
    r"\bi (do not|don'?t) understand\b",
    r"\bi'?ve forgotten\b",
    r"\bcan'?t find (my|the)\b",
    r"\bhow did i get here\b",
    r"\bwhy am i here\b",
    r"\bi want to go home\b",
    r"\bnothing makes sense\b",
  ].map((p) => RegExp(p, caseSensitive: false)).toList();

  static final List<RegExp> _distressPhrases = [
    r"\bsomething (bad|terrible) (is going to|will) happen\b",
    r"\bsomeone (is|was) (in|in my|stealing|taking)\b",
    r"\bi can'?t (breathe|calm down|stop worrying)\b",
    r"\bhelp me\b",
  ].map((p) => RegExp(p, caseSensitive: false)).toList();

  /// What a negated word means. "Not happy" reads as low mood, "not calm" as
  /// unsettled, and a negated negative ("not worried") as calm.
  static Map<EmotionState, double> _negate(EmotionState state) =>
      switch (state) {
        EmotionState.happy => {EmotionState.sad: 0.7, EmotionState.calm: 0.3},
        EmotionState.calm => {EmotionState.anxious: 0.7, EmotionState.sad: 0.3},
        _ => {EmotionState.calm: 0.8},
      };

  ModalityEmotion analyze(String input) {
    final text = input.replaceAll('’', "'").trim();
    if (text.isEmpty) {
      return ModalityEmotion.unavailable(
        EmotionModality.text,
        'No text was provided.',
      );
    }
    final lower = text.toLowerCase();
    final tokens = _token.allMatches(lower).map((m) => m.group(0)!).toList();
    if (tokens.isEmpty) {
      return ModalityEmotion.unavailable(
        EmotionModality.text,
        'The text has no words to analyse.',
      );
    }

    final scores = {for (final s in EmotionState.values) s: 0.0};
    var matched = 0;
    // Words after "but"/"however" outweigh what came before.
    var clauseWeight = 1.0;
    for (var i = 0; i < tokens.length; i++) {
      final token = tokens[i];
      if (token == 'but' || token == 'however' || token == 'though') {
        clauseWeight = 1.6;
        continue;
      }
      final entry = _lexicon[token];
      if (entry == null) continue;

      var negated = false;
      var intensity = 1.0;
      for (var j = i - 1; j >= 0 && j >= i - 3; j--) {
        final previous = tokens[j];
        if (_negators.contains(previous)) negated = !negated;
        intensity *= _intensifiers[previous] ?? 1.0;
      }
      // "I can't remember" is confusion, not a negated memory.
      if (negated && token == 'remember') {
        negated = false;
        intensity *= 2.5;
      }
      matched++;
      entry.forEach((state, weight) {
        if (negated) {
          _negate(state).forEach((target, share) {
            scores[target] = scores[target]! + weight * share * intensity * clauseWeight * 0.8;
          });
        } else {
          scores[state] = scores[state]! + weight * intensity * clauseWeight;
        }
      });
    }

    final confusionHits = _confusionPhrases.where((r) => r.hasMatch(lower)).length;
    final distressHits = _distressPhrases.where((r) => r.hasMatch(lower)).length;
    scores[EmotionState.confused] =
        scores[EmotionState.confused]! + 2.2 * confusionHits;
    scores[EmotionState.anxious] =
        scores[EmotionState.anxious]! + 1.8 * distressHits;
    if (lower.contains('?') && confusionHits > 0) {
      scores[EmotionState.confused] = scores[EmotionState.confused]! + 0.5;
    }

    final evidence = scores.values.fold<double>(0, (a, b) => a + b);
    // With no emotional words, the best guess is calm, with low confidence.
    final smoothed = {
      for (final s in EmotionState.values)
        s: scores[s]! + (s == EmotionState.calm ? 0.35 : 0.12),
    };
    final distribution = normalizeDistribution(smoothed);

    var quality = 0.45 + 0.08 * tokens.length;
    if (quality > 1) quality = 1;
    if (evidence == 0) quality *= 0.5;
    // A word list is less reliable than the server models.
    quality *= 0.8;

    return ModalityEmotion(
      modality: EmotionModality.text,
      available: true,
      distribution: distribution,
      quality: quality,
      notes: [
        if (matched == 0 && confusionHits == 0 && distressHits == 0)
          'No clear feeling words were found.',
      ],
    );
  }
}
