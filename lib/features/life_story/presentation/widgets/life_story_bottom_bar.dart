import 'package:flutter/material.dart';

import '../../../../app/app_navigator.dart';
import '../../../../app/route_args.dart';
import '../../../../app/routes.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_tokens.dart';

/// Switches between the sections of one patient's life story.
///
/// * Caregiver: Overview, Library, Timeline, Map, Recall, plus "Add memory".
/// * Patient: Overview, Timeline, Relatives, Activities (all read-only).
///
/// Sections replace each other (no growing back stack) and always carry the
/// patient id in the URL, so a reload keeps the same patient.
///
/// Section indexes: 0 overview, 1 library, 2 timeline, 3 map, 4 recall.
class LifeStoryBottomBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int>? onTap;
  final bool readOnly;
  final String? patientId;
  final String? patientName;

  const LifeStoryBottomBar({
    super.key,
    required this.currentIndex,
    this.onTap,
    this.readOnly = false,
    this.patientId,
    this.patientName,
  });

  static const _routes = [
    AppRoutes.lifeStoryHub,
    AppRoutes.memoryLibrary,
    AppRoutes.lifeTimeline,
    AppRoutes.relationshipMap,
    AppRoutes.recallPrompts,
  ];

  void _open(BuildContext context, int index) {
    onTap?.call(index);
    if (index == currentIndex) return;
    final id = patientId?.trim() ?? '';
    final route = _routes[index];
    if (id.isEmpty) {
      Navigator.of(context).pushReplacementNamed(route);
      return;
    }
    final args = PatientArgs(patientId: id, patientName: patientName);
    Navigator.of(context).pushReplacementNamed(
      AppRoutes.withQuery(route, args.toQuery()),
      arguments: args,
    );
  }

  @override
  Widget build(BuildContext context) {
    final sections = readOnly
        ? const [
            (0, 'Overview', Icons.home_rounded),
            (2, 'Timeline', Icons.schedule_rounded),
            (3, 'Relatives', Icons.people_rounded),
            (4, 'Activities', Icons.psychology_rounded),
          ]
        : const [
            (0, 'Overview', Icons.home_rounded),
            (1, 'Library', Icons.photo_library_rounded),
            (2, 'Timeline', Icons.schedule_rounded),
            (3, 'Map', Icons.hub_rounded),
            (4, 'Recall', Icons.psychology_rounded),
          ];

    final strip = DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          child: Row(
            children: [
              for (final (index, label, icon) in sections)
                Expanded(
                  child: _SectionButton(
                    label: label,
                    icon: icon,
                    selected: index == currentIndex,
                    onTap: () => _open(context, index),
                  ),
                ),
              if (!readOnly && (patientId?.trim().isNotEmpty ?? false))
                Tooltip(
                  message: 'Add memory',
                  child: FilledButton(
                    onPressed: () => AppNavigator.toMemoryForm(
                      context,
                      patientId: patientId!.trim(),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.success,
                      shape: const CircleBorder(),
                      padding: const EdgeInsets.all(12),
                      minimumSize: const Size(48, 48),
                    ),
                    child: const Icon(Icons.add_rounded, size: 26),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    return strip;
  }
}

/// One section of the bar: icon above a short label, equal width, so every
/// section fits on a phone without scrolling sideways.
class _SectionButton extends StatelessWidget {
  const _SectionButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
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
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                decoration: BoxDecoration(
                  color: selected ? AppColors.primaryLight : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, size: 22, color: color),
              ),
              const SizedBox(height: 3),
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
      ),
    );
  }
}
