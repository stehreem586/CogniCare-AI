import 'package:flutter/material.dart';
import '../../../../core/widgets/app_ui_kit.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/constants/app_tokens.dart';
import '../../../../core/constants/app_colors.dart';
import '../../data/mock_therapy_data.dart';

class TherapyPage extends StatelessWidget {
  const TherapyPage({super.key, required this.child, this.bottomNavigationBar});

  final Widget child;
  final Widget? bottomNavigationBar;

  @override
  Widget build(BuildContext context) {
    // Same frame as every other screen (AppScaffold): sky backdrop and
    // content limited to a readable width on tablets and the web.
    return Scaffold(
      backgroundColor: AppColors.bgGradientTop,
      body: AppBackdrop(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSpacing.maxContentWidth,
            ),
            child: child,
          ),
        ),
      ),
      bottomNavigationBar: bottomNavigationBar,
    );
  }
}

class TherapyBackHeader extends StatelessWidget {
  const TherapyBackHeader({super.key, required this.title, this.onBack});

  final String title;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    // The shared header: round back button (pop, or home after a reload)
    // and navy title.
    return AppPageHeader(title: title, onBack: onBack);
  }
}

class TherapyPrimaryButton extends StatelessWidget {
  const TherapyPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: AppColors.splashButtonGradient,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.28),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18),
                const SizedBox(width: 8),
              ],
              Text(
                label,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TherapyOutlineButton extends StatelessWidget {
  const TherapyOutlineButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primaryDark,
          side: const BorderSide(color: AppColors.borderBlue),
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadius.pillAll,
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class TherapyCard extends StatelessWidget {
  const TherapyCard({
    super.key,
    required this.child,
    this.color = Colors.white,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });

  final Widget child;
  final Color color;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.borderSoft, width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadowSoft,
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
    if (onTap == null) return card;
    return GestureDetector(onTap: onTap, child: card);
  }
}

class TherapyIconBubble extends StatelessWidget {
  const TherapyIconBubble({super.key, required this.kind, this.size = 46});

  final TherapyIconKind kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    final spec = switch (kind) {
      TherapyIconKind.leaf => (
        AppColors.cardMint,
        AppColors.accentTeal,
        Icons.spa_rounded,
      ),
      TherapyIconKind.games => (
        AppColors.cardBlue,
        const Color(0xFF3B9AE1),
        Icons.extension_rounded,
      ),
      TherapyIconKind.mindfulness => (
        AppColors.cardPurple,
        AppColors.accentPurple,
        Icons.self_improvement_rounded,
      ),
      TherapyIconKind.reminiscence => (
        AppColors.cardPink,
        AppColors.accentPink,
        Icons.menu_book_rounded,
      ),
      TherapyIconKind.routine => (
        AppColors.infoLight,
        AppColors.accentSky,
        Icons.calendar_today_rounded,
      ),
    };
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: spec.$1, shape: BoxShape.circle),
      child: Icon(spec.$3, color: spec.$2, size: size * 0.48),
    );
  }
}

class TherapyBellButton extends StatelessWidget {
  const TherapyBellButton({super.key, this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 8,
              ),
            ],
          ),
          child: IconButton(
            onPressed: onPressed,
            tooltip: 'Notifications',
            icon: const Icon(
              Icons.notifications_none_rounded,
              color: AppColors.titleNavy,
            ),
          ),
        ),
        Positioned(
          right: 8,
          top: 8,
          child: Container(
            width: 9,
            height: 9,
            decoration: const BoxDecoration(
              color: AppColors.accentTeal,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ],
    );
  }
}

class TherapyBadge extends StatelessWidget {
  const TherapyBadge({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: AppColors.titleNavy,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
