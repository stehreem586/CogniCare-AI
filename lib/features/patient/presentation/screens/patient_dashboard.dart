import 'package:flutter/material.dart';

import '../../../../app/app_navigator.dart';
import '../../../../app/routes.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/app_ui_kit.dart';
import '../../../../core/widgets/app_bottom_nav.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../services/auth_state_service.dart';
import '../../../profile/data/repositories/profile_repository_impl.dart';

/// The patient's home. One calm screen with one big card per module; each
/// module opens full screen and the back button returns here. Personal,
/// health and care-team settings live in Profile (bottom bar), not here.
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

  void _open(String route, {Object? args}) =>
      AppNavigator.push(context, route, args: args);

  @override
  Widget build(BuildContext context) {
    final first = AppFormat.firstName(_name);
    return AppScaffold(
      showBack: false,
      navTab: AppNavTab.home,
      padding: EdgeInsets.zero,
      body: ListView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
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
                  AppAvatar(name: _name, photoBase64: _photo, size: 58),
                ],
              ),
              const SizedBox(height: 22),
              // Module 3: the daily check-up (its progress is inside it).
              AppHeroCard(
                eyebrow: 'DAILY MEMORY CHECK-UP',
                title: 'Three short tests,\nat your own pace',
                subtitle: 'About 5 minutes. There are no wrong answers.',
                buttonLabel: 'Start check-up',
                onPressed: () => _open(AppRoutes.assessment),
              ),
              const SizedBox(height: 26),
              const AppSectionTitle('For you today'),
              const SizedBox(height: 12),
              // Module 2: mood check-in (the history is inside it).
              AppModuleTile(
                icon: Icons.mood_rounded,
                title: 'How am I feeling?',
                subtitle: 'Tell me in words, with your face or your voice',
                gradient: AppGradients.teal,
                onTap: () => _open(AppRoutes.emotionCheckIn),
              ),
              const SizedBox(height: 12),
              // Module 4: life story, relatives and memory activities.
              AppModuleTile(
                icon: Icons.auto_stories_rounded,
                title: 'My memories',
                subtitle: 'My life story, relatives and memory games',
                gradient: AppGradients.blue,
                onTap: () => _open(AppRoutes.lifeStoryHub),
              ),
              const SizedBox(height: 12),
              // Module 5: activities recommended from mood and check-ups.
              AppModuleTile(
                icon: Icons.self_improvement_rounded,
                title: 'Therapy activities',
                subtitle: 'Exercises chosen for how you feel',
                gradient: AppGradients.amber,
                onTap: () => _open(AppRoutes.therapy),
              ),
            ],
          ),
    );
  }
}
