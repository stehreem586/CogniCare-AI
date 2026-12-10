import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../utils/snackbar_utils.dart';

/// Shows a gentle reminder while the signed-in user's email is unverified.
/// Renders nothing once verified (or when Firebase is unavailable).
class EmailVerificationBanner extends StatefulWidget {
  const EmailVerificationBanner({super.key});

  @override
  State<EmailVerificationBanner> createState() =>
      _EmailVerificationBannerState();
}

class _EmailVerificationBannerState extends State<EmailVerificationBanner> {
  bool _busy = false;

  User? get _user {
    try {
      return FirebaseAuth.instance.currentUser;
    } catch (_) {
      return null;
    }
  }

  Future<void> _resend() async {
    setState(() => _busy = true);
    try {
      await _user?.sendEmailVerification();
      if (mounted) {
        SnackbarUtils.showSuccess(context, 'Verification email sent. Check your inbox.');
      }
    } catch (_) {
      if (mounted) {
        SnackbarUtils.showError(context, 'Could not send the email. Try again later.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _refresh() async {
    setState(() => _busy = true);
    try {
      await _user?.reload();
    } catch (_) {}
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final user = _user;
    if (user == null || user.emailVerified) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.warningLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.warning),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Please verify your email address.',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text('We sent a link to ${user.email ?? 'your email'}.'),
          Row(
            children: [
              TextButton(
                onPressed: _busy ? null : _resend,
                child: const Text('Resend email'),
              ),
              TextButton(
                onPressed: _busy ? null : _refresh,
                child: const Text("I've verified"),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
