import 'package:flutter/material.dart';
import '../../../../core/constants/app_constants.dart';

/// Displays the full-screen splash background artwork behind the splash UI.
class SplashBackground extends StatelessWidget {
  const SplashBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: Image.asset(
            AppAssets.splashBackground,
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
                      Color(0xFF286AA6),
                      Color(0xFF72B4DF),
                      Color(0xFFD6EAF7),
                      Color(0xFF0A3260),
                    ],
                    stops: [0.0, 0.35, 0.68, 1.0],
                  ),
                ),
              );
            },
          ),
        ),
        // Soft light wash so the background stays airy and foreground logo, text, and button stay focused.
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withValues(alpha: 0.36),
                    Colors.white.withValues(alpha: 0.44),
                    Colors.white.withValues(alpha: 0.34),
                    Colors.white.withValues(alpha: 0.18),
                  ],
                  stops: const [0.0, 0.38, 0.68, 1.0],
                ),
              ),
            ),
          ),
        ),
        // Extra soft center halo behind the brain logo and tagline.
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.22),
                  radius: 0.72,
                  colors: [
                    Colors.white.withValues(alpha: 0.34),
                    Colors.white.withValues(alpha: 0.14),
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
