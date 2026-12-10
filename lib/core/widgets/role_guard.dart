import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../features/caregiver/data/datasources/caregiver_remote_data_source.dart';
import '../../app/routes.dart';
import '../../features/authentication/data/models/app_user.dart';
import '../../features/caregiver/data/repositories/caregiver_repository_impl.dart';
import '../../features/profile/data/models/user_profile.dart';
import '../../services/auth_state_service.dart';
import 'app_loader.dart';

/// What a guarded page knows once the guard has let the user in.
class GuardedPage {
  const GuardedPage({required this.viewer, this.patientId, this.patient});

  /// The signed-in user.
  final AppUser viewer;

  /// The patient the page is about: the viewer themself when the viewer is a
  /// patient, the requested linked patient for a caregiver, or null for a
  /// caregiver page about themself.
  final String? patientId;

  /// The linked patient's profile (caregiver viewers only).
  final UserProfile? patient;

  bool get viewerIsPatient => viewer.role == 'patient';
  String? get patientName =>
      patient?.name ?? (viewerIsPatient ? viewer.name : null);
}

/// Protects a screen. Signed-out visitors are sent to the login screen and,
/// when [allowedRole] is given, people with the other role are sent to their
/// own home screen.
///
/// With [patientScoped] the page is about one patient ([patientId], from the
/// URL): a patient may only open their own data; a caregiver only the data of
/// a patient they are linked to. Anything else goes back to the user's home.
/// (Firestore rules remain the real security boundary; this keeps the UI
/// consistent with them and stops a stale or edited URL from showing the
/// wrong patient.)
class RoleGuard extends StatefulWidget {
  const RoleGuard({
    super.key,
    this.child,
    this.builder,
    this.allowedRole,
    this.patientScoped = false,
    this.patientId,
    this.patientRequired = true,
  }) : assert(child != null || builder != null);

  final Widget? child;
  final Widget Function(BuildContext context, GuardedPage page)? builder;

  /// 'patient' or 'caregiver'. Null means "any signed-in user".
  final String? allowedRole;

  final bool patientScoped;
  final String? patientId;

  /// For caregivers: whether the page needs a patient. When false and no
  /// patient is requested, the page is about the caregiver themself.
  final bool patientRequired;

  @override
  State<RoleGuard> createState() => _RoleGuardState();
}

class _GuardResult {
  const _GuardResult.allow(this.page) : redirect = null;
  const _GuardResult.redirect(this.redirect) : page = null;
  final GuardedPage? page;
  final String? redirect;
}

class _RoleGuardState extends State<RoleGuard> {
  late Future<_GuardResult> _future;

  /// Set when the answer is already known (signed-in profile and, for a
  /// caregiver, linked patients in memory): the page shows at once, with
  /// no loading frame.
  _GuardResult? _instant;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(RoleGuard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.patientId != widget.patientId ||
        oldWidget.allowedRole != widget.allowedRole) {
      _start();
    }
  }

  void _start() {
    _instant = null;
    final cached = _cachedViewer();
    if (cached != null) {
      final linked = cached.role == 'patient'
          ? const <UserProfile>[]
          : CaregiverRemoteDataSourceImpl.cachedLinkedPatients(cached.uid);
      if (linked != null) {
        final result = _decide(cached, linked);
        if (result.page != null) {
          _instant = result;
          _future = Future.value(result);
          return;
        }
        // Not allowed by the cached list: check with the server.
      }
    }
    _future = _resolve();
  }

  /// The signed-in profile, if it is already loaded for this account.
  AppUser? _cachedViewer() {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      final cached = AuthStateService.instance.currentUserProfile;
      return (uid != null && cached?.uid == uid) ? cached : null;
    } catch (_) {
      return null; // Firebase not initialised
    }
  }

  Future<AppUser?> _viewer() async {
    final String uid;
    try {
      final firebaseUser = FirebaseAuth.instance.currentUser;
      if (firebaseUser == null) return null;
      uid = firebaseUser.uid;
    } catch (_) {
      return null; // Firebase not initialised
    }
    // Only trust the cached profile if it belongs to the account that is
    // signed in now; otherwise reload it (this also clears patient caches).
    final cached = AuthStateService.instance.currentUserProfile;
    if (cached != null && cached.uid == uid) return cached;
    try {
      return await AuthStateService.instance.loadCurrentUser();
    } catch (_) {
      return null;
    }
  }

  Future<_GuardResult> _resolve() async {
    final user = await _viewer();
    if (user == null) return const _GuardResult.redirect(AppRoutes.login);
    List<UserProfile> linked = const [];
    if (user.role != 'patient' &&
        widget.patientScoped &&
        (widget.patientId?.trim().isNotEmpty ?? false)) {
      try {
        linked = await CaregiverRepositoryImpl().getLinkedPatientProfiles(
          caregiverId: user.uid,
        );
      } catch (_) {}
    }
    return _decide(user, linked);
  }

  /// Same rules as before, given the viewer and (for a caregiver) the
  /// patients linked to them.
  _GuardResult _decide(AppUser user, List<UserProfile> linked) {
    final home = AppRoutes.homeFor(user.role);

    final neededRole = widget.allowedRole;
    if (neededRole != null && user.role != neededRole) {
      return _GuardResult.redirect(home);
    }
    if (!widget.patientScoped) {
      return _GuardResult.allow(GuardedPage(viewer: user));
    }

    final requested = widget.patientId?.trim();
    final hasRequest = requested != null && requested.isNotEmpty;

    if (user.role == 'patient') {
      // A patient only ever sees their own data.
      if (hasRequest && requested != user.uid) {
        return _GuardResult.redirect(home);
      }
      return _GuardResult.allow(
        GuardedPage(viewer: user, patientId: user.uid),
      );
    }

    if (!hasRequest) {
      if (widget.patientRequired) return _GuardResult.redirect(home);
      return _GuardResult.allow(GuardedPage(viewer: user));
    }
    for (final p in linked) {
      if (p.uid == requested) {
        return _GuardResult.allow(
          GuardedPage(viewer: user, patientId: p.uid, patient: p),
        );
      }
    }
    // Not linked to this patient (or the link was removed).
    return _GuardResult.redirect(home);
  }

  void _redirect(String route) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Navigator.of(context).pushNamedAndRemoveUntil(route, (r) => false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final instant = _instant?.page;
    if (instant != null) {
      return widget.builder?.call(context, instant) ?? widget.child!;
    }
    return FutureBuilder<_GuardResult>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(body: AppLoader(message: 'Loading...'));
        }
        final result = snap.data;
        final page = result?.page;
        if (page == null) {
          _redirect(result?.redirect ?? AppRoutes.login);
          return const Scaffold(body: AppLoader(message: 'Redirecting...'));
        }
        return widget.builder?.call(context, page) ?? widget.child!;
      },
    );
  }
}
