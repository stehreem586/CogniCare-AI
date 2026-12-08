import 'package:flutter/material.dart';
import '../../../../app/routes.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/utils/snackbar_utils.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/app_ui_kit.dart';
import '../../../../core/widgets/cognicare_bottom_bar.dart';
import '../../../../services/auth_state_service.dart';
import '../../../authentication/data/repositories/auth_repository_impl.dart';
import '../../../profile/data/models/health_profile.dart';
import '../../../profile/data/models/user_profile.dart';
import '../../../profile/data/repositories/profile_repository_impl.dart';
import '../../data/repositories/caregiver_repository_impl.dart';
import '../widgets/patient_summary_card.dart';

class CaregiverDashboard extends StatefulWidget {
  const CaregiverDashboard({super.key});

  @override
  State<CaregiverDashboard> createState() => _CaregiverDashboardState();
}

class _CaregiverDashboardState extends State<CaregiverDashboard> {
  int _selectedBottomIndex = 0;
  bool _isLoading = true;
  List<UserProfile> _linkedPatients = [];
  String _caregiverName = 'Caregiver';
  String _caregiverId = '';
  String? _photo;
  final Map<String, Future<HealthProfile?>> _stageFutures = {};

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    final user = AuthStateService.instance.currentFirebaseUser;
    if (user != null) {
      _caregiverId = user.uid;
      _caregiverName = user.displayName ?? 'Caregiver';

      try {
        final patients = await CaregiverRepositoryImpl()
            .getLinkedPatientProfiles(caregiverId: _caregiverId);
        String? photo;
        try {
          final own = await ProfileRepositoryImpl().getUserProfile(
            uid: _caregiverId,
          );
          photo = own?.photoBase64;
          if (own != null && own.name.isNotEmpty) _caregiverName = own.name;
        } catch (_) {}
        if (mounted) {
          setState(() {
            _photo = photo;
            _linkedPatients = patients;
            _isLoading = false;
          });
        }
      } catch (e) {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    } else {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _showLinkPatientDialog() {
    final formKey = GlobalKey<FormState>();
    final emailController = TextEditingController();
    bool isLinking = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: const Text('Link Patient'),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Enter the registered patient\'s email address. The patient will be asked to approve your request.',
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      label: 'Patient Email',
                      hintText: 'patient@example.com',
                      icon: Icons.mail_outline_rounded,
                      controller: emailController,
                      keyboardType: TextInputType.emailAddress,
                      validator: Validators.validateEmail,
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isLinking
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: isLinking
                      ? null
                      : () async {
                          if (formKey.currentState?.validate() ?? false) {
                            setDialogState(() {
                              isLinking = true;
                            });

                            try {
                              final me = AuthStateService.instance;
                              await CaregiverRepositoryImpl().sendLinkRequest(
                                caregiverId: _caregiverId,
                                caregiverName:
                                    me.currentUserProfile?.name ??
                                    me.currentFirebaseUser?.displayName ??
                                    'Caregiver',
                                caregiverEmail:
                                    me.currentFirebaseUser?.email ?? '',
                                patientEmail: emailController.text.trim(),
                              );

                              if (dialogContext.mounted) {
                                SnackbarUtils.showSuccess(
                                  dialogContext,
                                  'Request sent. The patient must approve it before you can see their data.',
                                );
                                Navigator.pop(dialogContext);
                              }

                              if (mounted) {
                                _loadDashboardData();
                              }
                            } catch (e) {
                              setDialogState(() {
                                isLinking = false;
                              });

                              if (dialogContext.mounted) {
                                final err = AppException.fromFirebaseException(
                                  e,
                                );
                                SnackbarUtils.showError(
                                  dialogContext,
                                  err.message,
                                );
                              }
                            }
                          }
                        },
                  child: isLinking
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Send Request'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _handleLogout() async {
    await AuthRepositoryImpl().signOut();
    AuthStateService.instance.setCurrentUser(null);
    if (!mounted) return;
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final count = _linkedPatients.length;
    return Scaffold(
      extendBody: true,
      backgroundColor: Colors.white,
      body: AppBackdrop(
        child: SafeArea(
          child: _isLoading
              ? const AppLoader(message: 'Loading dashboard...')
              : RefreshIndicator(
                  onRefresh: _loadDashboardData,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 120),
                    children: [
                      Row(
                        children: [
                          AppAvatar(
                            name: _caregiverName,
                            photoBase64: _photo,
                            size: 56,
                            gradient: AppGradients.teal,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppFormat.greeting(),
                                  style: const TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  AppFormat.firstName(
                                    _caregiverName,
                                    fallback: 'Caregiver',
                                  ),
                                  style: const TextStyle(
                                    color: AppColors.titleNavy,
                                    fontSize: 27,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Logout',
                            onPressed: _handleLogout,
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.white,
                            ),
                            icon: const Icon(
                              Icons.logout_rounded,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      AppHeroCard(
                        eyebrow: 'CAREGIVER PORTAL',
                        title: count == 0
                            ? 'Link your first\npatient'
                            : 'You are caring for\n$count ${count == 1 ? 'patient' : 'patients'}',
                        subtitle:
                            'Follow memory progress, manage life stories and support daily care.',
                        buttonLabel: 'Link a patient',
                        onPressed: _showLinkPatientDialog,
                      ),
                      const SizedBox(height: 26),
                      const AppSectionTitle('Your patients'),
                      const SizedBox(height: 12),
                      if (_linkedPatients.isEmpty)
                        const AppEmptyState(
                          icon: Icons.people_outline_rounded,
                          title: 'No linked patients yet',
                          message:
                              'Tap "Link a patient" and enter their email. They will be asked to approve your request.',
                        )
                      else
                        for (final patient in _linkedPatients)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: FutureBuilder<HealthProfile?>(
                              future: _stageFutures.putIfAbsent(
                                patient.uid,
                                () => CaregiverRepositoryImpl()
                                    .getPatientHealthProfile(
                                      patientId: patient.uid,
                                    ),
                              ),
                              builder: (context, snapshot) {
                                return PatientSummaryCard(
                                  patientName: patient.name,
                                  photoBase64: patient.photoBase64,
                                  dementiaStage:
                                      snapshot.data?.dementiaStage ??
                                      'Unspecified',
                                  relationship: 'Linked patient',
                                  onViewDetails: () {
                                    Navigator.pushNamed(
                                      context,
                                      AppRoutes.linkedPatient,
                                      arguments: patient,
                                    );
                                  },
                                );
                              },
                            ),
                          ),
                    ],
                  ),
                ),
        ),
      ),
      bottomNavigationBar: CogniCareBottomBar(
        currentIndex: _selectedBottomIndex,
        isCaregiver: true,
        onTap: (index) async {
          if (index == 1) {
            await Navigator.pushNamed(context, AppRoutes.caregiverProfile);
            if (mounted) {
              setState(() {
                _selectedBottomIndex = 0;
              });
            }
          } else {
            setState(() {
              _selectedBottomIndex = index;
            });
          }
        },
      ),
    );
  }
}
