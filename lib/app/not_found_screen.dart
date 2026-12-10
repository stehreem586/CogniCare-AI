import 'package:flutter/material.dart';

import '../core/constants/app_tokens.dart';
import '../core/widgets/app_button.dart';
import '../core/widgets/app_scaffold.dart';
import '../core/widgets/app_ui_kit.dart';
import '../core/constants/app_colors.dart';
import '../services/auth_state_service.dart';
import 'app_navigator.dart';
import 'routes.dart';

/// Shown for any URL the app does not know.
class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key, this.path});

  final String? path;

  @override
  Widget build(BuildContext context) {
    final signedIn = AuthStateService.instance.currentUserProfile != null;
    return AppScaffold(
      title: 'Page not found',
      onBack: () => signedIn
          ? AppNavigator.goHome(context)
          : AppNavigator.resetTo(context, AppRoutes.splash),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppEmptyState(
              icon: Icons.explore_off_rounded,
              title: "We couldn't find that page",
              message: 'The link may be old or mistyped.',
            ),
            const SizedBox(height: AppSpacing.xl),
            AppButton(
              text: signedIn ? 'Go to my home' : 'Go to start',
              gradient: AppColors.splashButtonGradient,
              onPressed: () => signedIn
                  ? AppNavigator.goHome(context)
                  : AppNavigator.resetTo(context, AppRoutes.splash),
            ),
          ],
        ),
      ),
    );
  }
}
