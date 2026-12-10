import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';

import '../../data/mock_therapy_data.dart';
import '../../data/therapy_progress.dart';
import '../widgets/therapy_common.dart';
import '../widgets/therapy_progress_view.dart';

class RecommendationHomeScreen extends StatelessWidget {
  const RecommendationHomeScreen({
    super.key,
    required this.onOpenTypes,
    required this.onStartRecommended,
    required this.onOpenWellness,
    required this.onOpenCognitive,
    required this.onOpenMemory,
    this.activities,
    this.recommendedActivity,
    this.reason =
        'A gentle start for today. After a mood check-in, suggestions follow '
        'how you feel.',
    this.moodEmoji,
    this.sessions,
    this.savedActivities = const [],
    this.onOpenActivity,
  });

  /// Finished activities (newest first) for "This week"; null hides it.
  final List<TherapySessionRecord>? sessions;

  /// Activities the patient saved for later.
  final List<TherapyActivity> savedActivities;
  final ValueChanged<TherapyActivity>? onOpenActivity;

  final VoidCallback onOpenTypes;
  final VoidCallback onStartRecommended;
  final VoidCallback onOpenWellness;
  final VoidCallback onOpenCognitive;
  final VoidCallback onOpenMemory;
  final List<TherapyActivity>? activities;
  final TherapyActivity? recommendedActivity;

  /// Why [recommendedActivity] was chosen.
  final String reason;

  /// Emoji of the mood it was based on, if any.
  final String? moodEmoji;

  @override
  Widget build(BuildContext context) {
    final activity =
        recommendedActivity ??
        (activities != null && activities!.isNotEmpty
            ? activities!.first
            : MockTherapyCatalog.breathing);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      children: [
        // Why this activity: the patient's latest mood check-in (FE-3).
        TherapyCard(
          color: AppColors.successLight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 54,
                height: 54,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: moodEmoji == null
                    ? const Icon(
                        Icons.favorite_rounded,
                        color: AppColors.brandTeal,
                      )
                    : Text(moodEmoji!, style: const TextStyle(fontSize: 28)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  reason,
                  style: const TextStyle(
                    color: AppColors.textBody,
                    fontSize: 15,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        const Text(
          "Today's Recommendation",
          style: TextStyle(
            color: AppColors.titleNavy,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 12),
        TherapyCard(
          onTap: onStartRecommended,
          child: Row(
            children: [
              TherapyIconBubble(kind: activity.iconKind, size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      activity.title,
                      style: const TextStyle(
                        color: AppColors.titleNavy,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${activity.category}  •  ${activity.durationLabel}',
                      style: const TextStyle(
                        color: AppColors.brandTeal,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      activity.description,
                      style: const TextStyle(
                        color: AppColors.textBody,
                        fontSize: 12.5,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            _QuickAction(
              color: AppColors.successLight,
              iconColor: AppColors.brandTeal,
              icon: Icons.sports_esports_rounded,
              label: 'Mind Games\n& Activities',
              onTap: onOpenCognitive,
            ),
            _QuickAction(
              color: AppColors.cardPink,
              iconColor: AppColors.accentPink,
              icon: Icons.psychology_alt_rounded,
              label: 'Memory\nExercises',
              onTap: onOpenMemory,
            ),
            _QuickAction(
              color: AppColors.cardPeach,
              iconColor: AppColors.accentAmber,
              icon: Icons.lightbulb_rounded,
              label: 'Wellness\nTips',
              onTap: onOpenWellness,
            ),
            _QuickAction(
              color: AppColors.cardPurple,
              iconColor: AppColors.accentPurple,
              icon: Icons.apps_rounded,
              label: 'View All',
              onTap: onOpenTypes,
            ),
          ],
        ),
        if (savedActivities.isNotEmpty) ...[
          const SizedBox(height: 22),
          const _SectionTitle('Saved for later'),
          const SizedBox(height: 10),
          for (final a in savedActivities)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: TherapyCard(
                onTap: onOpenActivity == null ? null : () => onOpenActivity!(a),
                child: Row(
                  children: [
                    TherapyIconBubble(kind: a.iconKind, size: 42),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        a.title,
                        style: const TextStyle(
                          color: AppColors.titleNavy,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.textSubtle,
                    ),
                  ],
                ),
              ),
            ),
        ],
        if (sessions != null) ...[
          const SizedBox(height: 22),
          const _SectionTitle('My week'),
          const SizedBox(height: 10),
          TherapyWeekSummary(sessions: sessions!),
        ],
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      color: AppColors.titleNavy,
      fontSize: 17,
      fontWeight: FontWeight.w800,
    ),
  );
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.color,
    required this.iconColor,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final Color color;
  final Color iconColor;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: Icon(icon, color: iconColor),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.titleNavy,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
