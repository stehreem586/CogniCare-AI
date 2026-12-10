import '../core/constants/role_constants.dart';
import '../features/adaptive_therapy/data/models/therapy_models.dart';
import '../features/life_story/data/models/memory_model.dart';
import '../features/profile/data/models/user_profile.dart';

/// Typed route arguments. Every value a screen needs to survive a browser
/// reload is also written into the URL query (see [toQuery]); objects that
/// cannot be in a URL (a whole memory, a profile) are optional extras that the
/// screen can reload by id.

/// A screen about one patient. The id is in the URL as `?patient=<uid>`.
class PatientArgs {
  const PatientArgs({required this.patientId, this.patientName, this.profile});

  PatientArgs.fromProfile(UserProfile p)
    : patientId = p.uid,
      patientName = p.name,
      profile = p;

  final String patientId;
  final String? patientName;

  /// Already-loaded profile, when the caller has it (saves a read).
  final UserProfile? profile;

  Map<String, String> toQuery() => {'patient': patientId};
}

/// Add or edit a memory for a patient.
class MemoryEditArgs extends PatientArgs {
  const MemoryEditArgs({required super.patientId, this.memory, this.era});

  /// The memory to edit; null to add a new one.
  final MemoryModel? memory;

  /// Era to preselect for a new memory.
  final String? era;
}

/// Sign-up, optionally with a role preselected (`?role=caregiver`).
class SignupArgs {
  const SignupArgs({this.role});
  final UserRole? role;

  Map<String, String> toQuery() =>
      role == null ? const {} : {'role': role!.name};
}

/// A memory check-up session about to start.
class AssessmentSessionArgs {
  const AssessmentSessionArgs({
    this.activities,
    this.previousCombinations = const [],
  });
  final List<AssessmentActivityDefinition>? activities;
  final List<Set<String>> previousCombinations;
}

/// The patient's memory check-up module, opened on a tab (`?tab=reports`).
class AssessmentArgs {
  const AssessmentArgs({this.tab = TherapyModuleTab.home});
  final TherapyModuleTab tab;

  Map<String, String> toQuery() =>
      tab == TherapyModuleTab.home ? const {} : {'tab': tab.name};
}
