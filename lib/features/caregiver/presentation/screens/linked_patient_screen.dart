import 'package:flutter/material.dart';
import '../../../../app/routes.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../core/widgets/app_ui_kit.dart';
import '../../../../services/auth_state_service.dart';
import '../../../profile/data/models/health_profile.dart';
import '../../../profile/data/models/user_profile.dart';
import '../../../adaptive_therapy/presentation/screens/assessment_reports_screen.dart';
import '../../../adaptive_therapy/presentation/screens/caregiver_therapy_dashboard_screen.dart';
import '../../../life_story/presentation/screens/recall_progress_screen.dart';
import '../../data/repositories/caregiver_repository_impl.dart';

class LinkedPatientScreen extends StatefulWidget {
  final UserProfile? patientProfile;

  const LinkedPatientScreen({super.key, this.patientProfile});

  @override
  State<LinkedPatientScreen> createState() => _LinkedPatientScreenState();
}

class _LinkedPatientScreenState extends State<LinkedPatientScreen> {
  bool _isLoading = true;
  UserProfile? _patient;
  HealthProfile? _healthProfile;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_patient == null) {
      final routeArg =
          ModalRoute.of(context)?.settings.arguments as UserProfile?;
      _patient = routeArg ?? widget.patientProfile;
      if (_patient != null) {
        _loadPatientData();
      } else {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadPatientData() async {
    if (_patient == null) return;
    try {
      final updatedProfile = await CaregiverRepositoryImpl().getPatientProfile(
        patientId: _patient!.uid,
      );
      final health = await CaregiverRepositoryImpl().getPatientHealthProfile(
        patientId: _patient!.uid,
      );
      if (mounted) {
        setState(() {
          if (updatedProfile != null) {
            _patient = updatedProfile;
          }
          _healthProfile = health;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _navigateToEditPatientProfile() async {
    if (_patient == null) return;
    final updated = await Navigator.pushNamed(
      context,
      AppRoutes.editPatientProfile,
      arguments: _patient,
    );
    if (updated is UserProfile && mounted) {
      setState(() {
        _patient = updated;
      });
    }
    await _loadPatientData();
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: const TextStyle(
              color: AppColors.titleNavy,
              fontSize: 15,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final patient = _patient;
    final stage = _healthProfile?.dementiaStage ?? 'Unspecified';
    final stageSet = stage != 'Unspecified' && stage.isNotEmpty;
    return Scaffold(
      backgroundColor: Colors.white,
      body: AppBackdrop(
        child: SafeArea(
          child: _isLoading
              ? const AppLoader(message: 'Loading patient information...')
              : patient == null
              ? const Center(child: Text('Patient not found.'))
              : ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  children: [
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Back',
                          onPressed: () => Navigator.of(context).maybePop(),
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white,
                          ),
                          icon: const Icon(
                            Icons.arrow_back_rounded,
                            color: AppColors.titleNavy,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Patient workspace',
                            style: TextStyle(
                              color: AppColors.titleNavy,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Edit patient profile',
                          onPressed: _navigateToEditPatientProfile,
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white,
                          ),
                          icon: const Icon(
                            Icons.edit_outlined,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: AppGradients.hero,
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x40074393),
                            blurRadius: 22,
                            offset: Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              AppAvatar(
                                name: patient.name,
                                photoBase64: patient.photoBase64,
                                size: 64,
                                gradient: AppGradients.teal,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      patient.name,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 22,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.3,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      patient.email,
                                      style: const TextStyle(
                                        color: Color(0xFFD6E8F8),
                                        fontSize: 13.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              _HeaderPill(
                                icon: Icons.favorite_rounded,
                                text: stageSet ? stage : 'Stage not set',
                              ),
                              _HeaderPill(
                                icon: Icons.phone_rounded,
                                text: patient.phone ?? 'No phone',
                              ),
                              _HeaderPill(
                                icon: Icons.cake_rounded,
                                text: patient.dateOfBirth ?? 'DOB not set',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 26),
                    const AppSectionTitle('Care modules'),
                    const SizedBox(height: 12),
                    AppModuleTile(
                      icon: Icons.assessment_rounded,
                      title: 'Assessment reports',
                      subtitle: 'Memory check-up scores and trends',
                      gradient: AppGradients.blue,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              AssessmentReportsScreen(patientId: patient.uid),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    AppModuleTile(
                      icon: Icons.psychology_rounded,
                      title: 'Well-being and care recommendations',
                      subtitle: 'Therapy plan and progress',
                      gradient: AppGradients.amber,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => CaregiverTherapyDashboardScreen(
                            patient: patient,
                            caregiverName:
                                AuthStateService
                                    .instance
                                    .currentFirebaseUser
                                    ?.displayName ??
                                'Caregiver',
                            onViewDetails: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => AssessmentReportsScreen(
                                    patientId: patient.uid,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    AppModuleTile(
                      icon: Icons.auto_stories_rounded,
                      title: 'Life story and memories',
                      subtitle: 'Add photos, timeline and relationships',
                      gradient: AppGradients.teal,
                      onTap: () => Navigator.pushNamed(
                        context,
                        AppRoutes.lifeStoryHub,
                        arguments: patient,
                      ),
                    ),
                    const SizedBox(height: 12),
                    AppModuleTile(
                      icon: Icons.insights_rounded,
                      title: 'Recall progress',
                      subtitle: 'Results of memory activity sessions',
                      gradient: AppGradients.teal,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => RecallProgressScreen(
                            patientId: patient.uid,
                            patientName: patient.name,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 26),
                    const AppSectionTitle('Health information'),
                    const SizedBox(height: 12),
                    AppCard(
                      padding: const EdgeInsets.fromLTRB(18, 18, 18, 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _infoRow(
                            'DEMENTIA STAGE',
                            stageSet ? stage : 'Not set yet',
                          ),
                          _infoRow(
                            'MEDICAL HISTORY',
                            (_healthProfile?.medicalHistory.isEmpty ?? true)
                                ? 'No medical history recorded.'
                                : _healthProfile!.medicalHistory,
                          ),
                          _infoRow(
                            'CARE NOTES',
                            (_healthProfile?.careNotes.isEmpty ?? true)
                                ? 'No special care notes recorded.'
                                : _healthProfile!.careNotes,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 26),
                    const AppSectionTitle('Manage profile'),
                    const SizedBox(height: 12),
                    AppModuleTile(
                      icon: Icons.edit_note_rounded,
                      title: 'Edit patient details',
                      subtitle: 'Name, phone and date of birth',
                      gradient: AppGradients.blue,
                      onTap: _navigateToEditPatientProfile,
                    ),
                    const SizedBox(height: 12),
                    AppModuleTile(
                      icon: Icons.health_and_safety_outlined,
                      title: 'Update health information',
                      subtitle: 'Stage, history and care notes',
                      gradient: AppGradients.blue,
                      onTap: () async {
                        await Navigator.pushNamed(
                          context,
                          AppRoutes.healthProfile,
                          arguments: patient.uid,
                        );
                        await _loadPatientData();
                      },
                    ),
                    const SizedBox(height: 12),
                    AppModuleTile(
                      icon: Icons.contact_phone_outlined,
                      title: 'Emergency contacts',
                      subtitle: 'People to call in an emergency',
                      gradient: AppGradients.amber,
                      onTap: () async {
                        await Navigator.pushNamed(
                          context,
                          AppRoutes.emergencyContacts,
                          arguments: patient.uid,
                        );
                        await _loadPatientData();
                      },
                    ),
                    const SizedBox(height: 12),
                    AppModuleTile(
                      icon: Icons.insights_rounded,
                      title: 'Emotional well-being',
                      subtitle: 'Mood check-ins, trends and alerts',
                      gradient: AppGradients.teal,
                      onTap: () => Navigator.pushNamed(
                        context,
                        AppRoutes.emotionHistory,
                        arguments: patient,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _HeaderPill extends StatelessWidget {
  const _HeaderPill({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 15),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
