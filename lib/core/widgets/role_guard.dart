import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../app/routes.dart';
import '../../features/authentication/data/models/app_user.dart';
import '../../services/auth_state_service.dart';
import 'app_loader.dart';

/// Protects a screen. Signed-out visitors are sent to the login screen and,
/// when [allowedRole] is given, people with the other role are sent to their
/// own home screen. (Firestore rules remain the real security boundary; this
/// keeps the UI consistent with them.)
class RoleGuard extends StatefulWidget {
  final Widget child;

  /// 'patient' or 'caregiver'. Null means "any signed-in user".
  final String? allowedRole;

  const RoleGuard({super.key, required this.child, this.allowedRole});

  @override
  State<RoleGuard> createState() => _RoleGuardState();
}

class _RoleGuardState extends State<RoleGuard> {
  late Future<AppUser?> _future;

  @override
  void initState() {
    super.initState();
    _future = _resolve();
  }

  Future<AppUser?> _resolve() async {
    try {
      if (FirebaseAuth.instance.currentUser == null) return null;
    } catch (_) {
      return null; // Firebase not initialised
    }
    final cached = AuthStateService.instance.currentUserProfile;
    if (cached != null) return cached;
    try {
      return await AuthStateService.instance.loadCurrentUser();
    } catch (_) {
      return null;
    }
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
    return FutureBuilder<AppUser?>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(body: AppLoader(message: 'Loading...'));
        }
        final user = snap.data;
        if (user == null) {
          _redirect(AppRoutes.login);
          return const Scaffold(body: AppLoader(message: 'Redirecting...'));
        }
        final neededRole = widget.allowedRole;
        if (neededRole != null && user.role != neededRole) {
          _redirect(user.role == 'caregiver'
              ? AppRoutes.caregiverDashboard
              : AppRoutes.adaptiveTherapy);
          return const Scaffold(body: AppLoader(message: 'Redirecting...'));
        }
        return widget.child;
      },
    );
  }
}
