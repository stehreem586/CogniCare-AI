import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Brand Colors
  static const Color primary = Color(0xFF0066BD); // Deep blue for primary actions
  static const Color primaryDark = Color(0xFF004E92);
  static const Color primaryLight = Color(0xFFEBF4FC);
  static const Color titleNavy = Color(0xFF0A3967); // "CogniCare" text color
  static const Color brandTeal = Color(0xFF1DB978);  // "AI" green/teal color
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

  // Neutral & Body Colors
  static const Color textPrimary = Color(0xFF1E293B);
  static const Color textSecondary = Color(0xFF475569);
  static const Color textMuted = Color(0xFF64748B);

  // Background Gradient
  static const Color bgGradientTop = Color(0xFFF2F8FE);
  static const Color bgGradientBottom = Color(0xFFFFFFFF);

  // Border & Divider
  static const Color border = Color(0xFFE2E8F0);
}
