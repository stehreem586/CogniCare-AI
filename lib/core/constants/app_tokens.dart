import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Spacing scale (logical pixels). Use these instead of ad-hoc numbers.
class AppSpacing {
  AppSpacing._();

  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;

  /// Horizontal padding of page content.
  static const double page = 20;

  /// Content never grows wider than this (tablets and web).
  static const double maxContentWidth = 640;

  static const EdgeInsets pagePadding = EdgeInsets.fromLTRB(page, 8, page, 24);
}

/// Corner radii.
class AppRadius {
  AppRadius._();

  static const double sm = 10;
  static const double md = 16;
  static const double lg = 22;
  static const double xl = 28;
  static const double pill = 26;

  static const BorderRadius smAll = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius mdAll = BorderRadius.all(Radius.circular(md));
  static const BorderRadius lgAll = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius xlAll = BorderRadius.all(Radius.circular(xl));
  static const BorderRadius pillAll = BorderRadius.all(Radius.circular(pill));
}

/// Text styles, matching the login / sign-up screens.
class AppTextStyles {
  AppTextStyles._();

  static const TextStyle display = TextStyle(
    color: AppColors.titleNavy,
    fontSize: 28,
    fontWeight: FontWeight.bold,
    letterSpacing: -0.4,
  );
  static const TextStyle pageTitle = TextStyle(
    color: AppColors.titleNavy,
    fontSize: 24,
    fontWeight: FontWeight.bold,
    letterSpacing: -0.3,
  );
  static const TextStyle headerTitle = TextStyle(
    color: AppColors.titleNavy,
    fontSize: 20,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.3,
  );
  static const TextStyle sectionTitle = TextStyle(
    color: AppColors.titleNavy,
    fontSize: 17,
    fontWeight: FontWeight.w800,
  );
  static const TextStyle cardTitle = TextStyle(
    color: AppColors.titleNavy,
    fontSize: 15.5,
    fontWeight: FontWeight.w700,
  );
  static const TextStyle body = TextStyle(
    color: AppColors.textSecondary,
    fontSize: 14,
    height: 1.4,
  );
  static const TextStyle bodyStrong = TextStyle(
    color: AppColors.textPrimary,
    fontSize: 14,
    fontWeight: FontWeight.w600,
  );
  static const TextStyle caption = TextStyle(
    color: AppColors.textMuted,
    fontSize: 12.5,
  );
  static const TextStyle label = TextStyle(
    color: AppColors.textMuted,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.2,
  );
  static const TextStyle button = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.2,
  );
  static const TextStyle link = TextStyle(
    color: AppColors.splashButtonBottom,
    fontSize: 13.5,
    fontWeight: FontWeight.bold,
  );
}
