import 'package:flutter/material.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_bottom_nav.dart';
import '../../../../app/app_navigator.dart';
import '../../../../core/widgets/email_verification_banner.dart';
import '../../../../app/routes.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../services/auth_state_service.dart';
import '../../../../core/utils/snackbar_utils.dart';
import '../../data/datasources/profile_photo_service.dart';
import '../../data/models/user_profile.dart';
import '../../data/repositories/profile_repository_impl.dart';
import '../widgets/profile_avatar_widget.dart';
import '../widgets/profile_menu_item_card.dart';

class CaregiverProfileScreen extends StatefulWidget {
  const CaregiverProfileScreen({super.key});

  @override
  State<CaregiverProfileScreen> createState() => _CaregiverProfileScreenState();
}

class _CaregiverProfileScreenState extends State<CaregiverProfileScreen> {
  bool _isLoading = true;
  UserProfile? _profile;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final firebaseUser = AuthStateService.instance.currentFirebaseUser;
    if (firebaseUser != null) {
      final userProfile = await ProfileRepositoryImpl().getUserProfile(uid: firebaseUser.uid);
      if (mounted) {
        setState(() {
          _profile = userProfile ?? UserProfile(
            uid: firebaseUser.uid,
            role: 'caregiver',
            name: firebaseUser.displayName ?? 'Caregiver',
            email: firebaseUser.email ?? '',
          );
          _isLoading = false;
        });
      }
    } else {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _savePhoto(String? photoBase64) async {
    final uid = _profile?.uid;
    if (uid == null) return;
    final ok = await ProfilePhotoService.save(uid, photoBase64);
    if (!mounted) return;
    if (ok) {
      SnackbarUtils.showSuccess(context, 'Profile photo saved.');
    } else {
      SnackbarUtils.showError(
        context,
        'Could not save the photo. Please check your internet connection.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'My profile',
      showBack: false,
      navTab: AppNavTab.profile,
      padding: EdgeInsets.zero,
      actions: [
        IconButton(
          icon: const Icon(Icons.logout_rounded, color: AppColors.error),
          tooltip: 'Log out',
          onPressed: () => AppNavigator.confirmSignOut(context),
        ),
      ],
      body: _isLoading
          ? const AppLoader(message: 'Loading profile...')
          : SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
                  child: Column(
                    children: [
                      const EmailVerificationBanner(),
                      ProfileAvatarWidget(
                        name: _profile?.name ?? 'Caregiver',
                        roleTitle: 'Caregiver',
                        initialPhotoBase64: _profile?.photoBase64,
                        onPhotoChanged: _savePhoto,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _profile?.email ?? '',
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (_profile?.phone != null && _profile!.phone!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Phone: ${_profile!.phone}',
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                      const SizedBox(height: 28),
                      ProfileMenuItemCard(
                        icon: Icons.edit_outlined,
                        title: 'Edit Personal Details',
                        subtitle: 'Update name and phone number',
                        onTap: () async {
                          await AppNavigator.push(
                            context,
                            AppRoutes.editPatientProfile,
                          );
                          _loadProfile();
                        },
                      ),
                      const SizedBox(height: 16),
                      const AppLogoutButton(),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
    );
  }
}
