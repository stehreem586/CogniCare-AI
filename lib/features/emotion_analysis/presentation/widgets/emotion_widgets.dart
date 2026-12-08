import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/emotion_models.dart';

/// Large, high-contrast section card used by the check-in screen.
class EmotionSectionCard extends StatelessWidget {
  const EmotionSectionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.child,
    this.subtitle,
    this.accent = AppColors.primary,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget child;
  final Color accent;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: AppColors.border, width: 1.4),
      boxShadow: [
        BoxShadow(
          color: AppColors.titleNavy.withValues(alpha: 0.05),
          blurRadius: 14,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: accent, size: 28),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: AppColors.titleNavy,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: const TextStyle(
                        fontSize: 15,
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        child,
      ],
    ),
  );
}

/// Round emoji badge for an emotional state.
class EmotionBadge extends StatelessWidget {
  const EmotionBadge({super.key, required this.state, this.size = 56});
  final EmotionState state;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: state.color.withValues(alpha: 0.15),
      border: Border.all(color: state.color.withValues(alpha: 0.5), width: 2),
    ),
    child: Text(state.emoji, style: TextStyle(fontSize: size * 0.5)),
  );
}

/// Horizontal probability bars for every state.
class EmotionDistributionBars extends StatelessWidget {
  const EmotionDistributionBars({super.key, required this.distribution});
  final EmotionDistribution distribution;

  @override
  Widget build(BuildContext context) {
    final states = [...EmotionState.values]
      ..sort((a, b) => (distribution[b] ?? 0).compareTo(distribution[a] ?? 0));
    return Column(
      children: [
        for (final state in states)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                SizedBox(
                  width: 112,
                  child: Text(
                    '${state.emoji}  ${state.label}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: (distribution[state] ?? 0).clamp(0.0, 1.0),
                      minHeight: 12,
                      color: state.color,
                      backgroundColor: state.color.withValues(alpha: 0.12),
                    ),
                  ),
                ),
                SizedBox(
                  width: 52,
                  child: Text(
                    '${((distribution[state] ?? 0) * 100).round()}%',
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// One line per modality: what it detected, or why it could not be used.
class ModalityResultTile extends StatelessWidget {
  const ModalityResultTile({super.key, required this.result});
  final ModalityEmotion result;

  @override
  Widget build(BuildContext context) {
    final state = result.state;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(result.modality.icon, color: AppColors.primary, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  result.modality.label,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.titleNavy,
                  ),
                ),
                Text(
                  state == null
                      ? (result.reason ?? 'Not used')
                      : '${state.emoji} ${state.label} · ${(result.probability * 100).round()}%',
                  style: TextStyle(
                    fontSize: 15,
                    color: state == null
                        ? AppColors.textMuted
                        : AppColors.textPrimary,
                  ),
                ),
                for (final note in result.notes)
                  Text(
                    note,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textMuted,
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
