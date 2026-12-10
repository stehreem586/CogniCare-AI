import 'package:flutter/material.dart';

import '../../app/app_navigator.dart';
import '../constants/app_colors.dart';
import '../constants/app_tokens.dart';
import 'app_bottom_nav.dart';
import 'app_ui_kit.dart';

/// The page frame used by every signed-in screen, matching the login /
/// sign-up look: soft sky backdrop, a round back button, a navy title, content
/// centred and limited to [AppSpacing.maxContentWidth] on wide screens (web,
/// tablets), and the role's bottom navigation on top-level pages.
class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    required this.body,
    this.title,
    this.subtitle,
    this.actions = const [],
    this.showBack = true,
    this.onBack,
    this.navTab,
    this.floatingActionButton,
    this.scrollable = false,
    this.padding = AppSpacing.pagePadding,
    this.maxWidth = AppSpacing.maxContentWidth,
    this.header,
    this.backgroundAsset,
  });

  /// Page content.
  final Widget body;

  final String? title;
  final String? subtitle;
  final List<Widget> actions;

  /// Shows the back button. Back pops, or goes home after a reload.
  final bool showBack;
  final VoidCallback? onBack;

  /// When set, shows the role's bottom navigation with this tab selected.
  final AppNavTab? navTab;

  final Widget? floatingActionButton;

  /// Wraps [body] in a scroll view (for simple form/detail pages).
  final bool scrollable;
  final EdgeInsetsGeometry padding;
  final double maxWidth;

  /// Replaces the standard header entirely (e.g. dashboards with a hero).
  final Widget? header;

  final String? backgroundAsset;

  @override
  Widget build(BuildContext context) {
    Widget content = Padding(padding: padding, child: body);
    if (scrollable) {
      content = SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: content,
      );
    }
    content = Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: content,
      ),
    );

    final hasHeader =
        header != null || title != null || showBack || actions.isNotEmpty;
    return Scaffold(
      backgroundColor: AppColors.bgGradientTop,
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: navTab == null ? null : AppBottomNav(current: navTab!),
      body: AppBackdrop(
        assetPath: backgroundAsset,
        child: SafeArea(
          bottom: navTab == null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (hasHeader)
                Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    child:
                        header ??
                        AppPageHeader(
                          title: title,
                          subtitle: subtitle,
                          actions: actions,
                          showBack: showBack,
                          onBack: onBack,
                        ),
                  ),
                ),
              Expanded(child: content),
            ],
          ),
        ),
      ),
    );
  }
}

/// Header row: round back button, title (+ subtitle) and actions.
class AppPageHeader extends StatelessWidget {
  const AppPageHeader({
    super.key,
    this.title,
    this.subtitle,
    this.actions = const [],
    this.showBack = true,
    this.onBack,
  });

  final String? title;
  final String? subtitle;
  final List<Widget> actions;
  final bool showBack;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.sm,
        AppSpacing.xs,
        AppSpacing.sm,
        AppSpacing.xs,
      ),
      child: Row(
        children: [
          if (showBack)
            AppBackButton(onPressed: onBack)
          else
            const SizedBox(width: AppSpacing.xs),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (title != null)
                  Text(
                    title!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.headerTitle,
                  ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption,
                  ),
              ],
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

/// The round, translucent back button from the authentication screens.
class AppBackButton extends StatelessWidget {
  const AppBackButton({super.key, this.onPressed, this.color});

  final VoidCallback? onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed ?? () => AppNavigator.back(context),
      style: IconButton.styleFrom(
        backgroundColor: Colors.white.withValues(alpha: 0.72),
      ),
      icon: Icon(
        Icons.chevron_left_rounded,
        size: 30,
        color: color ?? AppColors.titleNavy,
      ),
      tooltip: 'Back',
    );
  }
}

/// Loading state for a whole page or section.
class AppLoadingView extends StatelessWidget {
  const AppLoadingView({super.key, this.message});
  final String? message;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircularProgressIndicator(),
        if (message != null) ...[
          const SizedBox(height: AppSpacing.md),
          Text(message!, style: AppTextStyles.body),
        ],
      ],
    ),
  );
}

/// The standard full-width "Log out" button (asks to confirm first).
class AppLogoutButton extends StatelessWidget {
  const AppLogoutButton({super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: 50,
    child: OutlinedButton.icon(
      onPressed: () => AppNavigator.confirmSignOut(context),
      icon: const Icon(Icons.logout_rounded, color: AppColors.error),
      label: const Text(
        'Log out',
        style: TextStyle(
          color: AppColors.error,
          fontSize: 16,
          fontWeight: FontWeight.bold,
        ),
      ),
      style: OutlinedButton.styleFrom(
        side: const BorderSide(color: AppColors.error),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.pillAll),
      ),
    ),
  );
}
