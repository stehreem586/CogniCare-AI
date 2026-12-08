import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/app_ui_kit.dart';

class PatientSummaryCard extends StatelessWidget {
  final String patientName;
  final String dementiaStage;
  final String relationship;
  final String? photoBase64;
  final VoidCallback? onViewDetails;

  const PatientSummaryCard({
    super.key,
    required this.patientName,
    this.dementiaStage = 'Unspecified',
    this.relationship = 'Linked Patient',
    this.photoBase64,
    this.onViewDetails,
  });

  @override
  Widget build(BuildContext context) {
    final stageSet = dementiaStage != 'Unspecified' && dementiaStage.isNotEmpty;
    return AppCard(
      onTap: onViewDetails,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          AppAvatar(name: patientName, photoBase64: photoBase64, size: 56),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  patientName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.titleNavy,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    AppChip(
                      stageSet ? 'Stage: $dementiaStage' : 'Stage: not set',
                      color: stageSet ? AppColors.brandTeal : AppColors.textMuted,
                    ),
                    Text(
                      relationship,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (onViewDetails != null)
            Container(
              width: 38,
              height: 38,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primaryLight,
              ),
              child: const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.primary,
              ),
            ),
        ],
      ),
    );
  }
}
