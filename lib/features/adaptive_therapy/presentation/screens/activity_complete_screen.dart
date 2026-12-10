import 'package:flutter/material.dart';
import '../../../../services/auth_state_service.dart';
import '../../../../core/constants/app_colors.dart';
import '../../data/mock_therapy_data.dart';
import '../../data/therapy_progress.dart';
import '../../data/therapy_recommender.dart';
import '../widgets/therapy_common.dart';
import '../widgets/therapy_illustrations.dart';

/// After an activity (Module 5): saves the result to the patient's
/// progress, asks how they feel now, and suggests what to do next.
class ActivityCompleteScreen extends StatefulWidget {
  const ActivityCompleteScreen({
    super.key,
    required this.onViewNext,
    required this.onBackHome,
    this.result,
    this.onStartNext,
    this.patientId,
  });

  final VoidCallback onViewNext;
  final VoidCallback onBackHome;
  final TherapyActivityResult? result;

  /// Opens the suggested next activity; without it [onViewNext] is used.
  final ValueChanged<MoodRecommendation>? onStartNext;

  /// Whose progress to save to; defaults to the signed-in patient.
  final String? patientId;

  /// Short sentence for the activity suggested after [kind].
  static String nextReason(TherapyKind kind) => switch (kind) {
    TherapyKind.relaxation =>
      'Keep the calm going with a short grounding exercise.',
    TherapyKind.mindfulness => 'Now tick off the healthy habits you did today.',
    TherapyKind.game => 'Rest your mind with a gentle memory exercise.',
    TherapyKind.reminiscence => 'Finish with slow breathing to relax.',
    TherapyKind.routine => 'Keep your memory active with a short game.',
  };

  @override
  State<ActivityCompleteScreen> createState() => _ActivityCompleteScreenState();
}

enum _SaveState { none, saving, saved, failed }

class _ActivityCompleteScreenState extends State<ActivityCompleteScreen> {
  Future<String?>? _saving;
  _SaveState _saveState = _SaveState.none;
  FeelingAfter? _feeling;

  TherapyActivityResult? get result => widget.result;

  TherapyKind get _kind =>
      TherapyKind.fromCategory(result?.category ?? '') ??
      TherapyKind.relaxation;

  late final MoodRecommendation _next = () {
    final kind = TherapyRecommender.nextAfter(_kind);
    return MoodRecommendation(
      activity: TherapyRecommender.activityFor(kind),
      route: TherapyRecommender.routeFor(kind),
      reason: ActivityCompleteScreen.nextReason(_kind),
    );
  }();

  @override
  void initState() {
    super.initState();
    final r = result;
    final store = TherapyProgress.store;
    final id = widget.patientId ?? TherapyProgress.signedInUid();
    if (r == null || store == null || id == null || id.isEmpty) return;
    _saveState = _SaveState.saving;
    _saving = store
        .saveResult(id, r)
        .timeout(const Duration(seconds: 10))
        .then<String?>(
          (sessionId) {
            if (mounted) setState(() => _saveState = _SaveState.saved);
            return sessionId;
          },
          onError: (_) {
            if (mounted) setState(() => _saveState = _SaveState.failed);
            return null;
          },
        );
  }

  Future<void> _setFeeling(FeelingAfter feeling) async {
    setState(() => _feeling = feeling);
    final sessionId = await _saving;
    final store = TherapyProgress.store;
    if (sessionId == null || store == null) return;
    try {
      await store.saveFeeling(sessionId, feeling);
    } catch (_) {
      if (mounted) setState(() => _saveState = _SaveState.failed);
    }
  }

  /// "Great job, <first name>!" for the signed-in patient.
  static String _greeting() {
    final name =
        AuthStateService.instance.currentUserProfile?.name.trim() ?? '';
    return name.isEmpty ? 'Great job!' : 'Great job, ${name.split(' ').first}!';
  }

  String get _scoreLine {
    final r = result!;
    if (_kind == TherapyKind.routine) {
      return '${r.correctAnswers} of ${r.totalQuestions} habits done';
    }
    return '${r.percentage}%  ·  ${r.correctAnswers} of ${r.totalQuestions} correct';
  }

  String get _timeLine {
    final s = result!.elapsedSeconds;
    if (s < 60) return '$s seconds of calm';
    final m = (s / 60).round();
    return '$m ${m == 1 ? 'minute' : 'minutes'} of calm';
  }

  @override
  Widget build(BuildContext context) {
    final r = result;
    return TherapyPage(
      child: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                children: [
                  const SizedBox(height: 12),
                  const Center(child: SparkleSmiley()),
                  const SizedBox(height: 8),
                  Text(
                    _greeting(),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.titleNavy,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    r == null
                        ? 'You completed the relaxation exercise.'
                        : 'You completed ${r.activityTitle}.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textBody, fontSize: 14.5),
                  ),
                  if (r != null) ...[
                    const SizedBox(height: 18),
                    TherapyCard(
                      color: AppColors.successLight,
                      child: Row(
                        children: [
                          Icon(
                            r.scored
                                ? Icons.insights_rounded
                                : Icons.timer_rounded,
                            color: AppColors.brandTeal,
                            size: 34,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  r.scored ? 'Session score' : 'Time spent',
                                  style: const TextStyle(
                                    color: AppColors.textBody,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  r.scored ? _scoreLine : _timeLine,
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
                    const SizedBox(height: 18),
                    const Text(
                      'How do you feel now?',
                      style: TextStyle(
                        color: AppColors.titleNavy,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        for (final f in FeelingAfter.values)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              child: _FeelingButton(
                                feeling: f,
                                selected: _feeling == f,
                                onTap: () => _setFeeling(f),
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (_saveState == _SaveState.saved ||
                        _saveState == _SaveState.failed) ...[
                      const SizedBox(height: 10),
                      Text(
                        _saveState == _SaveState.saved
                            ? (_feeling == null
                                  ? 'Saved to your progress.'
                                  : 'Saved. Thank you!')
                            : 'This result could not be saved. Check the '
                                  'internet connection.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _saveState == _SaveState.saved
                              ? AppColors.brandTeal
                              : AppColors.error,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                  const SizedBox(height: 22),
                  const Text(
                    'Recommended for You',
                    style: TextStyle(
                      color: AppColors.titleNavy,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TherapyCard(
                    color: AppColors.cardPurple,
                    child: Row(
                      children: [
                        TherapyIconBubble(
                          kind: _next.activity.iconKind,
                          size: 48,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _next.activity.title,
                                style: const TextStyle(
                                  color: AppColors.titleNavy,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _next.reason,
                                style: const TextStyle(
                                  color: AppColors.textBody,
                                  fontSize: 13.5,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Column(
                children: [
                  TherapyPrimaryButton(
                    label: 'View Next Activity',
                    onPressed: widget.onStartNext == null
                        ? widget.onViewNext
                        : () => widget.onStartNext!(_next),
                  ),
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: widget.onBackHome,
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
          ],
        ),
      ),
    );
  }
}

class _FeelingButton extends StatelessWidget {
  const _FeelingButton({
    required this.feeling,
    required this.selected,
    required this.onTap,
  });

  final FeelingAfter feeling;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primary : Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
            ),
          ),
          child: Column(
            children: [
              Text(feeling.emoji, style: const TextStyle(fontSize: 26)),
              const SizedBox(height: 4),
              Text(
                feeling.label,
                style: TextStyle(
                  color: selected ? Colors.white : AppColors.titleNavy,
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
