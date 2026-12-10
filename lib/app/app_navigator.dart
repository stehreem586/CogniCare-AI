import 'package:flutter/material.dart';

import '../core/widgets/app_dialogs.dart';
import '../features/authentication/data/models/app_user.dart';
import '../features/life_story/data/models/memory_model.dart';
import '../features/profile/data/models/user_profile.dart';
import '../services/auth_state_service.dart';
import 'route_args.dart';
import 'routes.dart';

/// The one way screens navigate. It always uses named routes (so every page
/// has a URL, survives a reload and goes through its guard) and owns the
/// rules for the back stack:
///
/// * sign in / sign out replace the whole stack (back cannot return to a
///   signed-in page after logout, or to the login page after sign-in);
/// * [back] pops, or goes to the user's home when there is nothing to pop
///   (e.g. after a browser reload on a deep page).
class AppNavigator {
  AppNavigator._();

  static NavigatorState _nav(BuildContext context) => Navigator.of(context);

  /// Opens [path]; [query] goes into the URL, [args] is the typed argument.
  static Future<T?> push<T extends Object?>(
    BuildContext context,
    String path, {
    Object? args,
    Map<String, String> query = const {},
  }) => _nav(
    context,
  ).pushNamed<T>(AppRoutes.withQuery(path, query), arguments: args);

  /// Opens a page about one patient (`?patient=<uid>` in the URL).
  static Future<T?> toPatientPage<T extends Object?>(
    BuildContext context,
    String path,
    PatientArgs args,
  ) => push<T>(context, path, args: args, query: args.toQuery());

  /// Opens a page about [patient] (a linked patient's profile).
  static Future<T?> toPatient<T extends Object?>(
    BuildContext context,
    String path,
    UserProfile patient,
  ) => toPatientPage<T>(context, path, PatientArgs.fromProfile(patient));

  /// Opens a page about the patient with [patientId] (name optional).
  static Future<T?> toPatientId<T extends Object?>(
    BuildContext context,
    String path,
    String patientId, {
    String? patientName,
  }) => toPatientPage<T>(
    context,
    path,
    PatientArgs(patientId: patientId, patientName: patientName),
  );

  /// Opens the add/edit memory form for [patientId].
  static Future<T?> toMemoryForm<T extends Object?>(
    BuildContext context, {
    required String patientId,
    MemoryModel? memory,
    String? era,
  }) => toPatientPage<T>(
    context,
    AppRoutes.newMemory,
    MemoryEditArgs(patientId: patientId, memory: memory, era: era),
  );

  /// Replaces the current page (no extra back step).
  static Future<T?> replace<T extends Object?>(
    BuildContext context,
    String path, {
    Object? args,
    Map<String, String> query = const {},
  }) => _nav(context).pushReplacementNamed<T, Object?>(
    AppRoutes.withQuery(path, query),
    arguments: args,
  );

  /// Clears the stack and opens [path].
  static Future<T?> resetTo<T extends Object?>(
    BuildContext context,
    String path, {
    Object? args,
  }) => _nav(
    context,
  ).pushNamedAndRemoveUntil<T>(path, (_) => false, arguments: args);

  /// The signed-in user's home route.
  static String homeRoute() =>
      AppRoutes.homeFor(AuthStateService.instance.currentUserProfile?.role);

  /// Clears the stack and opens the signed-in user's home.
  static Future<void> goHome(BuildContext context) =>
      resetTo(context, homeRoute());

  /// After a successful sign-in: remember the user, then go to their home
  /// with a fresh stack.
  static Future<void> signedIn(BuildContext context, AppUser user) {
    AuthStateService.instance.setCurrentUser(user);
    return resetTo(context, AppRoutes.homeFor(user.role));
  }

  /// Signs out (clears all cached user and patient data) and shows login with
  /// a fresh stack.
  static Future<void> signOut(BuildContext context) async {
    final nav = _nav(context);
    await AuthStateService.instance.logout();
    nav.pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }

  /// Asks to confirm, then signs out.
  static Future<void> confirmSignOut(BuildContext context) async {
    final ok = await AppDialogs.confirm(
      context,
      title: 'Log out',
      message: 'Are you sure you want to log out?',
      confirmLabel: 'Log out',
      destructive: true,
      icon: Icons.logout_rounded,
    );
    if (ok && context.mounted) await signOut(context);
  }

  /// Back: pop if possible, otherwise go home (deep link / reload).
  static void back<T extends Object?>(BuildContext context, [T? result]) {
    final nav = _nav(context);
    if (nav.canPop()) {
      nav.pop<T>(result);
    } else {
      goHome(context);
    }
  }
}
