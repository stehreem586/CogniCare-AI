import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../services/auth_state_service.dart';
import '../constants/app_colors.dart';
import '../constants/app_tokens.dart';
import '../constants/role_constants.dart';

/// Top-level destinations: Home and Profile for both roles.
///
/// Every module is reached from the home screen, exactly once, so the bar
/// never repeats what the home screen shows.
enum AppNavTab { home, profile }

class _NavItem {
  const _NavItem(this.tab, this.label, this.icon, this.activeIcon, this.route);
  final AppNavTab tab;
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final String route;
}

/// The one bottom navigation bar of the app, configured per role.
///
/// * Patient: Home (their modules), Profile (personal, health, care team).
/// * Caregiver: Home (their patients), Profile. Everything about a patient is
///   reached from that patient's page, so it always has a patient selected.
///
/// Tabs keep a short back stack: home, then at most one tab page on top.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({super.key, required this.current, this.role});

  final AppNavTab current;

  /// Defaults to the signed-in user's role.
  final String? role;

  static const _patient = [
    _NavItem(AppNavTab.home, 'Home', Icons.home_outlined, Icons.home_rounded,
        AppRoutes.patientHome),
    _NavItem(AppNavTab.profile, 'Profile', Icons.person_outline_rounded,
        Icons.person_rounded, AppRoutes.patientProfile),
  ];

  static const _caregiver = [
    _NavItem(AppNavTab.home, 'Home', Icons.home_outlined, Icons.home_rounded,
        AppRoutes.caregiverHome),
    _NavItem(AppNavTab.profile, 'Profile', Icons.person_outline_rounded,
        Icons.person_rounded, AppRoutes.caregiverProfile),
  ];

  void _open(BuildContext context, _NavItem item, String home) {
    if (item.tab == current) return;
    final nav = Navigator.of(context);
    if (item.tab == AppNavTab.home) {
      nav.pushNamedAndRemoveUntil(home, (_) => false);
    } else {
      nav.pushNamedAndRemoveUntil(
        item.route,
        (r) => r.settings.name == home,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = role ?? AuthStateService.instance.currentUserProfile?.role;
    final isCaregiver = r == RoleConstants.caregiver;
    final items = isCaregiver ? _caregiver : _patient;
    final home = AppRoutes.homeFor(r);

    return AppNavBarFrame(
      compact: true,
      children: [
        for (final item in items)
          AppNavBarButton(
            label: item.label,
            icon: item.icon,
            activeIcon: item.activeIcon,
            selected: item.tab == current,
            onTap: () => _open(context, item, home),
          ),
      ],
    );
  }
}

/// The floating white pill that holds the navigation buttons.
class AppNavBarFrame extends StatelessWidget {
  const AppNavBarFrame({
    super.key,
    required this.children,
    this.compact = false,
  });

  final List<Widget> children;

  /// Fewer items: the pill is inset further from the screen edges.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final side = compact ? 40.0 : AppSpacing.md;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(side, 0, side, AppSpacing.sm),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Container(
              height: 68,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: AppColors.borderSoft),
                boxShadow: const [
                  BoxShadow(
                    color: AppColors.shadow,
                    blurRadius: 24,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
              child: Row(
                children: [
                  for (final child in children) Expanded(child: child),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One destination in [AppNavBarFrame].
class AppNavBarButton extends StatelessWidget {
  const AppNavBarButton({
    super.key,
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.primary : AppColors.textMuted;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 46,
              height: 30,
              decoration: BoxDecoration(
                color: selected ? AppColors.primaryLight : Colors.transparent,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(
                selected ? activeIcon : icon,
                color: color,
                size: 24,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
