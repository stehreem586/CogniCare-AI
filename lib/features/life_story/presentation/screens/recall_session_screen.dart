import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../services/auth_state_service.dart';
import '../../data/datasources/recall_session_repository.dart';
import '../../data/datasources/recall_session_service.dart';
import '../../data/models/memory_model.dart';
import '../../data/models/recall_prompt_model.dart';
import '../../data/models/recall_session_models.dart';
import '../../data/repositories/memory_repository_impl.dart';
import '../../domain/repositories/memory_repository.dart';
import '../widgets/adaptive_photo.dart';

enum _Stage { menu, loading, empty, question, reveal, result }

/// FE-5: interactive "Who is this?" and "Do you remember?" sessions.
///
/// Questions are generated from the patient's real memories, answered one at
/// a time, explained gently afterwards, scored, and saved to Firestore so the
/// caregiver can follow progress.
class RecallSessionScreen extends StatefulWidget {
  const RecallSessionScreen({
    super.key,
    required this.patientId,
    this.memoryRepository,
  });

  final String patientId;
  final MemoryRepository? memoryRepository;

  @override
  State<RecallSessionScreen> createState() => _RecallSessionScreenState();
}

class _RecallSessionScreenState extends State<RecallSessionScreen> {
  late final MemoryRepository _repository =
      widget.memoryRepository ?? MemoryRepositoryImpl();
  late final String _patientId = widget.patientId.trim().isNotEmpty
      ? widget.patientId.trim()
      : (Firebase.apps.isNotEmpty
            ? (AuthStateService.instance.currentUserProfile?.uid ??
                  AuthStateService.instance.currentFirebaseUser?.uid ??
                  '')
            : '');

  final List<QuestionOutcome> _outcomes = [];
  List<SessionQuestion> _questions = [];
  RecallSessionMode _mode = RecallSessionMode.whoIsThis;
  DateTime _startedAt = DateTime.now();
  RecallSessionResult? _result;
  _Stage _stage = _Stage.menu;
  int _index = 0;
  int _sentPromptCount = 0;
  String? _selected;
  String? _selfReport;
  bool _usedHint = false;
  bool? _saved;

  SessionQuestion get _question => _questions[_index];

  @override
  void initState() {
    super.initState();
    _loadSentPromptCount();
  }

  Future<void> _loadSentPromptCount() async {
    if (Firebase.apps.isEmpty || _patientId.isEmpty) return;
    final sent = await RecallPromptRepository.fetchSent(_patientId);
    if (mounted) {
      setState(() => _sentPromptCount = sent.length);
    }
  }

  void _resetQuestion() {
    _selected = null;
    _selfReport = null;
    _usedHint = false;
  }

  Future<void> _start(RecallSessionMode mode) async {
    setState(() {
      _mode = mode;
      _stage = _Stage.loading;
    });
    final memories = _patientId.isEmpty
        ? const <MemoryModel>[]
        : await _repository.getMemories(patientId: _patientId);
    final sent =
        mode == RecallSessionMode.doYouRemember && _patientId.isNotEmpty
        ? await RecallPromptRepository.fetchSent(_patientId)
        : <RecallPromptModel>[];
    final questions = RecallSessionService.build(
      mode: mode,
      memories: memories,
      sentPrompts: sent,
    );
    if (!mounted) return;
    if (questions.isEmpty) {
      setState(() => _stage = _Stage.empty);
      return;
    }
    setState(() {
      _questions = questions;
      _index = 0;
      _outcomes.clear();
      _startedAt = DateTime.now();
      _result = null;
      _saved = null;
      _resetQuestion();
      _stage = _Stage.question;
    });
  }

  void _confirm() {
    final selected = _selected;
    if (selected == null) return;
    final question = _question;
    _outcomes.add(
      QuestionOutcome(
        questionId: question.id,
        memoryId: question.memory.id,
        kind: question.kind,
        selected: selected,
        correct: selected == question.correctAnswer,
        usedHint: _usedHint,
        selfReport: _selfReport,
      ),
    );
    setState(() => _stage = _Stage.reveal);
  }

  Future<void> _next() async {
    if (_index < _questions.length - 1) {
      setState(() {
        _index++;
        _resetQuestion();
        _stage = _Stage.question;
      });
      return;
    }
    final result = RecallSessionResult(
      id: 'rs-${DateTime.now().microsecondsSinceEpoch}',
      patientId: _patientId,
      mode: _mode,
      startedAt: _startedAt,
      completedAt: DateTime.now(),
      outcomes: List.of(_outcomes),
    );
    setState(() {
      _result = result;
      _saved = null;
      _stage = _Stage.result;
    });
    final ok = await RecallSessionRepository.save(result);
    if (mounted) setState(() => _saved = ok);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgGradientTop,
      appBar: AppBar(
        title: const Text('Memory Activity'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: AppColors.titleNavy,
      ),
      body: SafeArea(child: _body()),
    );
  }

  Widget _body() {
    switch (_stage) {
      case _Stage.menu:
        return _buildMenu();
      case _Stage.loading:
        return const Center(child: CircularProgressIndicator());
      case _Stage.empty:
        return _buildEmpty();
      case _Stage.question:
        return _buildQuestion();
      case _Stage.reveal:
        return _buildReveal();
      case _Stage.result:
        return _buildResult();
    }
  }

  // ---------------------------------------------------------------- menu

  Widget _buildMenu() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Let us look at your memories',
          style: TextStyle(
            color: AppColors.titleNavy,
            fontSize: 28,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Take your time. There are no wrong answers.',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 19),
        ),
        const SizedBox(height: 24),
        _ModeCard(
          title: 'Who is this?',
          subtitle: 'Recognise the people in your photos',
          icon: Icons.face_rounded,
          colors: const [Color(0xFF2B9FE0), Color(0xFF0066BD)],
          onTap: () => _start(RecallSessionMode.whoIsThis),
        ),
        const SizedBox(height: 16),
        _ModeCard(
          title: 'Do you remember?',
          subtitle: _sentPromptCount > 0
              ? 'Revisit special places and moments • $_sentPromptCount from caregiver'
              : 'Revisit special places and moments',
          icon: Icons.photo_album_rounded,
          colors: const [Color(0xFF48BB78), Color(0xFF1DB978)],
          onTap: () => _start(RecallSessionMode.doYouRemember),
        ),
      ],
    );
  }

  Widget _buildEmpty() {
    final who = _mode == RecallSessionMode.whoIsThis;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.photo_library_outlined,
                size: 72, color: AppColors.primary),
            const SizedBox(height: 16),
            Text(
              who
                  ? 'There are no photos with tagged people yet.\nAsk your caregiver to tag people in your photos.'
                  : 'There are no saved memories yet.\nAsk your caregiver to add some photos.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.titleNavy,
                fontSize: 20,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 20),
            _BigButton(
              label: 'Back',
              onPressed: () => setState(() => _stage = _Stage.menu),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------ question

  Widget _photo(SessionQuestion question) => AdaptivePhoto(
    illustrationKey: question.memory.illustrationKey,
    localImagePath: question.memory.localImagePath,
    photoBase64: question.memory.photoBase64,
    photoUrl: question.memory.photoUrl,
    height: 260,
  );

  Widget _progressHeader() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        '${_mode.label}   Question ${_index + 1} of ${_questions.length}',
        style: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 8),
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: LinearProgressIndicator(
          value: _index / _questions.length,
          minHeight: 10,
          color: AppColors.brandTeal,
          backgroundColor: const Color(0xFFDDEBF5),
        ),
      ),
    ],
  );

  Widget _buildQuestion() {
    final question = _question;
    final needsSelfReport = question.askSelfReport && _selfReport == null;

    if (needsSelfReport) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _progressHeader(),
          const SizedBox(height: 16),
          _photo(question),
          const SizedBox(height: 18),
          const Text(
            'Do you remember this day?',
            style: TextStyle(
              color: AppColors.titleNavy,
              fontSize: 27,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          _ChoiceButton(
            label: 'Yes, I do',
            selected: false,
            onTap: () => setState(() => _selfReport = 'yes'),
          ),
          const SizedBox(height: 10),
          _ChoiceButton(
            label: 'A little',
            selected: false,
            onTap: () => setState(() => _selfReport = 'little'),
          ),
          const SizedBox(height: 10),
          _ChoiceButton(
            label: 'Not sure',
            selected: false,
            onTap: () => setState(() => _selfReport = 'unsure'),
          ),
        ],
      );
    }

    final options = _usedHint ? question.hintOptions : question.options;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _progressHeader(),
        const SizedBox(height: 16),
        _photo(question),
        const SizedBox(height: 18),
        Text(
          question.prompt,
          style: const TextStyle(
            color: AppColors.titleNavy,
            fontSize: 26,
            fontWeight: FontWeight.w800,
            height: 1.25,
          ),
        ),
        if (_usedHint) ...[
          const SizedBox(height: 10),
          Text(
            'Hint: ${question.hint}',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 18,
              height: 1.35,
            ),
          ),
        ],
        const SizedBox(height: 14),
        for (final option in options) ...[
          _ChoiceButton(
            label: option,
            selected: _selected == option,
            onTap: () => setState(() => _selected = option),
          ),
          const SizedBox(height: 10),
        ],
        if (!_usedHint)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() {
                _usedHint = true;
                _selected = null;
              }),
              icon: const Icon(Icons.lightbulb_outline_rounded),
              label: const Text('Need a hint?', style: TextStyle(fontSize: 18)),
            ),
          ),
        const SizedBox(height: 6),
        _BigButton(
          label: 'Confirm',
          onPressed: _selected == null ? null : _confirm,
        ),
      ],
    );
  }

  // -------------------------------------------------------------- reveal

  Widget _buildReveal() {
    final question = _question;
    final outcome = _outcomes.last;
    final isLast = _index == _questions.length - 1;
    final message = outcome.correct
        ? (outcome.usedHint
              ? 'Good job! You found it with a little help.'
              : 'Wonderful! You remembered.')
        : "That's okay. Let us remember it together.";
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _photo(question),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: outcome.correct
                ? const Color(0xFFE7F7F1)
                : const Color(0xFFFFF6E0),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    outcome.correct
                        ? Icons.check_circle_rounded
                        : Icons.favorite_rounded,
                    color: outcome.correct
                        ? AppColors.brandTeal
                        : const Color(0xFFF5A623),
                    size: 30,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      message,
                      style: const TextStyle(
                        color: AppColors.titleNavy,
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Answer: ${question.correctAnswer}',
                style: const TextStyle(
                  color: AppColors.titleNavy,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                question.reveal,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 18,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _BigButton(label: isLast ? 'See my results' : 'Next', onPressed: _next),
      ],
    );
  }

  // -------------------------------------------------------------- result

  Widget _buildResult() {
    final result = _result!;
    final score = result.score;
    final message = score >= 80
        ? 'Excellent memory today!'
        : score >= 50
        ? 'Good effort! Keep practising.'
        : 'Thank you for trying. Your caregiver will help you remember.';
    final color = score >= 70
        ? AppColors.brandTeal
        : score >= 50
        ? const Color(0xFFF5A623)
        : const Color(0xFFE5645F);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Center(
          child: SizedBox(
            width: 160,
            height: 160,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 160,
                  height: 160,
                  child: CircularProgressIndicator(
                    value: score / 100,
                    strokeWidth: 14,
                    color: color,
                    backgroundColor: Colors.white,
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$score%',
                      style: const TextStyle(
                        color: AppColors.titleNavy,
                        fontSize: 42,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      '${result.correctCount} of ${result.total}',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: color,
            fontSize: 24,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          result.hintCount == 0
              ? 'You answered without any hints.'
              : 'You used ${result.hintCount} hint${result.hintCount == 1 ? '' : 's'}.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 17),
        ),
        const SizedBox(height: 18),
        for (var i = 0; i < result.outcomes.length; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Icon(
                  result.outcomes[i].correct
                      ? Icons.check_circle_rounded
                      : Icons.circle_outlined,
                  color: result.outcomes[i].correct
                      ? AppColors.brandTeal
                      : const Color(0xFFF5A623),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _questions[i].correctAnswer,
                    style: const TextStyle(
                      color: AppColors.titleNavy,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (result.outcomes[i].usedHint)
                  const Icon(Icons.lightbulb_outline_rounded,
                      color: AppColors.textMuted, size: 20),
              ],
            ),
          ),
        const SizedBox(height: 4),
        Text(
          _saved == null
              ? 'Saving your result...'
              : _saved!
              ? 'Result saved for your caregiver.'
              : 'Could not save the result. Please check your internet.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textMuted, fontSize: 15),
        ),
        const SizedBox(height: 14),
        _BigButton(
          label: 'Try another activity',
          onPressed: () => setState(() => _stage = _Stage.menu),
        ),
        const SizedBox(height: 10),
        TextButton(
          onPressed: () => Navigator.of(context).maybePop(),
          child: const Text('Done', style: TextStyle(fontSize: 19)),
        ),
      ],
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.colors,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final List<Color> colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: colors,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: colors.last.withValues(alpha: 0.35),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(icon, color: Colors.white, size: 36),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(color: Colors.white, fontSize: 16),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_rounded, color: Colors.white),
          ],
        ),
      ),
    );
  }
}

class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 18),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? AppColors.primaryDark : AppColors.border,
            width: 2,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: selected ? Colors.white : AppColors.titleNavy,
            fontSize: 22,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _BigButton extends StatelessWidget {
  const _BigButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 60,
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.brandTeal,
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFFBFD9CF),
          disabledForegroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}
