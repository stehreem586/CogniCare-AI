import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/app_ui_kit.dart';
import '../../data/models/therapy_models.dart';

/// Start page of the memory check-up (Module 3).
///
/// One clear action (start), today's score once there is one, three plain
/// steps saying what will happen, and a way to past results.
class AssessmentHomeScreen extends StatelessWidget {
  const AssessmentHomeScreen({
    super.key,
    required this.onStart,
    required this.onReports,
    required this.reports,
  });

  final VoidCallback onStart;
  final VoidCallback onReports;
  final List<AssessmentSessionReport> reports;

  AssessmentSessionReport? get _todayReport {
    final now = DateTime.now();
    for (final report in reports) {
      final date = report.completedAt?.toLocal();
      if (date != null &&
          date.year == now.year &&
          date.month == now.month &&
          date.day == now.day) {
        return report;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final today = _todayReport;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        AppHeroCard(
          eyebrow: today == null ? "TODAY'S CHECK-UP" : 'DONE FOR TODAY',
          title: 'Three short\nmemory games',
          subtitle: 'About 5 minutes. There are no wrong answers.',
          buttonLabel: today == null ? 'Start check-up' : 'Do another check-up',
          onPressed: onStart,
        ),
        if (today != null) ...[
          const SizedBox(height: 16),
          _TodayScoreCard(score: today.overallScore),
        ],
        const SizedBox(height: 26),
        const AppSectionTitle('How it works'),
        const SizedBox(height: 12),
        const AppCard(
          padding: EdgeInsets.fromLTRB(18, 18, 18, 6),
          child: Column(
            children: [
              _Step(
                number: 1,
                icon: Icons.visibility_rounded,
                title: 'Look or listen',
                text: 'A few words, pictures or numbers appear.',
              ),
              _Step(
                number: 2,
                icon: Icons.psychology_rounded,
                title: 'Remember',
                text: 'Take your time. Nobody is rushing you.',
              ),
              _Step(
                number: 3,
                icon: Icons.touch_app_rounded,
                title: 'Tap your answer',
                text: 'Large buttons. You see your score at the end.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 26),
        const AppSectionTitle('My results'),
        const SizedBox(height: 12),
        AppCard(
          onTap: onReports,
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.insights_rounded,
                  color: AppColors.primary,
                  size: 28,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'My progress',
                      style: TextStyle(
                        color: AppColors.titleNavy,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      reports.isEmpty
                          ? 'Your scores will appear here'
                          : '${reports.length} check-up${reports.length == 1 ? '' : 's'} completed',
                      style: const TextStyle(
                        color: AppColors.textBody,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textMuted,
                size: 30,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TodayScoreCard extends StatelessWidget {
  const _TodayScoreCard({required this.score});

  final int score;

  String get _message {
    if (score >= 80) return 'Excellent work today!';
    if (score >= 60) return 'Good work today!';
    if (score >= 40) return 'Well done for practising.';
    return 'Thank you for trying today.';
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        children: [
          SizedBox(
            width: 72,
            height: 72,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox.expand(
                  child: CircularProgressIndicator(
                    value: score / 100,
                    strokeWidth: 8,
                    strokeCap: StrokeCap.round,
                    backgroundColor: AppColors.primaryLight,
                    color: AppColors.brandTeal,
                  ),
                ),
                Text(
                  '$score',
                  style: const TextStyle(
                    color: AppColors.titleNavy,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Today's score",
                  style: TextStyle(color: AppColors.textBody, fontSize: 15),
                ),
                const SizedBox(height: 2),
                Text(
                  '$score / 100',
                  style: const TextStyle(
                    color: AppColors.titleNavy,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _message,
                  style: const TextStyle(
                    color: AppColors.brandTeal,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.number,
    required this.icon,
    required this.title,
    required this.text,
  });

  final int number;
  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              color: AppColors.successLight,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppColors.brandTeal, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$number. $title',
                  style: const TextStyle(
                    color: AppColors.titleNavy,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  text,
                  style: const TextStyle(
                    color: AppColors.textBody,
                    fontSize: 15,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
