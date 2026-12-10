import 'package:flutter/material.dart';

import '../../../../app/app_navigator.dart';
import '../../../../app/routes.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_ui_kit.dart';
import '../../../emotion_analysis/data/models/emotion_models.dart';
import '../../../profile/data/models/user_profile.dart';
import '../../data/therapy_progress.dart';
import '../../data/therapy_recommender.dart';
import '../widgets/therapy_common.dart';
import '../widgets/therapy_progress_view.dart';

/// A caregiver's view of one patient's therapy (Module 5): the latest real
/// mood check-in and the activity the patient is being offered because of
/// it. Nothing here is sample data.
class CaregiverTherapyDashboardScreen extends StatefulWidget {
  const CaregiverTherapyDashboardScreen({
    super.key,
    required this.patient,
    required this.caregiverName,
    this.onViewDetails,
    this.latestMood,
    this.sessions,
  });

  /// Fixed activity history (tests). Null: loaded from Firestore.
  final Future<List<TherapySessionRecord>?>? sessions;

  final UserProfile patient;
  final String caregiverName;
  final VoidCallback? onViewDetails;

  /// Fixed check-in (tests). Null: loaded from Firestore.
  final Future<EmotionLogEntry?>? latestMood;

  @override
  State<CaregiverTherapyDashboardScreen> createState() =>
      _CaregiverTherapyDashboardScreenState();
}

class _CaregiverTherapyDashboardScreenState
    extends State<CaregiverTherapyDashboardScreen> {
  late final Future<EmotionLogEntry?> _latest =
      widget.latestMood ??
      TherapyRecommender.latestMood(
        widget.patient.uid,
        within: const Duration(days: 30),
      );

  late final Future<List<TherapySessionRecord>?> _sessions =
      widget.sessions ?? TherapyProgress.tryRecent(widget.patient.uid, days: 7);

  String get _first => AppFormat.firstName(widget.patient.name);

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: '$_first\'s therapy',
      body: FutureBuilder<EmotionLogEntry?>(
        future: _latest,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const AppLoadingView();
          }
          final entry = snapshot.data;
          final recent =
              entry != null &&
              DateTime.now().difference(entry.createdAt) <=
                  TherapyRecommender.moodValidFor;
          final rec = TherapyRecommender.forMood(
            recent ? entry.state : null,
            at: entry?.createdAt,
            patientName: _first,
          );
          return ListView(
            children: [
              const AppSectionTitle('Latest mood check-in'),
              const SizedBox(height: 10),
              TherapyCard(
                child: entry == null
                    ? const Text(
                        'No mood check-ins yet. They appear here after the '
                        'patient (or you, from their page) does one.',
                        style: TextStyle(
                          color: AppColors.textBody,
                          height: 1.4,
                        ),
                      )
                    : Row(
                        children: [
                          Text(
                            entry.state.emoji,
                            style: const TextStyle(fontSize: 40),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  entry.state.label,
                                  style: const TextStyle(
                                    color: AppColors.titleNavy,
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  '${(entry.confidence * 100).round()}% sure  •  '
                                  '${_when(entry.createdAt)}',
                                  style: const TextStyle(
                                    color: AppColors.textSubtle,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => AppNavigator.toPatient(
                    context,
                    AppRoutes.emotionHistory,
                    widget.patient,
                  ),
                  icon: const Icon(Icons.insights_rounded),
                  label: const Text('Mood history'),
                ),
              ),
              const SizedBox(height: 12),
              const AppSectionTitle('Suggested to the patient now'),
              const SizedBox(height: 10),
              TherapyCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TherapyIconBubble(kind: rec.activity.iconKind, size: 48),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            rec.activity.title,
                            style: const TextStyle(
                              color: AppColors.titleNavy,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${rec.activity.category}  •  '
                            '${rec.activity.durationLabel}',
                            style: const TextStyle(
                              color: AppColors.textSubtle,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            rec.reason,
                            style: const TextStyle(
                              color: AppColors.textBody,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // Shown only when the history can be read.
              FutureBuilder<List<TherapySessionRecord>?>(
                future: _sessions,
                builder: (context, snap) {
                  final list = snap.data;
                  if (list == null) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const AppSectionTitle('Activities in the last 7 days'),
                        const SizedBox(height: 10),
                        TherapyWeekSummary(
                          sessions: list,
                          maxItems: 5,
                          emptyText:
                              'No therapy activities in the last 7 days.',
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 20),
              OutlinedButton.icon(
                onPressed:
                    widget.onViewDetails ??
                    () => AppNavigator.toPatient(
                      context,
                      AppRoutes.assessmentReports,
                      widget.patient,
                    ),
                icon: const Icon(Icons.assignment_rounded),
                label: const Text('Check-up reports'),
              ),
            ],
          );
        },
      ),
    );
  }

  static String _when(DateTime at) {
    final local = at.toLocal();
    final now = DateTime.now();
    final days = DateTime(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime(local.year, local.month, local.day)).inDays;
    final time =
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
    if (days == 0) return 'today, $time';
    if (days == 1) return 'yesterday, $time';
    return '$days days ago';
  }
}
