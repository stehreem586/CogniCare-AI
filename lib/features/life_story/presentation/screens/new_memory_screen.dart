import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../app/route_args.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../app/routes.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/image_compressor.dart';
import '../../../../core/utils/snackbar_utils.dart';
import '../../../../services/auth_state_service.dart';
import '../../data/patient_scope.dart';
import '../../data/models/memory_model.dart';
import '../../data/repositories/memory_repository_impl.dart';
import '../../domain/repositories/memory_repository.dart';
import '../widgets/adaptive_photo.dart';
import '../widgets/people_tag_dialog.dart';

class NewMemoryScreen extends StatefulWidget {
  final MemoryRepository? memoryRepository;
  final String? patientId;
  final MemoryModel? existingMemory;

  const NewMemoryScreen({
    super.key,
    this.memoryRepository,
    this.patientId,
    this.existingMemory,
    this.initialEra,
  });

  /// Era to preselect for a new memory (e.g. from the timeline).
  final String? initialEra;

  @override
  State<NewMemoryScreen> createState() => _NewMemoryScreenState();
}

class _NewMemoryScreenState extends State<NewMemoryScreen> {
  final _formKey = GlobalKey<FormState>();

  late final MemoryRepository _memoryRepository;
  late final TextEditingController _titleController;
  late final TextEditingController _placeController;

  DateTime _selectedDate = DateTime.now();
  String _selectedEra = 'Childhood';
  List<String> _taggedPeople = [];

  /// Kept only for memories saved with an old drawn preset; new memories
  /// use uploaded photos only.
  String? _illustrationKey;

  /// Compressed photo (base64 JPEG) that is stored in Firestore with the memory.
  String? _photoBase64;
  String? _photoInfo;
  bool _isProcessingPhoto = false;
  bool _isSaving = false;

  final ImagePicker _picker = ImagePicker();

  final List<String> _eras = const ['Childhood', 'Adulthood', 'Recent'];

  bool get _isEditing => widget.existingMemory != null;

  @override
  void initState() {
    super.initState();
    _memoryRepository = widget.memoryRepository ?? MemoryRepositoryImpl();
    final existing = widget.existingMemory;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _placeController = TextEditingController(text: existing?.place ?? '');
    if (existing != null) {
      _selectedDate = existing.date;
      _selectedEra = _eras.contains(existing.era) ? existing.era : 'Childhood';
      _taggedPeople = List<String>.from(existing.taggedPeople);
      _illustrationKey = existing.illustrationKey;
      _photoBase64 = existing.photoBase64;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final era = widget.initialEra;
    if (era != null && _eras.contains(era)) {
      _selectedEra = era;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _placeController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 85,
      );

      if (image != null) {
        setState(() => _isProcessingPhoto = true);
        final original = await image.readAsBytes();
        final compressed = await ImageCompressor.compressMemoryPhoto(original);
        if (!mounted) return;
        setState(() {
          _photoBase64 = compressed.base64;
          _photoInfo =
              'Photo compressed to ${compressed.sizeLabel} (${compressed.width}x${compressed.height})';
          _illustrationKey = null; // Use the real photo
          _isProcessingPhoto = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isProcessingPhoto = false);
        SnackbarUtils.showError(context, 'Failed to pick image: $e');
      }
    }
  }

  void _showImageOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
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
                const SizedBox(height: 16),
                const Text(
                  'Add a photo',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.titleNavy,
                  ),
                ),
                const SizedBox(height: 14),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.surfaceBlue,
                    child: Icon(
                      Icons.photo_library_outlined,
                      color: AppColors.primary,
                    ),
                  ),
                  title: const Text(
                    'Choose from Gallery',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickImage(ImageSource.gallery);
                  },
                ),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.surfaceBlue,
                    child: Icon(
                      Icons.camera_alt_outlined,
                      color: AppColors.primary,
                    ),
                  ),
                  title: const Text(
                    'Take a Photo',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickImage(ImageSource.camera);
                  },
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(1920),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.primary,
              onPrimary: Colors.white,
              onSurface: AppColors.titleNavy,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Future<void> _openPeopleTagDialog() async {
    final result = await showDialog<List<String>>(
      context: context,
      builder: (_) => PeopleTagDialog(initialTags: _taggedPeople),
    );

    if (result != null) {
      setState(() {
        _taggedPeople = result;
      });
    }
  }

  Future<void> _handleSaveMemory() async {
    if (_titleController.text.trim().isEmpty) {
      SnackbarUtils.showError(context, 'Please enter a title for the memory.');
      return;
    }
    if (_isProcessingPhoto) {
      SnackbarUtils.showInfo(
        context,
        'Please wait, the photo is being compressed.',
      );
      return;
    }

    setState(() {
      _isSaving = true;
    });

    final existing = widget.existingMemory;
    final targetPatientId = PatientScope.resolve(
      widget.patientId ?? existing?.patientId,
    );
    if (targetPatientId == null) {
      setState(() => _isSaving = false);
      SnackbarUtils.showError(context, PatientScope.noPatientMessage);
      return;
    }

    final caregiverId =
        (Firebase.apps.isNotEmpty
            ? AuthStateService.instance.currentFirebaseUser?.uid
            : null) ??
        (existing?.caregiverId.isNotEmpty == true
            ? existing!.caregiverId
            : 'caregiver_1');

    final memoryToSave = MemoryModel(
      id: existing?.id ?? 'mem_${DateTime.now().millisecondsSinceEpoch}',
      patientId: targetPatientId,
      caregiverId: caregiverId,
      title: _titleController.text.trim(),
      date: _selectedDate,
      place: _placeController.text.trim(),
      era: _selectedEra,
      illustrationKey: _illustrationKey,
      photoBase64: _photoBase64,
      localImagePath: _photoBase64 == null && _illustrationKey == null
          ? existing?.localImagePath
          : null,
      photoUrl: _photoBase64 == null && _illustrationKey == null
          ? existing?.photoUrl
          : null,
      taggedPeople: _taggedPeople,
      audioPath: existing?.audioPath,
      audioDurationSeconds: existing?.audioDurationSeconds ?? 0,
      aiSuggestions: existing?.aiSuggestions ?? const [],
      createdAt: existing?.createdAt ?? DateTime.now(),
      isFavorite: existing?.isFavorite ?? false,
    );

    try {
      if (_isEditing) {
        await _memoryRepository.updateMemory(memory: memoryToSave);
      } else {
        await _memoryRepository.addMemory(memory: memoryToSave);
      }

      if (!mounted) return;
      setState(() {
        _isSaving = false;
      });

      SnackbarUtils.showSuccess(
        context,
        _isEditing
            ? 'Memory updated successfully!'
            : 'Memory saved successfully to life story!',
      );

      if (_isEditing) {
        Navigator.of(context).pop(memoryToSave);
      } else {
        final args = PatientArgs(patientId: targetPatientId);
        Navigator.of(context).pushReplacementNamed(
          AppRoutes.withQuery(AppRoutes.memoryLibrary, args.toQuery()),
          arguments: args,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
        SnackbarUtils.showError(context, 'Failed to save memory: $e');
      }
    }
  }

  String _formatDate(DateTime d) {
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
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: _isEditing ? 'Edit memory' : 'New memory',
      padding: EdgeInsets.zero,
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Photo Preview Card with "Change photo" Button
                _buildPhotoPreviewCard(),

                const SizedBox(height: 14),

                // 3. Title Input Field
                _buildTitleField(),

                const SizedBox(height: 12),

                // 4. Date and Place Row
                _buildDateAndPlaceRow(),

                const SizedBox(height: 16),

                // 5. Era Selector (Childhood, Adulthood, Recent)
                _buildEraSelector(),

                const SizedBox(height: 16),

                // 6. People Tagging Row
                _buildPeopleTagRow(),

                const SizedBox(height: 16),

                const SizedBox(height: 28),

                // 8. "Save memory" Button
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : _handleSaveMemory,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.success,
                      foregroundColor: Colors.white,
                      elevation: 2,
                      shadowColor: const Color(
                        0xFF2EAA55,
                      ).withValues(alpha: 0.4),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(27),
                      ),
                    ),
                    child: _isSaving
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            _isEditing ? 'Update memory' : 'Save memory',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.1,
                            ),
                          ),
                  ),
                ),

                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// True when the memory has a real photo (new or already saved).
  bool get _hasPhoto =>
      (_photoBase64?.isNotEmpty ?? false) ||
      (widget.existingMemory?.photoBase64?.isNotEmpty ?? false) ||
      (widget.existingMemory?.photoUrl?.isNotEmpty ?? false) ||
      (widget.existingMemory?.localImagePath?.isNotEmpty ?? false);

  /// Empty photo area: one large "Add photo" target.
  Widget _buildAddPhotoPrompt() {
    return Material(
      color: AppColors.surfaceBlue,
      child: InkWell(
        key: const ValueKey('memory-add-photo'),
        onTap: _showImageOptions,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.add_a_photo_rounded,
                  color: Colors.white,
                  size: 32,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Add photo',
                style: TextStyle(
                  color: AppColors.titleNavy,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'From your gallery or camera',
                style: TextStyle(color: AppColors.textBody, fontSize: 14),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPhotoPreviewCard() {
    return Container(
      width: double.infinity,
      height: 260,
      decoration: BoxDecoration(
        color: _hasPhoto ? AppColors.textPrimary : AppColors.surfaceBlue,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Image / Illustrated Scene
            if (_hasPhoto)
              AdaptivePhoto(
                photoBase64: _photoBase64,
                localImagePath: _photoBase64 == null
                    ? widget.existingMemory?.localImagePath
                    : null,
                photoUrl: _photoBase64 == null
                    ? widget.existingMemory?.photoUrl
                    : null,
                height: 260,
                borderRadius: 22,
              )
            else
              _buildAddPhotoPrompt(),

            if (_isProcessingPhoto)
              Container(
                color: Colors.black.withValues(alpha: 0.45),
                child: const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                ),
              ),

            if (_photoInfo != null && !_isProcessingPhoto)
              Positioned(
                left: 14,
                bottom: 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    _photoInfo!,
                    style: const TextStyle(color: Colors.white, fontSize: 11),
                  ),
                ),
              ),

            // Change Photo Button at Bottom-Right
            if (_hasPhoto)
              Positioned(
                right: 14,
                bottom: 14,
                child: GestureDetector(
                  onTap: _showImageOptions,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.3),
                        width: 1.0,
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.camera_alt_outlined,
                          size: 16,
                          color: Colors.white,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Change photo',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTitleField() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border, width: 1.2),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Row(
        children: [
          const Icon(
            Icons.favorite_border_rounded,
            color: AppColors.primary,
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Title',
                labelStyle: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
                hintText: 'e.g. Family picnic',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(vertical: 8),
              ),
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.titleNavy,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateAndPlaceRow() {
    return Row(
      children: [
        // Date
        Expanded(
          child: GestureDetector(
            onTap: _selectDate,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.border, width: 1.2),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    color: AppColors.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Date',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textMuted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _formatDate(_selectedDate),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.titleNavy,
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

        const SizedBox(width: 12),

        // Place
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border, width: 1.2),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  color: AppColors.brandTeal,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _placeController,
                    decoration: const InputDecoration(
                      labelText: 'Place',
                      labelStyle: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                      hintText: 'e.g. Murree',
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(vertical: 6),
                    ),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.titleNavy,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEraSelector() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: _eras.map((era) {
          final isSelected = _selectedEra == era;
          return Expanded(
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _selectedEra = era;
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.3),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Center(
                  child: Text(
                    era,
                    style: TextStyle(
                      color: isSelected ? Colors.white : AppColors.textMuted,
                      fontSize: 13.5,
                      fontWeight: isSelected
                          ? FontWeight.bold
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildPeopleTagRow() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border, width: 1.2),
      ),
      child: Row(
        children: [
          // Overlapping Avatars
          _buildOverlappingAvatars(),

          const SizedBox(width: 12),

          // Tagged Names Summary
          Expanded(
            child: Text(
              _taggedPeople.isNotEmpty
                  ? _taggedPeople.join(', ')
                  : 'No people tagged',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: _taggedPeople.isNotEmpty
                    ? AppColors.titleNavy
                    : AppColors.textMuted,
              ),
            ),
          ),

          // "+ Tag" Blue Pill Button
          ElevatedButton(
            onPressed: _openPeopleTagDialog,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: const Text(
              '+ Tag',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverlappingAvatars() {
    if (_taggedPeople.isEmpty) {
      return Container(
        width: 36,
        height: 36,
        decoration: const BoxDecoration(
          color: AppColors.surfaceBlue,
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.person_outline,
          size: 20,
          color: AppColors.primary,
        ),
      );
    }

    final avatarColors = [
      const Color(0xFF6EE7B7),
      const Color(0xFFFDE68A),
      const Color(0xFF93C5FD),
    ];

    return SizedBox(
      width: 24.0 + (_taggedPeople.length.clamp(1, 3) * 16.0),
      height: 36,
      child: Stack(
        children: _taggedPeople.take(3).toList().asMap().entries.map((entry) {
          final idx = entry.key;
          final name = entry.value;
          final color = avatarColors[idx % avatarColors.length];

          return Positioned(
            left: idx * 16.0,
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: Center(
                child: Text(
                  name.isNotEmpty ? name[0].toUpperCase() : '?',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.navyDeep,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
