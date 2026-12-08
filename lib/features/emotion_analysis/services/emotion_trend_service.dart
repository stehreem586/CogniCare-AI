import '../data/models/emotion_models.dart';

enum InsightLevel { info, watch, alert }

class EmotionInsight {
  const EmotionInsight({
    required this.level,
    required this.title,
    required this.message,
  });
  final InsightLevel level;
  final String title;
  final String message;
}

class DailyMood {
  const DailyMood({
    required this.day,
    required this.wellbeing,
    required this.dominant,
    required this.count,
  });

  /// Midnight of the day.
  final DateTime day;

  /// 0..100 average well-being score for the day.
  final double wellbeing;
  final EmotionState dominant;
  final int count;
}

/// Summary of emotion history for charts and caregiver insights (FE-5).
class EmotionTrendSummary {
  const EmotionTrendSummary({
    required this.total,
    required this.counts,
    required this.daily,
    required this.wellbeing,
    required this.previousWellbeing,
    required this.dominant,
    required this.insights,
  });

  final int total;
  final Map<EmotionState, int> counts;
  final List<DailyMood> daily;

  /// 0..100 average for the period, or null with no check-ins.
  final double? wellbeing;

  /// Same score for the period before, to show the direction of change.
  final double? previousWellbeing;
  final EmotionState? dominant;
  final List<EmotionInsight> insights;

  double share(EmotionState state) =>
      total == 0 ? 0 : (counts[state] ?? 0) / total;
}

class EmotionTrendService {
  const EmotionTrendService();

  /// Valence (-1..1) weighted by confidence, scaled to a 0..100 score.
  /// Uncertain results pull towards the neutral midpoint (50).
  static double wellbeingOf(EmotionLogEntry e) {
    final c = e.confidence.clamp(0.3, 1.0);
    return 50 + 50 * e.state.valence * c;
  }

  EmotionTrendSummary summarize(
    List<EmotionLogEntry> entries, {
    int days = 7,
    DateTime? now,
  }) {
    final today = now ?? DateTime.now();
    final start = DateTime(today.year, today.month, today.day)
        .subtract(Duration(days: days - 1));
    final previousStart = start.subtract(Duration(days: days));

    final current = entries
        .where((e) => !e.createdAt.isBefore(start))
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final previous = entries
        .where(
          (e) => !e.createdAt.isBefore(previousStart) && e.createdAt.isBefore(start),
        )
        .toList();

    final counts = {for (final s in EmotionState.values) s: 0};
    for (final e in current) {
      counts[e.state] = counts[e.state]! + 1;
    }

    final byDay = <DateTime, List<EmotionLogEntry>>{};
    for (final e in current) {
      final d = DateTime(e.createdAt.year, e.createdAt.month, e.createdAt.day);
      byDay.putIfAbsent(d, () => []).add(e);
    }
    final daily = byDay.entries.map((entry) {
      final dayCounts = <EmotionState, int>{};
      for (final e in entry.value) {
        dayCounts[e.state] = (dayCounts[e.state] ?? 0) + 1;
      }
      final dominant = dayCounts.entries
          .reduce((a, b) => b.value > a.value ? b : a)
          .key;
      return DailyMood(
        day: entry.key,
        wellbeing: _average(entry.value),
        dominant: dominant,
        count: entry.value.length,
      );
    }).toList()..sort((a, b) => a.day.compareTo(b.day));

    EmotionState? dominant;
    if (current.isNotEmpty) {
      dominant = counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
    }

    final wellbeing = current.isEmpty ? null : _average(current);
    final previousWellbeing = previous.isEmpty ? null : _average(previous);

    return EmotionTrendSummary(
      total: current.length,
      counts: counts,
      daily: daily,
      wellbeing: wellbeing,
      previousWellbeing: previousWellbeing,
      dominant: dominant,
      insights: buildInsights(
        current,
        wellbeing: wellbeing,
        previousWellbeing: previousWellbeing,
        allEntries: entries,
        now: today,
      ),
    );
  }

  static double _average(List<EmotionLogEntry> entries) =>
      entries.map(wellbeingOf).reduce((a, b) => a + b) / entries.length;

  /// Caregiver insights. Rules are deliberately simple and explainable.
  List<EmotionInsight> buildInsights(
    List<EmotionLogEntry> period, {
    required double? wellbeing,
    required double? previousWellbeing,
    required List<EmotionLogEntry> allEntries,
    required DateTime now,
  }) {
    final insights = <EmotionInsight>[];

    if (allEntries.isEmpty) {
      return const [
        EmotionInsight(
          level: InsightLevel.info,
          title: 'No check-ins yet',
          message: 'Mood check-ins will appear here once they are recorded.',
        ),
      ];
    }

    final latest = allEntries
        .map((e) => e.createdAt)
        .reduce((a, b) => a.isAfter(b) ? a : b);
    final quietDays = now.difference(latest).inDays;
    if (quietDays >= 3) {
      insights.add(
        EmotionInsight(
          level: InsightLevel.watch,
          title: 'No recent check-ins',
          message: 'The last mood check-in was $quietDays days ago.',
        ),
      );
    }

    final sorted = [...period]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final recent = sorted.take(5).toList();
    final recentNegative = recent.where((e) => e.state.isNegative).length;
    if (recent.length >= 3 && recentNegative >= 3) {
      insights.add(
        EmotionInsight(
          level: InsightLevel.alert,
          title: 'Frequent distress',
          message:
              '$recentNegative of the last ${recent.length} check-ins showed '
              'sadness, anger, anxiety or confusion. A calm conversation or '
              'a relaxation activity may help.',
        ),
      );
    }

    var streak = 0;
    for (final e in sorted) {
      if (e.state == EmotionState.sad) {
        streak++;
      } else {
        break;
      }
    }
    if (streak >= 3) {
      insights.add(
        EmotionInsight(
          level: InsightLevel.alert,
          title: 'Low mood in a row',
          message: 'The last $streak check-ins were sad. Consider speaking with '
              'the patient\'s doctor if this continues.',
        ),
      );
    }

    final confusedCount = period.where((e) => e.state == EmotionState.confused).length;
    if (confusedCount >= 2) {
      insights.add(
        EmotionInsight(
          level: InsightLevel.watch,
          title: 'Signs of confusion',
          message:
              'Confusion was detected $confusedCount times in this period. '
              'Orientation reminders (date, place, familiar people) can help.',
        ),
      );
    }

    // Sundowning: distress clustering in the late afternoon and evening.
    final distressed = period
        .where(
          (e) =>
              e.state == EmotionState.anxious ||
              e.state == EmotionState.angry ||
              e.state == EmotionState.confused,
        )
        .toList();
    if (distressed.length >= 3) {
      final evening = distressed.where((e) => e.createdAt.hour >= 16).length;
      if (evening / distressed.length >= 0.7) {
        insights.add(
          const EmotionInsight(
            level: InsightLevel.watch,
            title: 'Evening restlessness',
            message:
                'Most anxious, angry or confused moments happen after 4 pm. '
                'This can be a sign of sundowning; a calm evening routine '
                'and good lighting may help.',
          ),
        );
      }
    }

    if (wellbeing != null && previousWellbeing != null) {
      final change = wellbeing - previousWellbeing;
      if (change <= -15) {
        insights.add(
          EmotionInsight(
            level: InsightLevel.alert,
            title: 'Mood is declining',
            message:
                'Well-being fell by ${change.abs().round()} points compared '
                'with the previous period.',
          ),
        );
      } else if (change >= 15) {
        insights.add(
          EmotionInsight(
            level: InsightLevel.info,
            title: 'Mood is improving',
            message:
                'Well-being rose by ${change.round()} points compared with '
                'the previous period.',
          ),
        );
      }
    }

    if (insights.isEmpty && period.isNotEmpty) {
      insights.add(
        const EmotionInsight(
          level: InsightLevel.info,
          title: 'Stable mood',
          message: 'No unusual emotional patterns in this period.',
        ),
      );
    }
    return insights;
  }
}

/// Supportive message and suggested activity for the patient after a check-in.
class EmotionGuidance {
  const EmotionGuidance(this.message, this.suggestion);
  final String message;
  final String suggestion;

  static EmotionGuidance forState(EmotionState state) => switch (state) {
    EmotionState.happy => const EmotionGuidance(
      'It is lovely to see you feeling good today.',
      'Share this moment with someone you love, or enjoy some favourite music.',
    ),
    EmotionState.calm => const EmotionGuidance(
      'You seem calm and settled. That is wonderful.',
      'A good time for a gentle memory game or a short walk.',
    ),
    EmotionState.sad => const EmotionGuidance(
      'It is okay to feel sad. You are not alone.',
      'Try looking at photos of happy memories, or call a family member.',
    ),
    EmotionState.angry => const EmotionGuidance(
      'Something seems to be upsetting you. Let us slow down together.',
      'Take five slow, deep breaths. Breathe in... and out.',
    ),
    EmotionState.anxious => const EmotionGuidance(
      'You are safe. Let us take a quiet moment together.',
      'Try the deep breathing exercise: in for 4, hold, out for 6.',
    ),
    EmotionState.confused => const EmotionGuidance(
      'It is alright to feel unsure. Help is close by.',
      'Look at today\'s date and your family photos, or call your caregiver.',
    ),
  };
}
