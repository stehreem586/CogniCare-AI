import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_tokens.dart';

/// Standard dialogs and bottom sheets. Styling comes from the theme
/// (dialogTheme / bottomSheetTheme); screens should not build their own
/// confirmation dialogs.
class AppDialogs {
  AppDialogs._();

  /// Asks a yes/no question. Returns true only when confirmed.
  static Future<bool> confirm(
    BuildContext context, {
    required String title,
    required String message,
    String confirmLabel = 'Confirm',
    String cancelLabel = 'Cancel',
    bool destructive = false,
    IconData? icon,
  }) async {
    final accent = destructive ? AppColors.error : AppColors.primary;
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: icon == null
            ? null
            : CircleAvatar(
                radius: 26,
                backgroundColor: accent.withValues(alpha: 0.1),
                child: Icon(icon, color: accent, size: 26),
              ),
        title: Text(title, textAlign: icon == null ? null : TextAlign.center),
        content: Text(message),
        actionsPadding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.md,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            style: TextButton.styleFrom(foregroundColor: AppColors.textMuted),
            child: Text(cancelLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              shape: const StadiumBorder(),
            ),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  /// Shows a message with a single OK button.
  static Future<void> message(
    BuildContext context, {
    required String title,
    required String message,
    String okLabel = 'OK',
  }) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          style: FilledButton.styleFrom(shape: const StadiumBorder()),
          child: Text(okLabel),
        ),
      ],
    ),
  );

  /// Shows a standard bottom sheet (drag handle, rounded top, safe area).
  static Future<T?> sheet<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    bool isScrollControlled = true,
  }) => showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    useSafeArea: true,
    builder: (context) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: builder(context),
    ),
  );
}
