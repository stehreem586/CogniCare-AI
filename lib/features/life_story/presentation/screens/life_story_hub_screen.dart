import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../../../../core/widgets/app_ui_kit.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/constants/app_tokens.dart';
import '../../../../app/app_navigator.dart';
import '../../../../app/routes.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../services/auth_state_service.dart';
import '../../../caregiver/data/repositories/caregiver_repository_impl.dart';
import '../../data/patient_scope.dart';
import '../widgets/no_patient_view.dart';
import '../../data/models/memory_model.dart';
import '../../data/repositories/memory_repository_impl.dart';
import '../../domain/repositories/memory_repository.dart';
import '../widgets/life_story_bottom_bar.dart';
import '../widgets/memory_card.dart';
import '../widgets/memory_detail_actions.dart';
import '../../data/datasources/recall_session_repository.dart';
import '../../data/datasources/recall_session_service.dart';

class LifeStoryHubScreen extends StatefulWidget {
  final MemoryRepository? memoryRepository;
  final String? patientId;
  final String? patientName;
  final bool readOnly;

  const LifeStoryHubScreen({
    super.key,
    this.memoryRepository,
    this.patientId,
    this.patientName,
    this.readOnly = false,
  });

  @override
  State<LifeStoryHubScreen> createState() => _LifeStoryHubScreenState();
}

class _LifeStoryHubScreenState extends State<LifeStoryHubScreen> {
  late final MemoryRepository _memoryRepository;
  bool _isLoading = true;
  List<MemoryModel> _memories = [];

  String _patientName = 'Patient';
  String _patientDetails = 'Stage not set';
  String _patientId = '';
  /// Average of the latest recall sessions; null until a session is done.
  int? _recallPercentage;

  bool get _isPatientView =>
      widget.readOnly ||
      (Firebase.apps.isNotEmpty &&
          AuthStateService.instance.currentUserProfile?.role == 'patient');

  @override
  void initState() {
    super.initState();
    _memoryRepository = widget.memoryRepository ?? MemoryRepositoryImpl();
    _patientId = PatientScope.resolve(widget.patientId) ?? '';
    if (widget.patientName != null) _patientName = widget.patientName!;
    _loadHubData();
  }

  Future<void> _loadHubData() async {
    // The patient was fixed in initState (PatientScope) and is never replaced
    // here: a caregiver may have several linked patients and must see the
    // one they opened, not "the first linked patient".
    if (_isPatientView) {
      _patientName =
          widget.patientName ??
          (Firebase.apps.isNotEmpty
              ? AuthStateService.instance.currentUserProfile?.name
              : null) ??
          (Firebase.apps.isNotEmpty
              ? AuthStateService.instance.currentFirebaseUser?.displayName
              : null) ??
          'My';
    }

    if (_patientId.isEmpty) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }
    final list = await _memoryRepository.getMemories(patientId: _patientId);
    await _loadPatientSummary();
    if (mounted) {
      setState(() {
        _memories = list;
        _isLoading = false;
      });
    }
  }

  /// Real dementia stage and recall score for the header card.
  Future<void> _loadPatientSummary() async {
    if (Firebase.apps.isEmpty || _patientId.isEmpty) return;
    try {
      final health = await CaregiverRepositoryImpl().getPatientHealthProfile(
        patientId: _patientId,
      );
      final stage = health?.dementiaStage ?? 'Unspecified';
      _patientDetails = stage.isEmpty || stage == 'Unspecified'
          ? 'Stage not set'
          : '$stage stage';
      final sessions = await RecallSessionRepository.fetch(
        _patientId,
        limit: 3,
      );
      _recallPercentage = sessions.isEmpty
          ? null
          : RecallSessionService.averageScore(sessions);
    } catch (_) {}
  }

  void _showMemoryDetail(MemoryModel memory) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.7,
          minChildSize: 0.5,
          maxChildSize: 0.9,
          expand: false,
          builder: (_, scrollController) {
            return SingleChildScrollView(
              controller: scrollController,
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: SizedBox(
                      width: double.infinity,
                      height: 200,
                      child: MemoryCard(memory: memory),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    memory.title,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: AppColors.titleNavy,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.calendar_today_outlined,
                        size: 16,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${memory.date.day} ${_monthName(memory.date.month)} ${memory.date.year}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(width: 16),
                      const Icon(
                        Icons.location_on_outlined,
                        size: 18,
                        color: AppColors.brandTeal,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        memory.place,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Era: ${memory.era}',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.bold,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (memory.taggedPeople.isNotEmpty) ...[
                    const Text(
                      'Tagged People:',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.titleNavy,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: memory.taggedPeople.map((person) {
                        return Chip(
                          backgroundColor: AppColors.surfaceBlue,
                          side: const BorderSide(color: AppColors.primarySoft),
                          avatar: CircleAvatar(
                            backgroundColor: AppColors.primary,
                            child: Text(
                              person.isNotEmpty ? person[0].toUpperCase() : '?',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          label: Text(
                            person,
                            style: const TextStyle(
                              color: AppColors.titleNavy,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 18),
                  ],
                  if (memory.audioDurationSeconds > 0) ...[
                    const Text(
                      'Voice Story:',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.titleNavy,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceSubtle,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          const CircleAvatar(
                            backgroundColor: AppColors.success,
                            radius: 18,
                            child: Icon(
                              Icons.play_arrow_rounded,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'Voice memory recorded by Caregiver',
                              style: TextStyle(
                                fontWeight: FontWeight.w500,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          Text(
                            '0:${memory.audioDurationSeconds.toString().padLeft(2, '0')}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (!_isPatientView) ...[
                    const SizedBox(height: 22),
                    MemoryDetailActions(
                      memory: memory,
                      patientId: _patientId,
                      memoryRepository: _memoryRepository,
                      onEdited: (updated) {
                        setState(() {
                          final idx = _memories.indexWhere(
                            (m) => m.id == updated.id,
                          );
                          if (idx >= 0) {
                            _memories[idx] = updated;
                          }
                        });
                      },
                      onDeleted: () {
                        setState(() {
                          _memories.removeWhere((m) => m.id == memory.id);
                        });
                      },
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// Patients start an interactive session (FE-5); caregivers see progress.
  void _showRecallSessionDialog() => AppNavigator.toPatientId(
    context,
    _isPatientView ? AppRoutes.recallSession : AppRoutes.recallProgress,
    _patientId,
    patientName: _patientName,
  );

  String _monthName(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return months[(month - 1).clamp(0, 11)];
  }

  @override
  Widget build(BuildContext context) {
    if (!_isLoading && _patientId.isEmpty) return const NoPatientView();
    return Scaffold(
      backgroundColor: AppColors.bgGradientTop,
      body: _isLoading
          ? const AppLoadingView()
          : AppBackdrop(
              child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 1. Deep Blue Curved Header Section
                        _buildHeader(),

                        const SizedBox(height: 24),

                        // 2. Continue Building Header & Carousel
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _isPatientView
                                    ? 'My Memories'
                                    : '${_patientName}\'s Memories',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.titleNavy,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              if (!_isPatientView)
                                TextButton(
                                  onPressed: () => AppNavigator.toPatientId(
                                    context,
                                    AppRoutes.memoryLibrary,
                                    _patientId,
                                    patientName: _patientName,
                                  ),
                                  child: const Text(
                                    'See all',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 12),

                        // Horizontal Memory Cards Carousel
                        SizedBox(
                          height: 140,
                          child: _memories.isEmpty
                              ? Center(
                                  child: Text(
                                    _isPatientView
                                        ? 'Your memories will appear here when your caregiver adds them.'
                                        : 'No memories yet. Tap + below to add one!',
                                  ),
                                )
                              : ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                  ),
                                  physics: const BouncingScrollPhysics(),
                                  itemCount: _memories.length,
                                  separatorBuilder: (context, index) =>
                                      const SizedBox(width: 14),
                                  itemBuilder: (context, index) {
                                    final memory = _memories[index];
                                    return SizedBox(
                                      width: 155,
                                      child: MemoryCard(
                                        memory: memory,
                                        onTap: () => _showMemoryDetail(memory),
                                        onEdit: _isPatientView
                                            ? null
                                            : () =>
                                                  MemoryDetailActions.editMemory(
                                                    context,
                                                    memory: memory,
                                                    patientId: _patientId,
                                                    memoryRepository:
                                                        _memoryRepository,
                                                    onEdited: (updated) {
                                                      setState(() {
                                                        final idx = _memories
                                                            .indexWhere(
                                                              (m) =>
                                                                  m.id ==
                                                                  updated.id,
                                                            );
                                                        if (idx >= 0) {
                                                          _memories[idx] =
                                                              updated;
                                                        }
                                                      });
                                                    },
                                                  ),
                                        onDelete: _isPatientView
                                            ? null
                                            : () =>
                                                  MemoryDetailActions.deleteMemory(
                                                    context,
                                                    memory: memory,
                                                    patientId: _patientId,
                                                    memoryRepository:
                                                        _memoryRepository,
                                                    onDeleted: () {
                                                      setState(() {
                                                        _memories.removeWhere(
                                                          (m) =>
                                                              m.id == memory.id,
                                                        );
                                                      });
                                                    },
                                                  ),
                                      ),
                                    );
                                  },
                                ),
                        ),

                        const SizedBox(height: 24),

                        // 3. Next Session Prompt Card (Vibrant Green)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: GestureDetector(
                            onTap: _showRecallSessionDialog,
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 16,
                              ),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color(0xFF48BB78),
                                    AppColors.success,
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(
                                      0xFF2EAA55,
                                    ).withValues(alpha: 0.35),
                                    blurRadius: 14,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Row(
                                children: [
                                  // Play Button Circle
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.22,
                                      ),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Center(
                                      child: Icon(
                                        Icons.play_arrow_rounded,
                                        color: Colors.white,
                                        size: 26,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 14),

                                  // Text Content
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          Firebase.apps.isEmpty
                                              ? 'Next session • 5:00 PM'
                                              : (_isPatientView
                                                    ? 'Start memory activity'
                                                    : 'Patient recall progress'),
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            letterSpacing: -0.1,
                                          ),
                                        ),
                                        SizedBox(height: 3),
                                        Text(
                                          Firebase.apps.isEmpty
                                              ? '"Who is this?" • 8 photos'
                                              : '${_memories.length} memories ready for recall',
                                          style: TextStyle(
                                            color: AppColors.successLight,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 30),
                      ],
                    ),
                  ),
                ),

                // Docked Bottom Navigation Bar
                LifeStoryBottomBar(
                  currentIndex: 0,
                  onTap: (index) {},
                  readOnly:
                      widget.readOnly ||
                      (Firebase.apps.isNotEmpty &&
                          AuthStateService.instance.currentUserProfile?.role ==
                              'patient'),
                  patientId: _patientId,
                  patientName: _patientName,
                ),
              ],
            ),
            ),
    );
  }

  /// Shared page header plus a light summary card: whose story, their
  /// dementia stage and recent recall score.
  Widget _buildHeader() {
    final title = _isPatientView ? 'My memories' : "$_patientName's life story";
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 0, 0, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppPageHeader(title: title),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: AppRadius.lgAll,
                  border: Border.all(color: AppColors.borderSoft, width: 1.2),
                  boxShadow: const [
                    BoxShadow(
                      color: AppColors.shadowSoft,
                      blurRadius: 16,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: const BoxDecoration(
                        color: AppColors.primaryLight,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.person_rounded,
                        color: AppColors.primary,
                        size: 30,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _patientName,
                            style: AppTextStyles.cardTitle,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '$_patientDetails  •  ${_memories.length} '
                            '${_memories.length == 1 ? 'memory' : 'memories'}',
                            style: AppTextStyles.caption,
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          _recallPercentage == null
                              ? '--'
                              : '$_recallPercentage%',
                          style: const TextStyle(
                            color: AppColors.success,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          _recallPercentage == null
                              ? 'no sessions yet'
                              : 'recall',
                          style: AppTextStyles.caption,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
