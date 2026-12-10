import 'package:flutter/material.dart';

import 'app_bottom_nav.dart';

/// Home / Profile bar driven by an index callback.
///
/// Screens use [AppBottomNav], which navigates by itself; this wrapper keeps
/// the older callback API and shares the same look ([AppNavBarFrame]).
class CogniCareBottomBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int>? onTap;
  final bool isCaregiver;

  const CogniCareBottomBar({
    super.key,
    this.currentIndex = 0,
    this.onTap,
    this.isCaregiver = false,
  });

  @override
  Widget build(BuildContext context) => AppNavBarFrame(
    compact: true,
    children: [
      AppNavBarButton(
        label: 'Home',
        icon: Icons.home_outlined,
        activeIcon: Icons.home_rounded,
        selected: currentIndex == 0,
        onTap: () => onTap?.call(0),
      ),
      AppNavBarButton(
        label: 'Profile',
        icon: Icons.person_outline_rounded,
        activeIcon: Icons.person_rounded,
        selected: currentIndex == 1,
        onTap: () => onTap?.call(1),
      ),
    ],
  );
}
