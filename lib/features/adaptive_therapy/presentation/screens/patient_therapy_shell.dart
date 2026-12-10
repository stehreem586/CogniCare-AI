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
  const PatientTherapyShell({super.key, this.activities, this.recommendation});

  final List<TherapyActivity>? activities;

  /// Fixed suggestion (tests). Null: loaded from the patient's mood.
  final MoodRecommendation? recommendation;

  @override
  State<PatientTherapyShell> createState() => _PatientTherapyShellState();
}

class _PatientTherapyShellState extends State<PatientTherapyShell> {
  late Future<TherapyOverview> _overview;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final fixed = widget.recommendation;
    // The patient's own page speaks to them as "you".
    _overview = fixed != null
        ? Future.value(TherapyOverview(recommendation: fixed))
        : TherapyOverview.load(
            AuthStateService.instance.currentFirebaseUser?.uid,
          );
  }

  /// Opens an activity; back on this page, the suggestion and week are
  /// refreshed (the activity may have been finished).
  Future<void> _go(String route, {Object? args}) async {
    await AppNavigator.push(context, route, args: args);
    if (!mounted || widget.recommendation != null) return;
    setState(_load);
  }

  @override
  Widget build(BuildContext context) {
    return TherapyPage(
      child: SafeArea(
        child: Column(
          children: [
            const AppPageHeader(title: 'Therapy activities'),
            Expanded(
              child: FutureBuilder<TherapyOverview>(
                future: _overview,
                builder: (context, snapshot) {
                  final overview = snapshot.data;
                  if (overview == null) return const AppLoadingView();
                  final rec = overview.recommendation;
                  return RecommendationHomeScreen(
                    activities: widget.activities,
                    recommendedActivity: rec.activity,
                    reason: rec.reason,
                    moodEmoji: rec.mood?.emoji,
                    onStartRecommended: () =>
                        _go(rec.route, args: rec.activity),
                    onOpenTypes: () => _go(TherapyRouteNames.types),
                    onOpenWellness: () => _go(TherapyRouteNames.wellness),
                    onOpenCognitive: () => _go(TherapyRouteNames.cognitiveGame),
                    onOpenMemory: () => _go(TherapyRouteNames.memoryExercise),
                    sessions: widget.recommendation != null
                        ? null
                        : overview.sessions,
                    savedActivities: overview.savedActivities,
                    onOpenActivity: (a) =>
                        _go(TherapyRouteNames.activityDetail, args: a),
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
