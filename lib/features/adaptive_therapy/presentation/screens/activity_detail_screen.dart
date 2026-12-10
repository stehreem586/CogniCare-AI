import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../data/mock_therapy_data.dart';
import '../../data/therapy_progress.dart';
import '../widgets/therapy_common.dart';

class ActivityDetailScreen extends StatefulWidget {
  const ActivityDetailScreen({
    super.key,
    this.activity = MockTherapyCatalog.breathing,
    required this.onStart,
    this.patientId,
  });

  final TherapyActivity activity;
  final VoidCallback onStart;

  /// Whose "saved for later" list to use; defaults to the signed-in user.
  final String? patientId;

  @override
  State<ActivityDetailScreen> createState() => _ActivityDetailScreenState();
}

class _ActivityDetailScreenState extends State<ActivityDetailScreen> {
  bool _saved = false;
  bool _busy = false;

  TherapyActivity get activity => widget.activity;

  String? get _patientId => widget.patientId ?? TherapyProgress.signedInUid();

  @override
  void initState() {
    super.initState();
    final store = TherapyProgress.store;
    final id = _patientId;
    if (store == null || id == null) return;
    store.savedActivityIds(id).then((ids) {
      if (mounted) setState(() => _saved = ids.contains(activity.id));
    }, onError: (_) {});
  }

  Future<void> _toggleSaved() async {
    final store = TherapyProgress.store;
    final id = _patientId;
    final messenger = ScaffoldMessenger.of(context);
    if (store == null || id == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Sign in to save activities.')),
      );
      return;
    }
    final next = !_saved;
    setState(() => _busy = true);
    try {
      await store.setSaved(id, activity.id, next);
      if (!mounted) return;
      setState(() => _saved = next);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            next
                ? 'Saved. You will find it on your therapy page.'
                : 'Removed from saved activities.',
          ),
        ),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not save. Please try again.')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return TherapyPage(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            children: [
              const TherapyBackHeader(title: 'Activity Details'),
              // Details scroll on small screens; the buttons stay visible.
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      const SizedBox(height: 12),
                      TherapyIconBubble(kind: activity.iconKind, size: 86),
                      const SizedBox(height: 16),
                      Text(
                        activity.title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.titleNavy,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.spa_rounded,
                            size: 16,
                            color: AppColors.brandTeal,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${activity.category}   •   ${activity.durationLabel}',
                            style: const TextStyle(
                              color: AppColors.brandTeal,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Description',
                          style: TextStyle(
                            color: AppColors.titleNavy,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          activity.description,
                          style: const TextStyle(
                            color: AppColors.textBody,
                            fontSize: 14.5,
                            height: 1.45,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Benefits',
                          style: TextStyle(
                            color: AppColors.titleNavy,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      for (final benefit in activity.benefits)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.check_circle_rounded,
                                color: AppColors.brandTeal,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                benefit,
                                style: const TextStyle(
                                  color: AppColors.textBody,
                                  fontSize: 14.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TherapyPrimaryButton(
                label: 'Start Activity',
                onPressed: widget.onStart,
              ),
              const SizedBox(height: 12),
              TherapyOutlineButton(
                label: _saved ? 'Saved  ✓  (tap to remove)' : 'Save for Later',
                onPressed: _busy ? () {} : _toggleSaved,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
