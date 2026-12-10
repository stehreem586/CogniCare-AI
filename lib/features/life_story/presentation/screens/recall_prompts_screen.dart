import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../widgets/life_story_bottom_bar.dart';
import '../../../../core/widgets/app_ui_kit.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../services/auth_state_service.dart';
import '../../data/patient_scope.dart';
import '../../data/models/memory_model.dart';
import '../../data/models/recall_prompt_model.dart';
import '../../data/datasources/recall_prompt_service.dart';
import '../../data/datasources/recall_session_repository.dart';
import 'recall_session_screen.dart';
import '../../data/repositories/memory_repository_impl.dart';
import '../../domain/repositories/memory_repository.dart';
import '../widgets/edit_prompt_dialog.dart';
import '../widgets/memory_illustration.dart';

/// Screen implementing FE-4: Generate memory recall prompts for users based on stored data.
class RecallPromptsScreen extends StatefulWidget {
  final MemoryRepository? memoryRepository;
  final String? patientId;
  final bool readOnly;

  const RecallPromptsScreen({
    super.key,
    this.memoryRepository,
    this.patientId,
    this.readOnly = false,
  });

  @override
  State<RecallPromptsScreen> createState() => _RecallPromptsScreenState();
}

class _RecallPromptsScreenState extends State<RecallPromptsScreen> {
  late final MemoryRepository _memoryRepository;
  final RecallPromptService _promptService = RecallPromptService();

  bool _isLoading = true;
  List<MemoryModel> _memories = [];
  List<RecallPromptModel> _prompts = [];
  int _featuredIndex = 0;

  String _patientId = '';

  bool get _isPatientView =>
      widget.readOnly ||
      (Firebase.apps.isNotEmpty &&
          AuthStateService.instance.currentUserProfile?.role == 'patient');

  @override
  void initState() {
    super.initState();
    _memoryRepository = widget.memoryRepository ?? MemoryRepositoryImpl();
    _patientId = PatientScope.resolve(widget.patientId) ?? '';

    // Demo prompts are only used when Firebase is not initialised (widget
    // tests). In the real app prompts come from Firestore and the patient's
    // own memories.
    if (!_isPatientView && Firebase.apps.isEmpty) {
      _promptService.initializeWithDefaults();
    } else {
      _promptService.clear();
    }
    _prompts = _promptService.prompts;

    if (!_isPatientView && _patientId.isNotEmpty) {
      _loadData();
    } else {
      _isLoading = false;
    }
  }

  Future<void> _loadData() async {
    final list = await _memoryRepository.getMemories(patientId: _patientId);
    if (!_isPatientView && Firebase.apps.isNotEmpty) {
      final saved = await RecallPromptRepository.fetchAll(_patientId);
      final cleaned = saved.map((prompt) {
        if (prompt.status != 'sent' &&
            RecallPromptService.isLegacyInvalidQuestion(prompt.question)) {
          final matches = list.where((m) => m.id == prompt.memoryId);
          if (matches.isNotEmpty) {
            final replacement = _promptService.promptForMemory(
              matches.first,
              allMemories: list,
            );
            return replacement.copyWith(
              id: prompt.id,
              scheduledTime: prompt.scheduledTime,
              status: prompt.status,
            );
          }
        }
        return prompt;
      }).toList();
      _promptService.replaceAll(
        _promptService.seedFromMemories(list, existing: cleaned),
      );
    }
    if (mounted) {
      setState(() {
        _memories = list;
        _prompts = _promptService.prompts;
        _isLoading = false;
      });
    }
  }

  void _generateAIPrompt() {
    final generated = _promptService.generatePromptFromMemories(_memories);
    RecallPromptRepository.save(_patientId, generated);
    setState(() {
      _prompts = _promptService.prompts;
      _featuredIndex = 0; // Point to the newly generated prompt
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: const [
            Icon(
              Icons.auto_awesome_rounded,
              color: AppColors.accentAmber,
              size: 20,
            ),
            SizedBox(width: 8),
            Expanded(child: Text('New recall prompt generated from memories!')),
          ],
        ),
        backgroundColor: AppColors.navyDeep,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _sendPrompt(RecallPromptModel prompt) {
    _promptService.sendPrompt(prompt.id);
    // Stored in Firestore so the patient's "Do you remember?" session uses it.
    RecallPromptRepository.save(_patientId, prompt.copyWith(status: 'sent'));

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Colors.white),
            const SizedBox(width: 10),
            Expanded(
              child: Text('Prompt dispatched for ${prompt.memoryTitle}!'),
            ),
          ],
        ),
        backgroundColor: AppColors.success,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _openEditDialog(RecallPromptModel prompt) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return EditPromptDialog(
          prompt: prompt,
          onSave: (updated) {
            setState(() {
              _promptService.updatePrompt(updated);
              _prompts = _promptService.prompts;
            });
            RecallPromptRepository.save(_patientId, updated);

            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Prompt updated successfully!'),
                backgroundColor: AppColors.primary,
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _pickScheduleTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 17, minute: 0),
    );

    if (picked != null) {
      final formattedHour = picked.hourOfPeriod == 0 ? 12 : picked.hourOfPeriod;
      final minuteStr = picked.minute.toString().padLeft(2, '0');
      final period = picked.period == DayPeriod.am ? 'AM' : 'PM';
      final newTime = '$formattedHour:$minuteStr $period';

      setState(() {
        _promptService.smartScheduleTime = newTime;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Smart schedule updated to daily at $newTime'),
            backgroundColor: AppColors.primary,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final featuredPrompt =
        _prompts.isNotEmpty && _featuredIndex < _prompts.length
        ? _prompts[_featuredIndex]
        : null;

    final queuedPrompts = _prompts
        .asMap()
        .entries
        .where((entry) => entry.key != _featuredIndex)
        .map((entry) => MapEntry(entry.key, entry.value))
        .toList();

    if (_isPatientView) {
      return RecallSessionScreen(
        patientId: _patientId,
        memoryRepository: _memoryRepository,
      );
    }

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
                          // 1. Curved Navy Header matching media_1795109518619_1f82d867.jpg
                          _buildHeader(),

                          const SizedBox(height: 18),

                          // 2. Large Featured Prompt Card
                          if (featuredPrompt != null)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                              ),
                              child: _buildFeaturedCard(featuredPrompt),
                            ),

                          const SizedBox(height: 16),

                          // 3. Queued Upcoming Prompts List
                          if (queuedPrompts.isNotEmpty) ...[
                            ...queuedPrompts.map((entry) {
                              final idx = entry.key;
                              final prompt = entry.value;
                              return Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  0,
                                  20,
                                  10,
                                ),
                                child: _buildQueueCard(prompt, idx),
                              );
                            }),
                          ],

                          const SizedBox(height: 8),

                          // 4. Smart Schedule Banner
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: _buildScheduleBanner(),
                          ),

                          const SizedBox(height: 28),
                        ],
                      ),
                    ),
                  ),
                  LifeStoryBottomBar(
                    currentIndex: 4,
                    patientId: _patientId,
                  ),
                ],
              ),
            ),
    );
  }

  /// The photo uploaded for the prompt's memory (prompts saved earlier may
  /// not carry it themselves, so it is looked up from the memory).
  Widget _promptPhoto(RecallPromptModel prompt) {
    MemoryModel? memory;
    for (final m in _memories) {
      if (m.id == prompt.memoryId) {
        memory = m;
        break;
      }
    }
    String? pick(String? own, String? fromMemory) =>
        (own?.isNotEmpty ?? false) ? own : fromMemory;
    return MemoryIllustration(
      localImagePath: pick(prompt.localImagePath, memory?.localImagePath),
      photoBase64: pick(prompt.photoBase64, memory?.photoBase64),
      photoUrl: pick(prompt.photoUrl, memory?.photoUrl),
      fit: BoxFit.cover,
    );
  }

  Widget _buildHeader() {
    return SafeArea(
      bottom: false,
      child: AppPageHeader(
        title: 'Recall prompts',
        subtitle: 'From stored memories',
        actions: [
          FilledButton.icon(
            onPressed: _generateAIPrompt,
            icon: const Icon(Icons.auto_awesome, size: 16),
            label: const Text('Generate'),
          ),
        ],
      ),
    );
  }

  Widget _buildFeaturedCard(RecallPromptModel prompt) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Image Banner with Difficulty Badge
            Stack(
              children: [
                SizedBox(
                  width: double.infinity,
                  height: 140,
                  child: _promptPhoto(prompt),
                ),

                // Difficulty Pill Badge (e.g. "Easy")
                Positioned(
                  top: 14,
                  left: 14,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.25),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Text(
                      prompt.difficulty,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),

            // Card Text Content & Buttons
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'From: ${prompt.memoryTitle}',
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),

                  const SizedBox(height: 6),

                  Text(
                    '"${prompt.question}"',
                    style: const TextStyle(
                      color: AppColors.titleNavy,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.2,
                      height: 1.35,
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Action Buttons: Send & Edit
                  Row(
                    children: [
                      // Send Button
                      Expanded(
                        child: GestureDetector(
                          onTap: () => _sendPrompt(prompt),
                          behavior: HitTestBehavior.opaque,
                          child: Container(
                            height: 48,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xFF48BB78), AppColors.success],
                              ),
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(
                                    0xFF2EAA55,
                                  ).withValues(alpha: 0.35),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: const [
                                Icon(
                                  Icons.near_me_rounded,
                                  color: Colors.white,
                                  size: 18,
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'Send',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(width: 12),

                      // Edit Button
                      Expanded(
                        child: GestureDetector(
                          onTap: () => _openEditDialog(prompt),
                          behavior: HitTestBehavior.opaque,
                          child: Container(
                            height: 48,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: AppColors.borderStrong,
                                width: 1.2,
                              ),
                            ),
                            child: const Center(
                              child: Text(
                                'Edit',
                                style: TextStyle(
                                  color: AppColors.primary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQueueCard(RecallPromptModel prompt, int originalIndex) {
    return GestureDetector(
      onTap: () {
        setState(() {
          _featuredIndex = originalIndex;
        });
      },
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            // Left Thumbnail
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 58,
                height: 58,
                child: _promptPhoto(prompt),
              ),
            ),

            const SizedBox(width: 14),

            // Middle Content: Question & Subtitle
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '"${prompt.question}"',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppColors.titleNavy,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${prompt.difficulty} • ${prompt.memoryTitle}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScheduleBanner() {
    return GestureDetector(
      onTap: _pickScheduleTime,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.infoLight,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.primarySoft, width: 1.0),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.access_time_rounded,
              color: AppColors.primary,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Smart schedule: daily at ${_promptService.smartScheduleTime}',
                style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.primary,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
