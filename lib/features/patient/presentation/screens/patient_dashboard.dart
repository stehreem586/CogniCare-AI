import 'package:flutter/material.dart';

import '../../../../app/routes.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/app_ui_kit.dart';
import '../../../../core/widgets/cognicare_bottom_bar.dart';
import '../../../../services/auth_state_service.dart';
import '../../../adaptive_therapy/data/models/therapy_models.dart';
import '../../../adaptive_therapy/presentation/screens/patient_therapy_shell.dart';
import '../../../profile/data/repositories/profile_repository_impl.dart';

/// The patient's home. One calm screen with big cards that lead to every
/// module. Each module opens full screen and the back button returns here.
class PatientDashboard extends StatefulWidget {
  const PatientDashboard({super.key});

  @override
  State<PatientDashboard> createState() => _PatientDashboardState();
}

class _PatientDashboardState extends State<PatientDashboard> {
  String _name = '';
  String? _photo;

  @override
  void initState() {
    super.initState();
    final auth = AuthStateService.instance;
    _name = auth.currentUserProfile?.name ??
        auth.currentFirebaseUser?.displayName ??
        '';
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final user = AuthStateService.instance.currentFirebaseUser;
    if (user == null) return;
    try {
      final profile = await ProfileRepositoryImpl().getUserProfile(
        uid: user.uid,
      );
      if (!mounted || profile == null) return;
      setState(() {
        if (profile.name.isNotEmpty) _name = profile.name;
        _photo = profile.photoBase64;
      });
    } catch (_) {
      // The dashboard still works with the cached name.
    }
  }

  void _open(String route, {Object? arguments}) {
    Navigator.of(context).pushNamed(route, arguments: arguments);
  }

  @override
  Widget build(BuildContext context) {
    final first = AppFormat.firstName(_name);
    return Scaffold(
      extendBody: true,
      backgroundColor: Colors.white,
      body: AppBackdrop(
        child: SafeArea(
          child: ListView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 120),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppFormat.longDate(),
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${AppFormat.greeting()},\n$first',
                          style: const TextStyle(
                            color: AppColors.titleNavy,
                            fontSize: 32,
                            height: 1.12,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () => _open(AppRoutes.patientProfile),
                    child: AppAvatar(name: _name, photoBase64: _photo, size: 58),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              AppHeroCard(
                eyebrow: 'DAILY MEMORY CHECK-UP',
                title: 'Six short tests,\nat your own pace',
                subtitle: 'About 8 minutes. There are no wrong answers.',
                buttonLabel: 'Start check-up',
                onPressed: () => _open(AppRoutes.assessment),
              ),
              const SizedBox(height: 26),
              const AppSectionTitle('Your activities'),
              const SizedBox(height: 12),
              AppModuleTile(
                icon: Icons.psychology_alt_rounded,
                title: 'Memory activities',
                subtitle: 'Who is this? Do you remember?',
                gradient: AppGradients.teal,
                onTap: () =>
                    _open(AppRoutes.recallPrompts, arguments: const {'readOnly': true}),
              ),
              const SizedBox(height: 12),
              AppModuleTile(
                icon: Icons.auto_stories_rounded,
                title: 'My life story',
                subtitle: 'Relatives, timeline and photos',
                gradient: AppGradients.blue,
                onTap: () =>
                    _open(AppRoutes.lifeStoryHub, arguments: const {'readOnly': true}),
              ),
              const SizedBox(height: 12),
              AppModuleTile(
                icon: Icons.self_improvement_rounded,
                title: 'Therapy activities',
                subtitle: 'Exercises recommended for you',
                gradient: AppGradients.amber,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const PatientTherapyShell(),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              AppModuleTile(
                icon: Icons.show_chart_rounded,
                title: 'My progress',
                subtitle: 'Check-up results over time',
                gradient: AppGradients.blue,
                onTap: () => _open(
                  AppRoutes.assessment,
                  arguments: TherapyModuleTab.reports,
                ),
              ),
              const SizedBox(height: 12),
              AppModuleTile(
                icon: Icons.mood_rounded,
                title: 'How am I feeling?',
                subtitle: 'Tell me in words, a photo or your voice',
                gradient: AppGradients.teal,
                onTap: () => _open(AppRoutes.emotionCheckIn),
              ),
              const SizedBox(height: 12),
              AppModuleTile(
                icon: Icons.insights_rounded,
                title: 'My mood history',
                subtitle: 'How I have been feeling lately',
                gradient: AppGradients.blue,
                onTap: () => _open(AppRoutes.emotionHistory),
              ),
              const SizedBox(height: 26),
              const AppSectionTitle('Care and safety'),
              const SizedBox(height: 12),
              AppModuleTile(
                icon: Icons.group_rounded,
                title: 'My care team',
                subtitle: 'Approve caregiver requests',
                gradient: AppGradients.teal,
                onTap: () => _open(AppRoutes.linkRequests),
              ),
              const SizedBox(height: 12),
              AppModuleTile(
                icon: Icons.contact_phone_rounded,
                title: 'Emergency contacts',
                subtitle: 'People to call when you need help',
                gradient: AppGradients.amber,
                onTap: () => _open(AppRoutes.emergencyContacts),
              ),
              const SizedBox(height: 12),
              AppModuleTile(
                icon: Icons.health_and_safety_rounded,
                title: 'My health profile',
                subtitle: 'Stage, medical history and notes',
                gradient: AppGradients.blue,
                onTap: () => _open(AppRoutes.healthProfile),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: CogniCareBottomBar(
        currentIndex: 0,
        onTap: (index) {
          if (index == 1) _open(AppRoutes.patientProfile);
        },
      ),
    );
  }
}
