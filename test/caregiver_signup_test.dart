import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cognicare_ai/app/routes.dart';
import 'package:cognicare_ai/core/constants/role_constants.dart';
import 'package:cognicare_ai/core/errors/app_exception.dart';
import 'package:cognicare_ai/core/widgets/app_button.dart';
import 'package:cognicare_ai/features/authentication/data/models/app_user.dart';
import 'package:cognicare_ai/features/authentication/domain/repositories/auth_repository.dart';
import 'package:cognicare_ai/features/authentication/presentation/screens/forgot_password_screen.dart';
import 'package:cognicare_ai/features/authentication/presentation/screens/login_screen.dart';
import 'package:cognicare_ai/features/authentication/presentation/screens/signup_screen.dart';
import 'package:cognicare_ai/features/authentication/presentation/widgets/role_selector.dart';

class MockAuthRepository implements AuthRepository {
  String? lastSignedUpRole;
  String? lastSignedUpName;
  String? lastSignedUpEmail;
  String? lastSignedUpPhone;
  final Set<String> registeredEmails = {'registered@example.com'};
  String? lastResetEmail;

  @override
  Stream<User?> get authStateChanges => const Stream.empty();

  @override
  Future<AppUser?> signUpWithEmail({
    required String email,
    required String password,
    required String name,
    required String role,
    String? phone,
  }) async {
    lastSignedUpPhone = phone;
    lastSignedUpEmail = email;
    lastSignedUpName = name;
    lastSignedUpRole = role;
    return AppUser(
      uid: 'caregiver_123',
      email: email,
      name: name,
      role: role,
      createdAt: DateTime.now(),
    );
  }

  @override
  Future<AppUser?> signInWithEmail({
    required String email,
    required String password,
  }) async => null;

  @override
  Future<void> sendEmailVerification() async {}

  @override
  Future<void> signOut() async {}

  @override
  Future<void> resetPassword({required String email}) async {
    final normalized = email.trim().toLowerCase();
    if (!registeredEmails.contains(normalized)) {
      throw const AppException(
        'No registered account found with this email address.',
        code: 'user-not-found',
      );
    }
    lastResetEmail = normalized;
  }

  @override
  Future<AppUser?> getCurrentUser() async => null;

  @override
  Future<String?> getUserRole(String uid) async => lastSignedUpRole ?? 'caregiver';
}

void main() {
  signupFormValidationTests();
  testWidgets('SignupScreen adopts Caregiver role from route arguments', (tester) async {
    final mockAuth = MockAuthRepository();

    await tester.pumpWidget(
      MaterialApp(
        initialRoute: '/starter',
        routes: {
          '/starter': (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () {
                    Navigator.pushNamed(
                      context,
                      AppRoutes.signup,
                      arguments: UserRole.caregiver,
                    );
                  },
                  child: const Text('Go To Signup'),
                ),
              ),
          AppRoutes.signup: (context) {
            final args = ModalRoute.of(context)?.settings.arguments;
            UserRole? initialRole;
            if (args is UserRole) {
              initialRole = args;
            } else if (args is String) {
              initialRole = UserRole.fromString(args);
            }
            return SignupScreen(
              initialRole: initialRole,
              authRepository: mockAuth,
            );
          },
        },
      ),
    );
    await tester.pumpAndSettle();

    // Tap button to navigate with arguments
    await tester.tap(find.text('Go To Signup'));
    await tester.pumpAndSettle();

    expect(find.byType(SignupScreen), findsOneWidget);

    // Verify RoleSelector is present and Caregiver is highlighted
    final roleSelectorFinder = find.byType(RoleSelector);
    expect(roleSelectorFinder, findsOneWidget);
    final roleSelector = tester.widget<RoleSelector>(roleSelectorFinder);
    expect(roleSelector.selectedRole, equals(UserRole.caregiver));
  });

  testWidgets('Caregiver signup sends name, role, email and phone to the repository', (tester) async {
    final mockAuth = MockAuthRepository();

    await tester.pumpWidget(
      MaterialApp(
        home: SignupScreen(
          initialRole: UserRole.caregiver,
          authRepository: mockAuth,
        ),
        routes: {
          AppRoutes.caregiverDashboard: (context) => const Scaffold(
                body: Text('Caregiver Dashboard View'),
              ),
          AppRoutes.adaptiveTherapy: (context) => const Scaffold(
                body: Text('Patient Therapy View'),
              ),
        },
      ),
    );
    await tester.pumpAndSettle();

    final textFields = find.byType(TextFormField);
    expect(textFields, findsNWidgets(5));

    // Fill form
    await tester.enterText(textFields.at(0), 'Maida Fayyaz');
    await tester.enterText(textFields.at(1), 'maida.fayyaz@example.com');
    await tester.enterText(textFields.at(2), '03001234567');
    await tester.enterText(textFields.at(3), 'Password123!');
    await tester.enterText(textFields.at(4), 'Password123!');

    await tester.pumpAndSettle();

    // Tap AppButton with ensureVisible
    final buttonFinder = find.byType(AppButton);
    expect(buttonFinder, findsOneWidget);
    await tester.ensureVisible(buttonFinder);
    await tester.pumpAndSettle();
    await tester.tap(buttonFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pumpAndSettle();

    expect(mockAuth.lastSignedUpName, equals('Maida Fayyaz'));
    expect(mockAuth.lastSignedUpRole, equals('caregiver'));
    expect(mockAuth.lastSignedUpEmail, equals('maida.fayyaz@example.com'));
    // Phone is now sent with the sign-up call (single atomic profile write).
    expect(mockAuth.lastSignedUpPhone, equals('03001234567'));
  });
}

// Extra validation behaviour of the sign-up form.
void signupFormValidationTests() {
  testWidgets('SignupScreen blocks weak passwords and does not call sign-up', (tester) async {
    final mockAuth = MockAuthRepository();
    await tester.pumpWidget(
      MaterialApp(
        home: SignupScreen(initialRole: UserRole.patient, authRepository: mockAuth),
      ),
    );
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Ayesha Khan');
    await tester.enterText(fields.at(1), 'ayesha@example.com');
    await tester.enterText(fields.at(2), '03001234567');
    await tester.enterText(fields.at(3), 'weak');
    await tester.enterText(fields.at(4), 'weak');

    final button = find.byType(AppButton);
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(mockAuth.lastSignedUpEmail, isNull);
    expect(find.textContaining('at least 8 characters'), findsOneWidget);
  });

  testWidgets('ForgotPasswordScreen rejects unregistered email and allows registered email', (tester) async {
    final mockAuth = MockAuthRepository();
    await tester.pumpWidget(
      MaterialApp(
        home: ForgotPasswordScreen(authRepository: mockAuth),
      ),
    );
    await tester.pumpAndSettle();

    // Unregistered random Gmail must show error and stay on screen.
    await tester.enterText(find.byType(TextFormField), 'random.unregistered@gmail.com');
    await tester.tap(find.byType(AppButton));
    await tester.pumpAndSettle();

    expect(mockAuth.lastResetEmail, isNull);
    expect(find.text('No registered account found with this email address.'), findsOneWidget);
    expect(find.byType(ForgotPasswordScreen), findsOneWidget);

    // Registered email sends reset link.
    await tester.enterText(find.byType(TextFormField), 'Registered@Example.com');
    await tester.tap(find.byType(AppButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1600));

    expect(mockAuth.lastResetEmail, equals('registered@example.com'));
    expect(find.textContaining('Password reset link sent!'), findsOneWidget);
  });

  testWidgets('ForgotPasswordScreen Back to Login navigates to LoginScreen', (tester) async {
    final mockAuth = MockAuthRepository();

    await tester.pumpWidget(
      MaterialApp(
        initialRoute: AppRoutes.login,
        routes: {
          AppRoutes.login: (_) => LoginScreen(authRepository: mockAuth),
          AppRoutes.forgotPassword: (_) =>
              ForgotPasswordScreen(authRepository: mockAuth),
        },
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Forgot Password?'));
    await tester.pumpAndSettle();
    expect(find.byType(ForgotPasswordScreen), findsOneWidget);

    await tester.tap(find.text('Back to Login'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
  });
}
