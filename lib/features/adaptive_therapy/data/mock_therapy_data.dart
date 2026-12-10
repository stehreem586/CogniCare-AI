import 'models/therapy_models.dart';
export 'models/therapy_models.dart';

/// Frontend-only mock content for Adaptive Therapy (Module 3).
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
    benefits: [
      'Reduces anxiety',
      'Improves focus',
      'Supports better sleep',
    ],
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

  static const types = [
    TherapyTypeItem(
      title: 'Relaxation Exercises',
      subtitle: 'Reduce stress and feel calmer',
      iconKind: TherapyIconKind.leaf,
      routeName: TherapyRouteNames.activityDetail,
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
  static const String activityComplete = '/therapy/complete';
}
