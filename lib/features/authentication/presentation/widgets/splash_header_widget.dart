import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../../core/constants/app_constants.dart';

class SplashHeaderWidget extends StatelessWidget {
  const SplashHeaderWidget({
    super.key,
    this.compact = false,
    this.maxWidth,
    this.maxHeight,
  });

  final bool compact;
  final double? maxWidth;
  final double? maxHeight;

  // Normalized vertical bounds in CogniCare AI Logo.png (1024x1536):
  // - Brain + "CogniCare AI" ends at Y=1125; blank gap Y=1126..1152
  // - "— Remember • Reconnect • Thrive —" sits at Y=1153..1195 (omitted here)
  // - Curved swoosh spans Y=1228..1316 (blank gap above at Y=1196..1227)
  static const double _topStart = 232 / 1536;
  static const double _topEnd = 1138 / 1536;
  static const double _swooshStart = 1218 / 1536;
  static const double _swooshEnd = 1326 / 1536;

  Widget _buildLogoSlice({
    required double logoWidth,
    required double rawLogoHeight,
    required double yStart,
    required double yEnd,
    Widget Function(BuildContext, Object, StackTrace?)? errorBuilder,
  }) {
    return SizedBox(
      width: logoWidth,
      height: (yEnd - yStart) * rawLogoHeight,
      child: ClipRect(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              top: -yStart * rawLogoHeight,
              left: 0,
              right: 0,
              height: rawLogoHeight,
              child: Image.asset(
                AppAssets.logo,
                width: logoWidth,
                height: rawLogoHeight,
                fit: BoxFit.contain,
                errorBuilder: errorBuilder,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFallbackLogo(
    BuildContext context,
    Object error,
    StackTrace? stackTrace,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.psychology,
          size: 112,
          color: AppColors.primary,
        ),
        const SizedBox(height: 12),
        RichText(
          textAlign: TextAlign.center,
          text: const TextSpan(
            children: [
              TextSpan(
                text: AppStrings.appTitlePrefix,
                style: TextStyle(
                  color: AppColors.titleNavy,
                  fontSize: 34,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.5,
                ),
              ),
              TextSpan(
                text: AppStrings.appTitleSuffix,
                style: TextStyle(
                  color: AppColors.brandTeal,
                  fontSize: 34,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final availW = maxWidth ?? 380.0;
    final availH = maxHeight ?? (compact ? 600.0 : 800.0);

    const combinedHeightRatio =
        (_topEnd - _topStart) + (_swooshEnd - _swooshStart);
    const effectiveAspectHeightFactor = 1.5 * combinedHeightRatio; // ~0.99

    final maxWByWidth = availW * 0.96;
    final maxWByHeight =
        (availH * (compact ? 0.44 : 0.50)) / effectiveAspectHeightFactor;
    final logoWidth = math
        .min(maxWByWidth, math.min(maxWByHeight, 390.0))
        .clamp(0.0, 390.0);
    final rawLogoHeight = logoWidth * 1.5;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Brain + "CogniCare AI"
        _buildLogoSlice(
          logoWidth: logoWidth,
          rawLogoHeight: rawLogoHeight,
          yStart: _topStart,
          yEnd: _topEnd,
          errorBuilder: _buildFallbackLogo,
        ),
        // Curved swoosh beneath "CogniCare AI"
        _buildLogoSlice(
          logoWidth: logoWidth,
          rawLogoHeight: rawLogoHeight,
          yStart: _swooshStart,
          yEnd: _swooshEnd,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
        const SizedBox(height: 6),

        // Tagline
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 24.0),
          child: Text(
            AppStrings.tagline,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xFF143558),
              fontSize: 16.5,
              fontStyle: FontStyle.italic,
              fontWeight: FontWeight.w500,
              height: 1.35,
              letterSpacing: 0.1,
            ),
          ),
        ),
      ],
    );
  }
}
