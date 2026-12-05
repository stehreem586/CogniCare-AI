import 'package:flutter/material.dart';
import '../../../../core/utils/snackbar_utils.dart';
import '../../data/models/memory_model.dart';
import '../../domain/repositories/memory_repository.dart';
import '../screens/new_memory_screen.dart';

/// Shared Edit and Delete action helpers and buttons for caregiver memory views.
class MemoryDetailActions extends StatelessWidget {
  final MemoryModel memory;
  final String patientId;
  final MemoryRepository memoryRepository;
  final ValueChanged<MemoryModel> onEdited;
  final VoidCallback onDeleted;

  const MemoryDetailActions({
    super.key,
    required this.memory,
    required this.patientId,
    required this.memoryRepository,
    required this.onEdited,
    required this.onDeleted,
  });

  static Future<void> editMemory(
    BuildContext context, {
    required MemoryModel memory,
    required String patientId,
    required MemoryRepository memoryRepository,
    required ValueChanged<MemoryModel> onEdited,
    bool closeBottomSheet = false,
  }) async {
    final navigator = Navigator.of(context);
    if (closeBottomSheet) {
      navigator.pop();
    }
    final updated = await navigator.push<MemoryModel>(
      MaterialPageRoute(
        builder: (_) => NewMemoryScreen(
          memoryRepository: memoryRepository,
          patientId: memory.patientId.isNotEmpty ? memory.patientId : patientId,
          existingMemory: memory,
        ),
      ),
    );
    if (updated != null) {
      onEdited(updated);
    }
  }

  static Future<void> deleteMemory(
    BuildContext context, {
    required MemoryModel memory,
    required String patientId,
    required MemoryRepository memoryRepository,
    required VoidCallback onDeleted,
    bool closeBottomSheet = false,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Delete memory?'),
        content: Text(
          'Are you sure you want to delete "${memory.title}"? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    final targetPatientId =
        memory.patientId.isNotEmpty ? memory.patientId : patientId;

    try {
      await memoryRepository.deleteMemory(
        memoryId: memory.id,
        patientId: targetPatientId,
      );
      if (!context.mounted) return;
      if (closeBottomSheet) {
        Navigator.of(context).pop();
      }
      onDeleted();
      SnackbarUtils.showSuccess(context, 'Memory deleted.');
    } catch (e) {
      if (!context.mounted) return;
      SnackbarUtils.showError(context, 'Failed to delete memory: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => editMemory(
              context,
              memory: memory,
              patientId: patientId,
              memoryRepository: memoryRepository,
              onEdited: onEdited,
              closeBottomSheet: true,
            ),
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text(
              'Edit',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF0066BD),
              side: const BorderSide(color: Color(0xFFBFDBFE), width: 1.3),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => deleteMemory(
              context,
              memory: memory,
              patientId: patientId,
              memoryRepository: memoryRepository,
              onDeleted: onDeleted,
              closeBottomSheet: true,
            ),
            icon: const Icon(Icons.delete_outline_rounded, size: 18),
            label: const Text(
              'Delete',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.red.shade700,
              side: BorderSide(color: Colors.red.shade200, width: 1.3),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Compact circular Edit / Delete overlay buttons shown on caregiver memory cards.
class MemoryCardActionOverlay extends StatelessWidget {
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const MemoryCardActionOverlay({super.key, this.onEdit, this.onDelete});

  @override
  Widget build(BuildContext context) {
    if (onEdit == null && onDelete == null) {
      return const SizedBox.shrink();
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onEdit != null)
          _OverlayIconButton(
            icon: Icons.edit_outlined,
            tooltip: 'Edit memory',
            onTap: onEdit!,
          ),
        if (onEdit != null && onDelete != null) const SizedBox(width: 6),
        if (onDelete != null)
          _OverlayIconButton(
            icon: Icons.delete_outline_rounded,
            tooltip: 'Delete memory',
            iconColor: const Color(0xFFFCA5A5),
            onTap: onDelete!,
          ),
      ],
    );
  }
}

class _OverlayIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final Color iconColor;
  final VoidCallback onTap;

  const _OverlayIconButton({
    required this.icon,
    required this.tooltip,
    this.iconColor = Colors.white,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.black.withValues(alpha: 0.56),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Icon(icon, size: 17, color: iconColor),
          ),
        ),
      ),
    );
  }
}
