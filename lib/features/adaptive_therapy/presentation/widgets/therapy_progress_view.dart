import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/mock_therapy_data.dart';
import '../../data/therapy_progress.dart';
import 'therapy_common.dart';

/// Activities of the last 7 days: a short summary and the latest few.
/// Shared by the patient's therapy page and the caregiver's view.
class TherapyWeekSummary extends StatelessWidget {
  const TherapyWeekSummary({
    super.key,
    required this.sessions,
    this.maxItems = 3,
    this.emptyText =
        'Nothing done yet this week. Finished activities appear here.',
  });

  /// Recent sessions, newest first (older ones are ignored).
  final List<TherapySessionRecord> sessions;
  final int maxItems;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final week = TherapyProgress.thisWeek(sessions);
    if (week.isEmpty) {
      return TherapyCard(
        child: Text(
          emptyText,
          style: const TextStyle(color: AppColors.textBody, height: 1.4),
        ),
      );
    }
    final minutes = TherapyProgress.minutes(week);
    final better = week
        .where((r) => r.feelingAfter == FeelingAfter.better)
        .length;
    return TherapyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Stat(
                value: '${week.length}',
                label: week.length == 1 ? 'activity' : 'activities',
              ),
              _Stat(value: '$minutes', label: 'minutes'),
              _Stat(value: '$better', label: 'felt better'),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: AppColors.border),
          for (final r in week.take(maxItems)) TherapySessionTile(record: r),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              color: AppColors.titleNavy,
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            style: const TextStyle(color: AppColors.textSubtle, fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}

/// One finished activity: what, when, score and how the patient felt.
class TherapySessionTile extends StatelessWidget {
  const TherapySessionTile({super.key, required this.record});

  final TherapySessionRecord record;

  static TherapyIconKind _icon(TherapyKind? kind) => switch (kind) {
    TherapyKind.relaxation => TherapyIconKind.leaf,
    TherapyKind.mindfulness => TherapyIconKind.mindfulness,
    TherapyKind.game => TherapyIconKind.games,
    TherapyKind.reminiscence => TherapyIconKind.reminiscence,
    TherapyKind.routine => TherapyIconKind.routine,
    null => TherapyIconKind.leaf,
  };

  static String when(DateTime at, {DateTime? now}) {
    final n = now ?? DateTime.now();
    final days = DateTime(
      n.year,
      n.month,
      n.day,
    ).difference(DateTime(at.year, at.month, at.day)).inDays;
    final time =
        '${at.hour.toString().padLeft(2, '0')}:'
        '${at.minute.toString().padLeft(2, '0')}';
    if (days <= 0) return 'Today $time';
    if (days == 1) return 'Yesterday $time';
    return '$days days ago';
  }

  @override
  Widget build(BuildContext context) {
    final parts = [
      when(record.completedAt),
      if (record.scored) '${record.percentage}%',
      if (record.feelingAfter != null)
        'felt ${record.feelingAfter!.label.toLowerCase()}',
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          TherapyIconBubble(kind: _icon(record.kind), size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record.title,
                  style: const TextStyle(
                    color: AppColors.titleNavy,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  parts.join('  •  '),
                  style: const TextStyle(
                    color: AppColors.textSubtle,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          if (record.feelingAfter != null)
            Text(
              record.feelingAfter!.emoji,
              style: const TextStyle(fontSize: 20),
            ),
        ],
      ),
    );
  }
}
