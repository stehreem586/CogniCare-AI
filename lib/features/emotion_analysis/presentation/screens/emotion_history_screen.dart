import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../../../core/widgets/app_ui_kit.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../../core/widgets/app_scaffold.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/emotion_models.dart';
import '../../data/repositories/emotion_repository.dart';
import '../../services/emotion_trend_service.dart';
import '../widgets/emotion_widgets.dart';

/// Module 2, FE-5: emotion history, trends and caregiver insights.
///
/// Used by the patient ("My mood history") and by a linked caregiver from
/// the patient screen. Firestore rules give caregivers read-only access.
class EmotionHistoryScreen extends StatefulWidget {
  const EmotionHistoryScreen({
    super.key,
    required this.patientId,
    this.patientName,
    this.repository,
    this.historyStream,
    this.now,
  });

  final String patientId;
  final String? patientName;
  final EmotionRepository? repository;

  /// For tests: replaces the repository stream.
  final Stream<List<EmotionLogEntry>>? historyStream;
  final DateTime? now;

  @override
  State<EmotionHistoryScreen> createState() => _EmotionHistoryScreenState();
}

class _EmotionHistoryScreenState extends State<EmotionHistoryScreen> {
  int _days = 7;
  late final Stream<List<EmotionLogEntry>> _stream =
      widget.historyStream ??
      (widget.repository ?? FirestoreEmotionRepository()).watchHistory(
        widget.patientId,
        days: 60,
      );
  final _trends = const EmotionTrendService();

  @override
  Widget build(BuildContext context) {
    final name = widget.patientName?.trim();
    final ownHistory =
        Firebase.apps.isNotEmpty &&
        FirebaseAuth.instance.currentUser?.uid == widget.patientId;
    return AppScaffold(
      title: ownHistory || name == null || name.isEmpty
          ? 'My mood history'
          : "$name's mood history",
      padding: EdgeInsets.zero,
      body: StreamBuilder<List<EmotionLogEntry>>(
        stream: _stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const _Message(
              icon: Icons.cloud_off_rounded,
              text: 'The mood history could not be loaded.',
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final entries = snapshot.data!;
          final summary = _trends.summarize(
            entries,
            days: _days,
            now: widget.now,
          );
          final now = widget.now ?? DateTime.now();
          final start = DateTime(now.year, now.month, now.day)
              .subtract(Duration(days: _days - 1));
          final periodEntries = entries
              .where((e) => !e.createdAt.isBefore(start))
              .toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              AppPillTabs<int>(
                tabs: const [
                  AppPillTab(7, 'Last 7 days'),
                  AppPillTab(30, 'Last 30 days'),
                ],
                selected: _days,
                onChanged: (days) => setState(() => _days = days),
              ),
              const SizedBox(height: 14),
              _SummaryRow(summary: summary),
              const SizedBox(height: 14),
              _InsightsCard(insights: summary.insights),
              if (summary.total > 0) ...[
                const SizedBox(height: 14),
                _Card(
                  title: 'Well-being trend',
                  child: SizedBox(
                    height: 200,
                    child: _TrendChart(
                      daily: summary.daily,
                      start: start,
                      days: _days,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                _Card(
                  title: 'Emotion distribution',
                  child: _DistributionChart(summary: summary),
                ),
              ],
              const SizedBox(height: 14),
              _Card(
                title: 'Check-ins (${periodEntries.length})',
                child: periodEntries.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'No check-ins in this period.',
                          style: TextStyle(color: AppColors.textMuted),
                        ),
                      )
                    : Column(
                        children: [
                          for (final entry in periodEntries.take(50))
                            _EntryTile(entry: entry),
                        ],
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppColors.titleNavy,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    ),
  );
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.summary});
  final EmotionTrendSummary summary;

  @override
  Widget build(BuildContext context) {
    final wellbeing = summary.wellbeing;
    final previous = summary.previousWellbeing;
    final change = wellbeing != null && previous != null
        ? wellbeing - previous
        : null;
    return Row(
      children: [
        Expanded(
          child: _Card(
            title: 'Well-being',
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  wellbeing == null ? '—' : wellbeing.round().toString(),
                  key: const ValueKey('emotion-wellbeing-score'),
                  style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    color: AppColors.titleNavy,
                  ),
                ),
                const Text(
                  ' /100',
                  style: TextStyle(color: AppColors.textMuted),
                ),
                const Spacer(),
                if (change != null && change.abs() >= 1)
                  Icon(
                    change > 0
                        ? Icons.trending_up_rounded
                        : Icons.trending_down_rounded,
                    color: change > 0
                        ? AppColors.brandTeal
                        : AppColors.error,
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _Card(
            title: 'Most often',
            child: summary.dominant == null
                ? const Text('—', style: TextStyle(fontSize: 34))
                : Row(
                    children: [
                      EmotionBadge(state: summary.dominant!, size: 42),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          summary.dominant!.label,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}

class _InsightsCard extends StatelessWidget {
  const _InsightsCard({required this.insights});
  final List<EmotionInsight> insights;

  @override
  Widget build(BuildContext context) => _Card(
    title: 'Insights',
    child: Column(
      children: [
        for (final insight in insights)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  switch (insight.level) {
                    InsightLevel.alert => Icons.warning_amber_rounded,
                    InsightLevel.watch => Icons.visibility_outlined,
                    InsightLevel.info => Icons.info_outline_rounded,
                  },
                  color: switch (insight.level) {
                    InsightLevel.alert => AppColors.error,
                    InsightLevel.watch => AppColors.warning,
                    InsightLevel.info => AppColors.primary,
                  },
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        insight.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15.5,
                        ),
                      ),
                      Text(
                        insight.message,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          height: 1.35,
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
  );
}

class _TrendChart extends StatelessWidget {
  const _TrendChart({
    required this.daily,
    required this.start,
    required this.days,
  });
  final List<DailyMood> daily;
  final DateTime start;
  final int days;

  @override
  Widget build(BuildContext context) {
    final spots = [
      for (final d in daily)
        FlSpot(d.day.difference(start).inDays.toDouble(), d.wellbeing),
    ];
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return LineChart(
      LineChartData(
        minX: 0,
        maxX: (days - 1).toDouble(),
        minY: 0,
        maxY: 100,
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: 25,
          getDrawingHorizontalLine: (_) =>
              const FlLine(color: AppColors.border, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 32,
              interval: 25,
              getTitlesWidget: (value, meta) => Text(
                value.toInt().toString(),
                style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              interval: days <= 7 ? 1 : 7,
              getTitlesWidget: (value, meta) {
                final date = start.add(Duration(days: value.toInt()));
                final label = days <= 7
                    ? weekdays[date.weekday - 1]
                    : '${date.day}/${date.month}';
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textMuted,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: spots.length > 2,
            preventCurveOverShooting: true,
            color: AppColors.primary,
            barWidth: 3,
            dotData: FlDotData(
              getDotPainter: (spot, _, _, index) => FlDotCirclePainter(
                radius: 5,
                color: daily[index].dominant.color,
                strokeWidth: 2,
                strokeColor: Colors.white,
              ),
            ),
            belowBarData: BarAreaData(
              show: true,
              color: AppColors.primary.withValues(alpha: 0.08),
            ),
          ),
        ],
      ),
    );
  }
}

class _DistributionChart extends StatelessWidget {
  const _DistributionChart({required this.summary});
  final EmotionTrendSummary summary;

  @override
  Widget build(BuildContext context) {
    final present = EmotionState.values
        .where((s) => (summary.counts[s] ?? 0) > 0)
        .toList();
    return Row(
      children: [
        SizedBox(
          width: 140,
          height: 140,
          child: PieChart(
            PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: 30,
              sections: [
                for (final state in present)
                  PieChartSectionData(
                    value: (summary.counts[state] ?? 0).toDouble(),
                    color: state.color,
                    radius: 38,
                    title: '${(summary.share(state) * 100).round()}%',
                    titleStyle: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final state in EmotionState.values)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: state.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text('${state.emoji} ${state.label}')),
                      Text(
                        '${summary.counts[state] ?? 0}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({required this.entry});
  final EmotionLogEntry entry;

  @override
  Widget build(BuildContext context) {
    final t = entry.createdAt;
    final time =
        '${t.day}/${t.month}  ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          EmotionBadge(state: entry.state, size: 42),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      entry.state.label,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${(entry.confidence * 100).round()}%',
                      style: const TextStyle(color: AppColors.textMuted),
                    ),
                    const Spacer(),
                    for (final m in entry.modalities.entries)
                      if (m.value.available)
                        Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: Icon(
                            m.key.icon,
                            size: 18,
                            color: AppColors.textMuted,
                          ),
                        ),
                  ],
                ),
                Text(
                  time,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textMuted,
                  ),
                ),
                if (entry.textExcerpt != null || entry.transcript != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '“${entry.textExcerpt ?? entry.transcript}”',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontStyle: FontStyle.italic,
                        color: AppColors.textSecondary,
                      ),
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

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: AppColors.textMuted),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16),
          ),
        ],
      ),
    ),
  );
}
