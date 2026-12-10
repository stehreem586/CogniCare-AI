import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/mock_therapy_data.dart';
import '../widgets/therapy_common.dart';

/// 5-4-3-2-1 grounding (Module 5, mindfulness): five calm steps that bring
/// attention back to the senses. There are no right or wrong answers.
class MindfulnessExerciseScreen extends StatefulWidget {
  const MindfulnessExerciseScreen({super.key, required this.onComplete});

  final ValueChanged<TherapyActivityResult> onComplete;

  static const steps = [
    _Step(
      5,
      Icons.visibility_rounded,
      'Look around',
      'Name five things you can see. Take your time with each one.',
    ),
    _Step(
      4,
      Icons.back_hand_rounded,
      'Touch',
      'Notice four things you can feel: your feet on the floor, your '
          'clothes, the chair, your hands.',
    ),
    _Step(
      3,
      Icons.hearing_rounded,
      'Listen',
      'Listen for three sounds, near or far away.',
    ),
    _Step(
      2,
      Icons.local_florist_rounded,
      'Smell',
      'Notice two smells. If there are none, remember a smell you love.',
    ),
    _Step(
      1,
      Icons.favorite_rounded,
      'One kind thought',
      'Think of one thing you are thankful for today. Breathe slowly.',
    ),
  ];

  @override
  State<MindfulnessExerciseScreen> createState() =>
      _MindfulnessExerciseScreenState();
}

class _MindfulnessExerciseScreenState extends State<MindfulnessExerciseScreen> {
  final DateTime _startedAt = DateTime.now();
  int _index = 0;

  void _next() {
    const steps = MindfulnessExerciseScreen.steps;
    if (_index < steps.length - 1) {
      setState(() => _index += 1);
      return;
    }
    widget.onComplete(
      TherapyActivityResult(
        activityId: MockTherapyCatalog.mindfulness.id,
        activityTitle: MockTherapyCatalog.mindfulness.title,
        category: 'Mindfulness',
        correctAnswers: steps.length,
        totalQuestions: steps.length,
        elapsedSeconds: DateTime.now().difference(_startedAt).inSeconds,
        difficulty: TherapyDifficulty.easy,
        scored: false,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const steps = MindfulnessExerciseScreen.steps;
    final step = steps[_index];
    final last = _index == steps.length - 1;
    return TherapyPage(
      child: SafeArea(
        child: Column(
          children: [
            TherapyBackHeader(title: MockTherapyCatalog.mindfulness.title),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (_index + 1) / steps.length,
                  minHeight: 8,
                  color: AppColors.brandTeal,
                  backgroundColor: AppColors.border,
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 16),
                child: Column(
                  children: [
                    Text(
                      'Step ${_index + 1} of ${steps.length}',
                      style: const TextStyle(
                        color: AppColors.textSubtle,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 18),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: Container(
                        key: ValueKey(_index),
                        width: 150,
                        height: 150,
                        decoration: const BoxDecoration(
                          color: AppColors.successLight,
                          shape: BoxShape.circle,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              step.icon,
                              size: 40,
                              color: AppColors.brandTeal,
                            ),
                            Text(
                              '${step.count}',
                              style: const TextStyle(
                                color: AppColors.titleNavy,
                                fontSize: 44,
                                fontWeight: FontWeight.w900,
                                height: 1.1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      step.title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.titleNavy,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      step.text,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.textBody,
                        fontSize: 16.5,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: TherapyPrimaryButton(
                label: last ? 'Finish' : 'Next',
                icon: last ? Icons.check_rounded : Icons.arrow_forward_rounded,
                onPressed: _next,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Step {
  const _Step(this.count, this.icon, this.title, this.text);

  final int count;
  final IconData icon;
  final String title;
  final String text;
}
