import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/app_ui_kit.dart';

/// A profile menu row. It uses the same gradient tile as the dashboards.
class ProfileMenuItemCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Gradient gradient;

  // Kept so older callers still compile. The gradient tile replaces them.
  final Color iconBgColor;
  final Color iconColor;

  const ProfileMenuItemCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.gradient = AppGradients.blue,
    this.iconBgColor = const Color(0xFFEFF6FF),
    this.iconColor = AppColors.titleNavy,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: AppModuleTile(
        icon: icon,
        title: title,
        subtitle: subtitle,
        onTap: onTap,
        gradient: gradient,
      ),
    );
  }
}
