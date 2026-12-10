import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cognicare_ai/app/not_found_screen.dart';
import 'package:cognicare_ai/app/route_args.dart';
import 'package:cognicare_ai/app/routes.dart';
import 'package:cognicare_ai/core/constants/role_constants.dart';
import 'package:cognicare_ai/core/widgets/role_guard.dart';
import 'package:cognicare_ai/features/authentication/presentation/screens/signup_screen.dart';

Widget? page(String name, [Object? args]) =>
    AppRoutes.pageFor(RouteSettings(name: name, arguments: args));

void main() {
  test('unknown routes have no page and fall back to NotFoundScreen', () {
    expect(page('/does-not-exist'), isNull);
    final route = AppRoutes.onGenerateRoute(
      const RouteSettings(name: '/does-not-exist'),
    ) as MaterialPageRoute;
    expect(route.settings.name, '/does-not-exist');
  });

  testWidgets('NotFoundScreen renders a way home', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: NotFoundScreen()));
    expect(find.text("We couldn't find that page"), findsOneWidget);
    expect(find.text('Go to start'), findsOneWidget);
  });

  test('every private route is guarded', () {
    for (final name in AppRoutes.routes.keys) {
      if (const [
        AppRoutes.splash,
        AppRoutes.login,
        AppRoutes.signup,
        AppRoutes.forgotPassword,
      ].contains(name)) {
        continue;
      }
      expect(page(name), isA<RoleGuard>(), reason: name);
    }
  });

  test('patient pages read the patient from the URL (survives reload)', () {
    final guard = page('/life-story/library?patient=abc') as RoleGuard;
    expect(guard.patientScoped, isTrue);
    expect(guard.patientId, 'abc');
  });

  test('typed PatientArgs win over the URL', () {
    final guard = page(
      AppRoutes.withQuery(AppRoutes.lifeStoryHub, {'patient': 'abc'}),
      const PatientArgs(patientId: 'abc', patientName: 'Ahmed'),
    ) as RoleGuard;
    expect(guard.patientId, 'abc');
  });

  test('older paths still open the right page', () {
    final guard = page('/life-story-hub', {'patientId': 'p1'}) as RoleGuard;
    expect(guard.patientId, 'p1');
    expect((page('/adaptive-therapy') as RoleGuard).allowedRole,
        RoleConstants.patient);
    expect((page('/caregiver-dashboard') as RoleGuard).allowedRole,
        RoleConstants.caregiver);
  });

  test('memory form is caregiver-only; life story pages need a patient', () {
    final form = page(AppRoutes.newMemory) as RoleGuard;
    expect(form.allowedRole, RoleConstants.caregiver);
    expect(form.patientRequired, isTrue);
  });

  test('sign-up role comes from args or the URL', () {
    expect((page('/signup?role=caregiver') as SignupScreen).initialRole,
        UserRole.caregiver);
    expect(
      (page(AppRoutes.signup, const SignupArgs(role: UserRole.caregiver))
              as SignupScreen)
          .initialRole,
      UserRole.caregiver,
    );
  });

  test('a deep link opens only that page (no splash underneath)', () {
    final routes = AppRoutes.onGenerateInitialRoutes('/life-story?patient=x');
    expect(routes, hasLength(1));
    expect(routes.single.settings.name, '/life-story?patient=x');
  });

  test('homeFor gives exactly one home per role', () {
    expect(AppRoutes.homeFor('patient'), AppRoutes.patientHome);
    expect(AppRoutes.homeFor('caregiver'), AppRoutes.caregiverHome);
  });
}
