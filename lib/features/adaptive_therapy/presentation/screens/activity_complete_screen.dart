import 'package:flutter/material.dart';
import '../../../../services/auth_state_service.dart';
import '../../../../core/constants/app_colors.dart';
import '../../data/mock_therapy_data.dart';
import '../widgets/therapy_common.dart';
import '../widgets/therapy_illustrations.dart';

class ActivityCompleteScreen extends StatelessWidget {
  const ActivityCompleteScreen({
    super.key,
    required this.onViewNext,
    required this.onBackHome,
    this.result,
  });

  final VoidCallback onViewNext;
  final VoidCallback onBackHome;
  final TherapyActivityResult? result;

  /// "Great job, <first name>!" for the signed-in patient.
  static String _greeting() {
    final name = AuthStateService.instance.currentUserProfile?.name.trim() ?? '';
    return name.isEmpty ? 'Great job!' : 'Great job, ${name.split(' ').first}!';
  }

  @override
  Widget build(BuildContext context) {
    return TherapyPage(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            children: [
              const SizedBox(height: 12),
              const SparkleSmiley(),
              const SizedBox(height: 8),
              Text(
                _greeting(),
                style: const TextStyle(
                  color: AppColors.titleNavy,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                result == null
                    ? 'You completed the relaxation exercise.'
                    : 'You completed ${result!.activityTitle}.',
                style: TextStyle(color: AppColors.textBody, fontSize: 14.5),
              ),
              if (result != null) ...[
                const SizedBox(height: 18),
                TherapyCard(
                  color: AppColors.successLight,
                  child: Row(
                    children: [
                      const Icon(
                        Icons.insights_rounded,
                        color: AppColors.brandTeal,
                        size: 34,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Session score',
                              style: TextStyle(
                                color: AppColors.textBody,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${result!.percentage}%  ·  ${result!.correctAnswers} of ${result!.totalQuestions} correct',
                              style: const TextStyle(
                                color: AppColors.titleNavy,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Recommended for You',
                  style: TextStyle(
                    color: AppColors.titleNavy,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TherapyCard(
                color: AppColors.cardPurple,
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                      child: const Icon(Icons.self_improvement_rounded, color: AppColors.accentPurple),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Continue with a short mindfulness activity to maintain your calm mood.',
                        style: TextStyle(color: AppColors.textBody, fontSize: 13.5, height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              TherapyPrimaryButton(label: 'View Next Activity', onPressed: onViewNext),
              const SizedBox(height: 8),
              TextButton(
                onPressed: onBackHome,
                child: const Text(
                  'Back to Home',
                  style: TextStyle(
                    color: AppColors.textSubtle,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
