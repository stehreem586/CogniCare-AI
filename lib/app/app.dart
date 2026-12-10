import 'package:flutter/material.dart';

import '../core/constants/app_assets.dart';
import 'routes.dart';
import 'theme.dart';

class CogniCareApp extends StatelessWidget {
  const CogniCareApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CogniCare AI',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      // No initialRoute: on the web the browser URL is the start page, so a
      // reload stays on the same route (and its guard runs again).
      onGenerateRoute: AppRoutes.onGenerateRoute,
      onGenerateInitialRoutes: AppRoutes.onGenerateInitialRoutes,
      onUnknownRoute: AppRoutes.onUnknownRoute,
      builder: (context, child) => _PreloadImages(
        child: SizedBox.expand(child: child ?? const SizedBox.shrink()),
      ),
    );
  }
}

/// Decodes the first screens' images (splash, logo, page background) once
/// at startup, so they appear immediately instead of popping in.
class _PreloadImages extends StatefulWidget {
  const _PreloadImages({required this.child});

  final Widget child;

  @override
  State<_PreloadImages> createState() => _PreloadImagesState();
}

class _PreloadImagesState extends State<_PreloadImages> {
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    for (final path in AppAssets.startup) {
      precacheImage(AssetImage(path), context, onError: (_, _) {});
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
