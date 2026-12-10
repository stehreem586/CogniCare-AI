import 'package:flutter/material.dart';

/// The single colour palette for CogniCare AI. Values come from the splash,
/// login, sign-up and forgot-password screens (the visual reference).
/// Screens must use these tokens (or `Theme.of(context)`) instead of
/// hard-coded colours.
class AppColors {
  AppColors._();

  // ---- Brand ---------------------------------------------------------------
  static const Color primary = Color(0xFF0066BD); // Deep blue for primary actions
  static const Color primaryDark = Color(0xFF004E92);
  static const Color primaryLight = Color(0xFFEBF4FC);
  static const Color primarySoft = Color(0xFFBFDBFE); // borders on blue tiles
  static const Color titleNavy = Color(0xFF0A3967); // "CogniCare" text color
  static const Color navyDeep = Color(0xFF0F325E); // headings on light cards
  static const Color brandTeal = Color(0xFF1DB978); // "AI" green/teal color
  static const Color taglineBlue = Color(0xFF0066CC); // Tagline text color

  // Splash Screen Palette
  static const Color splashButtonTop = Color(0xFF0A60C2);
  static const Color splashButtonBottom = Color(0xFF074393);
  static const Color splashTeal = Color(0xFF0099A8);
  static const Color splashTaglineNavy = Color(0xFF143558);
  static const LinearGradient splashButtonGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [splashButtonTop, splashButtonBottom],
  );

  // ---- Text ----------------------------------------------------------------
  static const Color textPrimary = Color(0xFF1E293B);
  static const Color textSecondary = Color(0xFF475569);
  static const Color textMuted = Color(0xFF64748B);
  static const Color textBody = Color(0xFF5B738C); // body copy on tinted cards
  static const Color textSubtle = Color(0xFF7A90A8); // captions, hints
  static const Color textDisabled = Color(0xFF94A3B8);

  // ---- Surfaces --------------------------------------------------------------
  static const Color surface = Colors.white;
  static const Color surfaceMuted = Color(0xFFF8FAFC);
  static const Color surfaceSubtle = Color(0xFFF1F5F9);
  static const Color surfaceBlue = Color(0xFFEFF6FF);
  static const Color bgGradientTop = Color(0xFFF2F8FE);
  static const Color bgGradientBottom = Color(0xFFFFFFFF);

  // ---- Borders -------------------------------------------------------------
  static const Color border = Color(0xFFE2E8F0);
  static const Color borderSoft = Color(0xFFE2EEF8); // card outlines
  static const Color borderStrong = Color(0xFFCBD5E1);
  static const Color borderBlue = Color(0xFFCDE3F5); // pill inputs

  // ---- Status --------------------------------------------------------------
  static const Color success = Color(0xFF2EAA55);
  static const Color successDark = Color(0xFF1E6B38);
  static const Color successLight = Color(0xFFE7F7F1);
  static const Color warning = Color(0xFFF5A623);
  static const Color warningDark = Color(0xFFB54708);
  static const Color warningLight = Color(0xFFFFF4E5);
  static const Color error = Color(0xFFEF4444);
  static const Color errorDark = Color(0xFFB42318);
  static const Color errorLight = Color(0xFFFFF1F0);
  static const Color info = Color(0xFF2563EB);
  static const Color infoLight = Color(0xFFEAF4FF);

  // ---- Accents (module tiles, charts, chips) ---------------------------------
  static const Color accentTeal = Color(0xFF2EC4A0);
  static const Color accentSky = Color(0xFF5B9DEF);
  static const Color accentPurple = Color(0xFF9B6BDB);
  static const Color accentPink = Color(0xFFE56B9A);
  static const Color accentAmber = Color(0xFFF0A100);

  // Pastel card fills (soft tiles on dashboards and activity lists).
  static const Color cardMint = Color(0xFFECF8F4);
  static const Color cardBlue = Color(0xFFECF5FC);
  static const Color cardPurple = Color(0xFFF4ECFB);
  static const Color cardPeach = Color(0xFFFFF4E5);
  static const Color cardPink = Color(0xFFFDECF2);
  static const Color cardYellow = Color(0xFFFFF6D8);

  // ---- Shadows -------------------------------------------------------------
  static const Color shadow = Color(0x290B4F91);
  static const Color shadowSoft = Color(0x140B4F91);
  static const Color scrim = Color(0xCC000000);
  static const Color heroShadow = Color(0x40074393);

  /// Secondary text on the blue hero gradient.
  static const Color onHeroMuted = Color(0xFFD6E8F8);

  /// Light page background used behind every app screen.
  static const LinearGradient pageGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [bgGradientTop, Color(0xFFF8FBFE), bgGradientBottom],
    stops: [0, 0.35, 1],
  );
}
