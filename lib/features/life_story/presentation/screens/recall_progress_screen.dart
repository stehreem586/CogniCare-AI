import 'package:flutter/material.dart';

import '../../../../app/routes.dart';
import '../../../../core/constants/app_colors.dart';
import '../../data/datasources/recall_session_repository.dart';
import '../../data/datasources/recall_session_service.dart';
import '../../data/models/recall_session_models.dart';

/// Caregiver view of the patient's FE-5 recall sessions: trend, accuracy per
/// memory area, plain-language insights and session history.
class RecallProgressScreen extends StatefulWidget {
  const RecallProgressScreen({
    super.key,
    required this.patientId,
    this.patientName,
  });

  final String patientId;
  final String? patientName;

  @override
  State<RecallProgressScreen> createState() => _RecallProgressScreenState();
}

class _RecallProgressScreenState extends State<RecallProgressScreen> {
  late Future<List<RecallSessionResult>> _future;

  @override
  void initState() {
    super.initState();
    _future = RecallSessionRepository.fetch(widget.patientId);
  }

  void _reload() {
    setState(() => _future = RecallSessionRepository.fetch(widget.patientId));
  }

  Color _scoreColor(int score) {
    if (score >= 70) return AppColors.brandTeal;
    if (score >= 50) return const Color(0xFFF5A623);
    return const Color(0xFFE5645F);
  }

  String _date(DateTime value) =>
      '${value.day}/${value.month}/${value.year}';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgGradientTop,
      appBar: AppBar(
        title: const Text('Recall progress'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: AppColors.titleNavy,
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _reload,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: FutureBuilder<List<RecallSessionResult>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final sessions = snapshot.data ?? const <RecallSessionResult>[];
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                widget.patientName == null
                    ? 'Memory activity results'
                    : '${widget.patientName}\'s memory activity',
                style: const TextStyle(
                  color: AppColors.titleNavy,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              _ActionRow(
                onPrompts: () => Navigator.pushNamed(
                  context,
                  AppRoutes.recallPrompts,
                  arguments: {
                    'patientId': widget.patientId,
                    'readOnly': false,
                  },
                ),
              ),
              const SizedBox(height: 16),
              if (sessions.isEmpty)
                _empty()
              else ...[
                _summary(sessions),
                const SizedBox(height: 16),
                _trend(sessions),
                const SizedBox(height: 16),
                _areas(sessions),
                const SizedBox(height: 16),
                _insights(sessions),
                const SizedBox(height: 16),
                _history(sessions),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _card({required Widget child}) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      boxShadow: const [
        BoxShadow(color: Color(0x140B4F91), blurRadius: 12, offset: Offset(0, 4)),
      ],
    ),
    child: child,
  );

  Widget _title(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      text,
      style: const TextStyle(
        color: AppColors.titleNavy,
        fontSize: 18,
        fontWeight: FontWeight.w800,
      ),
    ),
  );

  Widget _empty() => _card(
    child: const Column(
      children: [
        Icon(Icons.psychology_alt_rounded, size: 56, color: AppColors.primary),
        SizedBox(height: 10),
        Text(
          'No sessions yet',
          style: TextStyle(
            color: AppColors.titleNavy,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        SizedBox(height: 6),
        Text(
          'When the patient completes a "Who is this?" or "Do you remember?" session, the results and progress will appear here.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary, fontSize: 16),
        ),
      ],
    ),
  );

  Widget _summary(List<RecallSessionResult> sessions) {
    final latest = sessions.first.score;
    final average = RecallSessionService.averageScore(sessions);
    Widget stat(String value, String label, Color color) => Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 30,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 14),
          ),
        ],
      ),
    );
    return _card(
      child: Row(
        children: [
          stat('${sessions.length}', 'Sessions', AppColors.primary),
          stat('$latest%', 'Latest', _scoreColor(latest)),
          stat('$average%', 'Average', _scoreColor(average)),
        ],
      ),
    );
  }

  Widget _trend(List<RecallSessionResult> sessions) {
    final recent = sessions.take(8).toList().reversed.toList();
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _title('Score trend (last ${recent.length})'),
          SizedBox(
            height: 130,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final session in recent)
                  Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        '${session.score}',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        width: 22,
                        height: (session.score / 100) * 90 + 4,
                        decoration: BoxDecoration(
                          color: _scoreColor(session.score),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _areas(List<RecallSessionResult> sessions) {
    final byKind = RecallSessionService.accuracyByKind(sessions);
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _title('Memory areas'),
          for (final entry in byKind.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          RecallSessionService.kindLabel(entry.key),
                          style: const TextStyle(
                            color: AppColors.titleNavy,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        '${entry.value}%',
                        style: TextStyle(
                          color: _scoreColor(entry.value),
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: entry.value / 100,
                      minHeight: 9,
                      color: _scoreColor(entry.value),
                      backgroundColor: const Color(0xFFE6EEF6),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _insights(List<RecallSessionResult> sessions) {
    final lines = RecallSessionService.insights(sessions);
    if (lines.isEmpty) return const SizedBox.shrink();
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _title('Insights for the caregiver'),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.auto_awesome_rounded,
                      size: 18, color: AppColors.brandTeal),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      line,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 15,
                        height: 1.35,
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

  Widget _history(List<RecallSessionResult> sessions) {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _title('Recent sessions'),
          for (final session in sessions.take(10))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  Icon(
                    session.mode == RecallSessionMode.whoIsThis
                        ? Icons.face_rounded
                        : Icons.photo_album_rounded,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          session.mode.label,
                          style: const TextStyle(
                            color: AppColors.titleNavy,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${_date(session.completedAt)}  -  ${session.correctCount}/${session.total} correct, ${session.hintCount} hints',
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${session.score}%',
                    style: TextStyle(
                      color: _scoreColor(session.score),
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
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

class _ActionRow extends StatelessWidget {
  const _ActionRow({required this.onPrompts});

  final VoidCallback onPrompts;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: onPrompts,
        icon: const Icon(Icons.lightbulb_outline_rounded),
        label: const Text('Manage recall prompts'),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }
}
