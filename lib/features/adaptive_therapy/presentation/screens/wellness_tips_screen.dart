import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../data/mock_therapy_data.dart';
import '../widgets/therapy_common.dart';

class WellnessTipsScreen extends StatefulWidget {
  const WellnessTipsScreen({super.key, this.showBack = false});

  final bool showBack;

  @override
  State<WellnessTipsScreen> createState() => _WellnessTipsScreenState();
}

class _WellnessTipsScreenState extends State<WellnessTipsScreen> {
  String _filter = 'All';

  @override
  Widget build(BuildContext context) {
    final tips = MockTherapyCatalog.tips
        .where((t) => _filter == 'All' || t.category == _filter)
        .toList();

    // Always a page of its own: Scaffold + backdrop (TherapyPage), so text
    // has a Material ancestor and the page matches the rest of the app.
    return TherapyPage(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            const TherapyBackHeader(title: 'Wellness tips'),
            TherapyCard(
              color: AppColors.cardYellow,
              child: Row(
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.lightbulb_rounded,
                      color: AppColors.accentAmber,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Small steps make\na big difference!',
                          style: TextStyle(
                            color: AppColors.titleNavy,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            height: 1.2,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Here are some tips to help you feel better today.',
                          style: TextStyle(
                            color: AppColors.textBody,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                for (final chip in ['All', 'Mood', 'Sleep', 'Health']) ...[
                  _FilterChip(
                    label: chip,
                    selected: _filter == chip,
                    onTap: () => setState(() => _filter = chip),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
            const SizedBox(height: 16),
            for (final tip in tips) ...[
              TherapyCard(
                child: Row(
                  children: [
                    _TipIcon(kind: tip.iconKind),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tip.title,
                            style: const TextStyle(
                              color: AppColors.titleNavy,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            tip.body,
                            style: const TextStyle(
                              color: AppColors.textBody,
                              fontSize: 13,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.textSubtle,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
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
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.onHeroMuted,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : AppColors.titleNavy,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

class _TipIcon extends StatelessWidget {
  const _TipIcon({required this.kind});

  final TipIconKind kind;

  @override
  Widget build(BuildContext context) {
    final spec = switch (kind) {
      TipIconKind.water => (
        AppColors.cardBlue,
        const Color(0xFF3B9AE1),
        Icons.water_drop_rounded,
      ),
      TipIconKind.sleep => (
        AppColors.cardPurple,
        AppColors.accentPurple,
        Icons.nightlight_round,
      ),
      TipIconKind.move => (
        AppColors.cardPink,
        AppColors.accentPink,
        Icons.favorite_rounded,
      ),
    };
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(color: spec.$1, shape: BoxShape.circle),
      child: Icon(spec.$3, color: spec.$2),
    );
  }
}
