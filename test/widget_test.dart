
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cognicare_ai/app/app.dart';
import 'package:cognicare_ai/app/routes.dart';
import 'package:cognicare_ai/core/constants/app_assets.dart';
import 'package:cognicare_ai/core/constants/role_constants.dart';
import 'package:cognicare_ai/features/authentication/presentation/screens/login_screen.dart';
import 'package:cognicare_ai/features/authentication/presentation/screens/signup_screen.dart';
import 'package:cognicare_ai/features/authentication/presentation/screens/splash_screen.dart';
import 'package:cognicare_ai/features/authentication/presentation/widgets/auth_background.dart';
import 'package:cognicare_ai/features/authentication/presentation/widgets/role_selector.dart';
import 'package:cognicare_ai/features/authentication/presentation/widgets/splash_background.dart';
import 'package:cognicare_ai/features/authentication/presentation/widgets/splash_header_widget.dart';

void main() {
  testWidgets('CogniCare starts on the splash screen', (tester) async {
    await tester.pumpWidget(const CogniCareApp());
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(SplashScreen), findsOneWidget);
  });

  testWidgets('SplashScreen renders background asset, large logo, and CTAs cleanly on phone viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(home: SplashScreen()),
    );
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();

    expect(find.byType(SplashBackground), findsOneWidget);
    expect(find.byType(SplashHeaderWidget), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is RichText &&
            widget.text.toPlainText() == 'Already have an account? Sign In',
      ),
      findsOneWidget,
    );

    final bgFinder = find.descendant(
      of: find.byType(SplashBackground),
      matching: find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image is AssetImage &&
            (w.image as AssetImage).assetName == AppAssets.splashBackground,
      ),
    );
    expect(bgFinder, findsOneWidget);
    expect(tester.widget<Image>(bgFinder).fit, BoxFit.fill);

    final logoImage = tester.widget<Image>(
      find.descendant(
        of: find.byType(SplashHeaderWidget),
        matching: find.byType(Image),
      ).first,
    );
    expect((logoImage.image as AssetImage).assetName, AppAssets.logo);
    expect(logoImage.width, greaterThanOrEqualTo(300));
    expect(tester.takeException(), isNull);
  });

  testWidgets('RoleSelector renders Patient and Caregiver cards', (
    WidgetTester tester,
  ) async {
    UserRole selectedRole = UserRole.patient;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RoleSelector(
            selectedRole: selectedRole,
            onRoleChanged: (role) {
              selectedRole = role;
            },
          ),
        ),
      ),
    );

    expect(find.text('Select Your Role'), findsOneWidget);
    expect(find.text('Patient'), findsOneWidget);
    expect(find.text('Caregiver'), findsOneWidget);
  });

  testWidgets('LoginScreen and SignupScreen render with matching bg assets and splash styling', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(home: LoginScreen()),
    );
    await tester.pump();

    expect(find.byType(AuthBackground), findsOneWidget);
    expect(
      tester.widget<AuthBackground>(find.byType(AuthBackground)).assetPath,
      AppAssets.bg1,
    );
    expect(find.text('Login'), findsAtLeastNWidgets(2));
    expect(find.text('Continue with Google'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      const MaterialApp(home: SignupScreen()),
    );
    await tester.pump();

    expect(find.byType(AuthBackground), findsOneWidget);
    expect(
      tester.widget<AuthBackground>(find.byType(AuthBackground)).assetPath,
      AppAssets.bg5,
    );
    expect(find.text('Create Account'), findsAtLeastNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Back arrow on LoginScreen and SignupScreen navigates to SplashScreen', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // Flow 1: Splash -> Login -> Signup -> Back arrow -> Splash
    await tester.pumpWidget(const CogniCareApp());
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();

    await tester.tap(find.byWidgetPredicate(
      (w) => w is RichText && w.text.toPlainText().contains('Sign In'),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);

    await tester.tap(find.byWidgetPredicate(
      (w) => w is RichText && w.text.toPlainText().contains('Sign Up'),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(SignupScreen), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(SplashScreen), findsOneWidget);

    // Flow 2: Splash -> Get Started (Signup) -> Sign In (Login) -> Back arrow -> Splash
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();
    expect(find.byType(SignupScreen), findsOneWidget);

    final signInLink = find.byWidgetPredicate(
      (w) => w is RichText && w.text.toPlainText().contains('Sign In'),
    );
    await tester.ensureVisible(signInLink);
    await tester.tap(signInLink);
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(SplashScreen), findsOneWidget);

    // Flow 3: Deep-linked LoginScreen without SplashScreen underneath -> Back arrow -> Splash
    await tester.pumpWidget(
      MaterialApp(
        initialRoute: AppRoutes.login,
        routes: AppRoutes.routes,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    expect(find.byType(SplashScreen), findsOneWidget);
  });
}
