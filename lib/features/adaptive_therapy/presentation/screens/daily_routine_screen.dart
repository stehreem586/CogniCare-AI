import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/mock_therapy_data.dart';
import '../widgets/therapy_common.dart';

/// Daily routine support (Module 5): the patient ticks the healthy habits
/// done today. The share ticked is saved as the session result.
class DailyRoutineScreen extends StatefulWidget {
  const DailyRoutineScreen({super.key, required this.onComplete});

  final ValueChanged<TherapyActivityResult> onComplete;

  static const habits = [
    (Icons.water_drop_rounded, 'Drank enough water'),
    (Icons.medication_rounded, 'Took my medicine on time'),
    (Icons.restaurant_rounded, 'Ate a healthy meal'),
    (Icons.directions_walk_rounded, 'Went for a short walk'),
    (Icons.people_alt_rounded, 'Talked with family or a friend'),
    (Icons.bedtime_rounded, 'Slept well last night'),
  ];

  @override
  State<DailyRoutineScreen> createState() => _DailyRoutineScreenState();
}

class _DailyRoutineScreenState extends State<DailyRoutineScreen> {
  final DateTime _startedAt = DateTime.now();
  final Set<int> _done = {};

  void _finish() {
    widget.onComplete(
      TherapyActivityResult(
        activityId: MockTherapyCatalog.routine.id,
        activityTitle: MockTherapyCatalog.routine.title,
        category: 'Routine',
        correctAnswers: _done.length,
        totalQuestions: DailyRoutineScreen.habits.length,
        elapsedSeconds: DateTime.now().difference(_startedAt).inSeconds,
        difficulty: TherapyDifficulty.easy,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const habits = DailyRoutineScreen.habits;
    return TherapyPage(
      child: SafeArea(
        child: Column(
          children: [
            TherapyBackHeader(title: MockTherapyCatalog.routine.title),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                children: [
                  const Text(
                    'Tap each thing you have done today.',
                    style: TextStyle(color: AppColors.textBody, fontSize: 15),
                  ),
                  const SizedBox(height: 14),
                  for (var i = 0; i < habits.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: TherapyCard(
                        color: _done.contains(i)
                            ? AppColors.successLight
                            : Colors.white,
                        onTap: () => setState(
                          () => _done.contains(i)
                              ? _done.remove(i)
                              : _done.add(i),
                        ),
                        child: Row(
                          children: [
                            Icon(habits[i].$1, color: AppColors.primary),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(
                                habits[i].$2,
                                style: const TextStyle(
                                  color: AppColors.titleNavy,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Icon(
                              _done.contains(i)
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              color: _done.contains(i)
                                  ? AppColors.brandTeal
                                  : AppColors.textSubtle,
                              size: 28,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: TherapyPrimaryButton(
                label: 'Done (${_done.length} of ${habits.length})',
                icon: Icons.check_rounded,
                onPressed: _finish,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
