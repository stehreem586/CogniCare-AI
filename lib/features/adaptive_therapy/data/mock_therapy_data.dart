import 'models/therapy_models.dart';
export 'models/therapy_models.dart';

/// Therapy activity catalogue and tips (Module 5).
class WellnessTip {
  const WellnessTip({
    required this.title,
    required this.body,
    required this.category,
    required this.iconKind,
  });

  final String title;
  final String body;
  final String category;
  final TipIconKind iconKind;
}

enum TipIconKind { water, sleep, move }

class MockTherapyCatalog {
  MockTherapyCatalog._();

  static const breathing = TherapyActivity(
    id: 'breathing',
    title: 'Deep Breathing Exercise',
    category: 'Relaxation',
    durationLabel: '5 min',
    description:
        'This breathing exercise helps calm your mind, reduce stress and improve focus.',
    benefits: ['Reduces anxiety', 'Improves focus', 'Supports better sleep'],
    iconKind: TherapyIconKind.leaf,
  );

  static const cognitiveGame = TherapyActivity(
    id: 'cognitive_game',
    title: 'Memory Match Game',
    category: 'Cognitive game',
    durationLabel: '5 min',
    description:
        'Match the pairs of cards. It trains short-term memory and attention.',
    benefits: ['Trains memory', 'Improves attention', 'Fun to play'],
    iconKind: TherapyIconKind.games,
  );

  static const reminiscence = TherapyActivity(
    id: 'reminiscence',
    title: 'Happy Memory Exercise',
    category: 'Reminiscence',
    durationLabel: '4 min',
    description:
        'Look at a calm scene for a moment, then answer a few gentle '
        'questions about it.',
    benefits: ['Lifts the mood', 'Gentle recall practice', 'Calming'],
    iconKind: TherapyIconKind.reminiscence,
  );

  static const mindfulness = TherapyActivity(
    id: 'grounding',
    title: '5-4-3-2-1 Grounding',
    category: 'Mindfulness',
    durationLabel: '4 min',
    description:
        'Notice what you can see, touch, hear, smell and taste around you. '
        'It brings the mind gently back to the present moment.',
    benefits: ['Eases worry', 'Brings calm focus', 'Can be done anywhere'],
    iconKind: TherapyIconKind.mindfulness,
  );

  static const routine = TherapyActivity(
    id: 'daily-routine',
    title: 'My Daily Routine',
    category: 'Routine',
    durationLabel: '3 min',
    description:
        'Tick off the healthy habits you have done today. A steady routine '
        'supports memory, sleep and mood.',
    benefits: [
      'Builds healthy habits',
      'Gives the day structure',
      'Shows progress',
    ],
    iconKind: TherapyIconKind.routine,
  );

  /// Every activity a patient can open, by id.
  static const all = [
    breathing,
    mindfulness,
    cognitiveGame,
    reminiscence,
    routine,
  ];

  static TherapyActivity? byId(String? id) {
    for (final a in all) {
      if (a.id == id) return a;
    }
    return null;
  }

  static const types = [
    TherapyTypeItem(
      title: 'Relaxation Exercises',
      subtitle: 'Reduce stress and feel calmer',
      iconKind: TherapyIconKind.leaf,
      routeName: TherapyRouteNames.activityDetail,
      activityId: 'breathing',
    ),
    TherapyTypeItem(
      title: 'Cognitive Games',
      subtitle: 'Improve focus and memory',
      iconKind: TherapyIconKind.games,
      routeName: TherapyRouteNames.cognitiveGame,
    ),
    TherapyTypeItem(
      title: 'Mindfulness Activities',
      subtitle: 'Stay present and positive',
      iconKind: TherapyIconKind.mindfulness,
      routeName: TherapyRouteNames.activityDetail,
      activityId: 'grounding',
    ),
    TherapyTypeItem(
      title: 'Life Story Reminiscence',
      subtitle: 'Recall happy memories',
      iconKind: TherapyIconKind.reminiscence,
      routeName: TherapyRouteNames.memoryExercise,
    ),
    TherapyTypeItem(
      title: 'Daily Routine Support',
      subtitle: 'Build healthy habits',
      iconKind: TherapyIconKind.routine,
      routeName: TherapyRouteNames.activityDetail,
      activityId: 'daily-routine',
    ),
  ];

  static const tips = [
    WellnessTip(
      title: 'Stay Hydrated',
      body: 'Drink water regularly to keep your mind and body healthy.',
      category: 'Health',
      iconKind: TipIconKind.water,
    ),
    WellnessTip(
      title: 'Get Enough Sleep',
      body: 'Good sleep improves memory and mood.',
      category: 'Sleep',
      iconKind: TipIconKind.sleep,
    ),
    WellnessTip(
      title: 'Keep Moving',
      body: 'Light exercise boosts your energy and happiness.',
      category: 'Mood',
      iconKind: TipIconKind.move,
    ),
  ];
}

class TherapyRouteNames {
  TherapyRouteNames._();

  // Registered in AppRoutes (lib/app/routes.dart); patient-only.
  static const String shell = '/therapy';
  static const String types = '/therapy/types';
  static const String relaxation = '/therapy/relaxation';
  static const String cognitiveGame = '/therapy/cognitive-game';
  static const String memoryExercise = '/therapy/memory-exercise';
  static const String wellness = '/therapy/wellness';
  static const String activityDetail = '/therapy/activity';
  static const String mindfulness = '/therapy/mindfulness';
  static const String routine = '/therapy/routine';

  /// The page that runs [activity] (after its detail page, if it has one).
  static String runnerFor(TherapyActivity activity) => switch (activity.id) {
    'grounding' => mindfulness,
    'daily-routine' => routine,
    'cognitive_game' || 'card-matching' => cognitiveGame,
    'reminiscence' || 'park-scene-recall' => memoryExercise,
    _ => relaxation,
  };
  static const String activityComplete = '/therapy/complete';
}
