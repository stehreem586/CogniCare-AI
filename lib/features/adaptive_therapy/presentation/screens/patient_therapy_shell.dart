import 'package:flutter/material.dart';

import '../../../../app/app_navigator.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../services/auth_state_service.dart';
import '../../data/mock_therapy_data.dart';
import '../../data/therapy_recommender.dart';
import '../widgets/therapy_common.dart';
import 'recommendation_home_screen.dart';

/// The patient's therapy page (Module 5): today's suggestion, chosen from the
/// latest mood check-in, and the other activity types.
class PatientTherapyShell extends StatefulWidget {
  const PatientTherapyShell({
    super.key,
    this.activities,
    this.recommendation,
  });

  final List<TherapyActivity>? activities;

  /// Fixed suggestion (tests). Null: loaded from the patient's mood.
  final MoodRecommendation? recommendation;

  @override
  State<PatientTherapyShell> createState() => _PatientTherapyShellState();
}

class _PatientTherapyShellState extends State<PatientTherapyShell> {
  late Future<MoodRecommendation> _recommendation;

  @override
  void initState() {
    super.initState();
    final fixed = widget.recommendation;
    if (fixed != null) {
      _recommendation = Future.value(fixed);
    } else {
      // The patient's own page speaks to them as "you".
      _recommendation = TherapyRecommender.load(
        AuthStateService.instance.currentFirebaseUser?.uid,
      );
    }
  }

  void _go(String route, {Object? args}) =>
      AppNavigator.push(context, route, args: args);

  @override
  Widget build(BuildContext context) {
    return TherapyPage(
      child: SafeArea(
        child: Column(
          children: [
            const AppPageHeader(title: 'Therapy activities'),
            Expanded(
              child: FutureBuilder<MoodRecommendation>(
                future: _recommendation,
                builder: (context, snapshot) {
                  final rec = snapshot.data;
                  if (rec == null) return const AppLoadingView();
                  return RecommendationHomeScreen(
                    activities: widget.activities,
                    recommendedActivity: rec.activity,
                    reason: rec.reason,
                    moodEmoji: rec.mood?.emoji,
                    onStartRecommended: () =>
                        _go(rec.route, args: rec.activity),
                    onOpenTypes: () => _go(TherapyRouteNames.types),
                    onOpenWellness: () => _go(TherapyRouteNames.wellness),
                    onOpenCognitive: () =>
                        _go(TherapyRouteNames.cognitiveGame),
                    onOpenMemory: () => _go(TherapyRouteNames.memoryExercise),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
