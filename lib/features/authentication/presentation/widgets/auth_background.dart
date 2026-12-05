import 'package:flutter/material.dart';
import '../../../../app/routes.dart';
import '../../../../core/constants/app_colors.dart';

/// Navigates back to an existing [SplashScreen] in the stack, or resets to
/// [AppRoutes.splash] if it is not currently below the active route.
void navigateBackToSplash(BuildContext context) {
  final navigator = Navigator.of(context);
  var foundSplash = false;
  navigator.popUntil((route) {
    if (!route.isCurrent && route.settings.name == AppRoutes.splash) {
      foundSplash = true;
      return true;
    }
    return route.isFirst;
  });
  if (!foundSplash) {
    navigator.pushNamedAndRemoveUntil(
      AppRoutes.splash,
      (route) => false,
    );
  }
}

/// Top-left back arrow button used on authentication screens to return to
/// [SplashScreen].
class AuthBackButton extends StatelessWidget {
  const AuthBackButton({super.key, this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(left: 12.0, top: 8.0),
        child: IconButton(
          onPressed: onPressed ?? () => navigateBackToSplash(context),
          style: IconButton.styleFrom(
            backgroundColor: Colors.white.withValues(alpha: 0.72),
          ),
          icon: const Icon(
            Icons.chevron_left_rounded,
            size: 30,
            color: AppColors.titleNavy,
          ),
          tooltip: 'Back',
        ),
      ),
    );
  }
}

/// Displays one of the soft CogniCare AI sky/neural background assets behind
/// authentication screens with a light wash so foreground text stays crisp.
class AuthBackground extends StatelessWidget {
  const AuthBackground({
    super.key,
    required this.assetPath,
    required this.child,
  });

  final String assetPath;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: Image.asset(
            assetPath,
            fit: BoxFit.fill,
            width: double.infinity,
            height: double.infinity,
            alignment: Alignment.center,
            errorBuilder: (context, error, stackTrace) {
              return const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xFFCDE7FA),
                      Color(0xFFF2F8FE),
                      Color(0xFFAED7F4),
                    ],
                    stops: [0.0, 0.5, 1.0],
                  ),
                ),
              );
            },
          ),
        ),
        // Soften the full artwork evenly while keeping dark text legible over bottom waves.
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withValues(alpha: 0.44),
                    Colors.white.withValues(alpha: 0.62),
                    Colors.white.withValues(alpha: 0.60),
                    Colors.white.withValues(alpha: 0.66),
                  ],
                  stops: const [0.0, 0.32, 0.72, 1.0],
                ),
              ),
            ),
          ),
        ),
        // Extra frosted halo behind central form fields and headings.
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.08),
                  radius: 0.82,
                  colors: [
                    Colors.white.withValues(alpha: 0.38),
                    Colors.white.withValues(alpha: 0.16),
                    Colors.white.withValues(alpha: 0.0),
                  ],
                  stops: const [0.0, 0.55, 1.0],
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}
