import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';

import '../../data/mock_therapy_data.dart';
import '../widgets/therapy_common.dart';

class RecommendationTypesScreen extends StatelessWidget {
  const RecommendationTypesScreen({
    super.key,
    required this.onSelect,
    this.items,
  });

  final void Function(TherapyTypeItem item) onSelect;
  final List<TherapyTypeItem>? items;

  @override
  Widget build(BuildContext context) {
    final sourceItems = items != null && items!.isNotEmpty ? items! : MockTherapyCatalog.types;

    return TherapyPage(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const TherapyBackHeader(title: 'All activities'),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Choose what you would like to focus on today.',
                    style: TextStyle(color: AppColors.textBody, fontSize: 14.5),
                  ),
                ],
              ),
            ),
            Expanded(
              child: sourceItems.isEmpty
                  ? const Center(
                      child: Text(
                        'No recommendations are available yet.',
                        style: TextStyle(color: AppColors.textBody),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                      itemCount: sourceItems.length,
                      separatorBuilder: (context, index) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final item = sourceItems[index];
                        return TherapyCard(
                          onTap: () => onSelect(item),
                          child: Row(
                            children: [
                              TherapyIconBubble(kind: item.iconKind, size: 52),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.title,
                                      style: const TextStyle(
                                        color: AppColors.titleNavy,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      item.subtitle,
                                      style: const TextStyle(color: AppColors.textBody, fontSize: 13),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right_rounded, color: AppColors.textSubtle),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
