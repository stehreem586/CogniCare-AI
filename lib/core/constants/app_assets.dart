/// Image files bundled with the app.
///
/// All are compressed WebP (about 50–150 KB each instead of 1.5 MB PNGs),
/// so the app downloads and decodes them quickly. Only images that are
/// actually used are listed here and shipped.
class AppAssets {
  AppAssets._();

  static const String _basePath = 'assets/images';

  static const String logo = '$_basePath/cognicare_logo.webp';
  static const String splashBackground =
      '$_basePath/splash_screen_background.webp';

  /// Page backgrounds: sign-in, the app's pages, sign-up, forgot password.
  static const String bg1 = '$_basePath/bg-1.webp';
  static const String bg2 = '$_basePath/bg-2.webp';
  static const String bg5 = '$_basePath/bg-5.webp';
  static const String bg6 = '$_basePath/bg-6.webp';

  /// Shown on the first screens; decoded ahead of time at startup.
  static const List<String> startup = [splashBackground, logo, bg2];
}
