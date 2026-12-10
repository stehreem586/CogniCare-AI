import 'package:flutter/material.dart';
import '../../../../app/app_navigator.dart';
import '../../../../app/routes.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../core/widgets/app_ui_kit.dart';
import '../../../profile/data/models/health_profile.dart';
import '../../../profile/data/models/user_profile.dart';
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
      _patient = widget.patientProfile;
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
    final updated = await AppNavigator.toPatient<Object?>(
      context,
      AppRoutes.editPatientProfile,
      _patient!,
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
    return AppScaffold(
      title: 'Patient workspace',
      padding: EdgeInsets.zero,
      actions: [
        if (patient != null)
          IconButton(
            tooltip: 'Edit patient profile',
            onPressed: _navigateToEditPatientProfile,
            style: IconButton.styleFrom(backgroundColor: Colors.white),
            icon: const Icon(Icons.edit_outlined, color: AppColors.primary),
          ),
      ],
      body: _isLoading
              ? const AppLoader(message: 'Loading patient information...')
              : patient == null
              ? const Center(
                  child: AppEmptyState(
                    icon: Icons.person_off_rounded,
                    title: 'Patient not found',
                    message: 'This patient is no longer linked to you.',
                  ),
                )
              : ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: AppGradients.hero,
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: const [
                          BoxShadow(
                            color: AppColors.heroShadow,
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
                                        color: AppColors.onHeroMuted,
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
                      onTap: () => AppNavigator.toPatient(
                        context,
                        AppRoutes.assessmentReports,
                        patient,
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Module 2: mood check-ins, trends and alerts.
                    AppModuleTile(
                      icon: Icons.mood_rounded,
                      title: 'Mood and emotions',
                      subtitle: 'Mood check-ins, trends and alerts',
                      gradient: AppGradients.teal,
                      onTap: () => AppNavigator.toPatient(
                        context,
                        AppRoutes.emotionHistory,
                        patient,
                      ),
                    ),
                    const SizedBox(height: 12),
                    AppModuleTile(
                      icon: Icons.psychology_rounded,
                      title: 'Well-being and care recommendations',
                      subtitle: 'Therapy plan and progress',
                      gradient: AppGradients.amber,
                      onTap: () => AppNavigator.toPatient(
                        context,
                        AppRoutes.therapyPlan,
                        patient,
                      ),
                    ),
                    const SizedBox(height: 12),
                    AppModuleTile(
                      icon: Icons.auto_stories_rounded,
                      title: 'Life story and memories',
                      subtitle: 'Add photos, timeline and relationships',
                      gradient: AppGradients.teal,
                      onTap: () => AppNavigator.toPatient(
                        context,
                        AppRoutes.lifeStoryHub,
                        patient,
                      ),
                    ),
                    const SizedBox(height: 12),
                    AppModuleTile(
                      icon: Icons.insights_rounded,
                      title: 'Recall progress',
                      subtitle: 'Results of memory activity sessions',
                      gradient: AppGradients.teal,
                      onTap: () => AppNavigator.toPatient(
                        context,
                        AppRoutes.recallProgress,
                        patient,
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
                        await AppNavigator.toPatient(
                          context,
                          AppRoutes.healthProfile,
                          patient,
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
                        await AppNavigator.toPatient(
                          context,
                          AppRoutes.emergencyContacts,
                          patient,
                        );
                        await _loadPatientData();
                      },
                    ),
                  ],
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
