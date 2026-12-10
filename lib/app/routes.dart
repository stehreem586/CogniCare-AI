import 'package:flutter/material.dart';
import '../core/constants/role_constants.dart';
import '../core/widgets/role_guard.dart';
import '../features/adaptive_therapy/assessment_module.dart';
import '../features/adaptive_therapy/data/models/therapy_models.dart';
import '../features/adaptive_therapy/presentation/screens/assessment_reports_screen.dart';
import '../features/adaptive_therapy/presentation/screens/caregiver_therapy_dashboard_screen.dart';
import '../features/adaptive_therapy/presentation/screens/patient_therapy_shell.dart';
import '../features/adaptive_therapy/data/mock_therapy_data.dart';
import '../features/adaptive_therapy/presentation/screens/activity_complete_screen.dart';
import '../features/adaptive_therapy/presentation/screens/activity_detail_screen.dart';
import '../features/adaptive_therapy/presentation/screens/assessment_session_screen.dart';
import '../features/adaptive_therapy/presentation/screens/cognitive_game_screen.dart';
import '../features/adaptive_therapy/presentation/screens/daily_routine_screen.dart';
import '../features/adaptive_therapy/presentation/screens/mindfulness_exercise_screen.dart';
import '../features/adaptive_therapy/presentation/screens/memory_exercise_screen.dart';
import '../features/adaptive_therapy/presentation/screens/recommendation_types_screen.dart';
import '../features/adaptive_therapy/presentation/screens/relaxation_exercise_screen.dart';
import '../features/adaptive_therapy/presentation/screens/wellness_tips_screen.dart';
import '../features/authentication/presentation/screens/forgot_password_screen.dart';
import '../features/authentication/presentation/screens/login_screen.dart';
import '../features/authentication/presentation/screens/signup_screen.dart';
import '../features/authentication/presentation/screens/splash_screen.dart';
import '../features/caregiver/presentation/screens/caregiver_dashboard.dart';
import '../features/caregiver/presentation/screens/link_requests_screen.dart';
import '../features/caregiver/presentation/screens/linked_patient_screen.dart';
import '../features/emotion_analysis/presentation/screens/emotion_check_in_screen.dart';
import '../features/emotion_analysis/presentation/screens/emotion_history_screen.dart';
import '../features/life_story/presentation/screens/life_story_hub_screen.dart';
import '../features/life_story/presentation/screens/life_timeline_screen.dart';
import '../features/life_story/presentation/screens/memory_library_screen.dart';
import '../features/life_story/presentation/screens/new_memory_screen.dart';
import '../features/life_story/presentation/screens/recall_progress_screen.dart';
import '../features/life_story/presentation/screens/recall_prompts_screen.dart';
import '../features/life_story/presentation/screens/recall_session_screen.dart';
import '../features/life_story/presentation/screens/relationship_map_screen.dart';
import '../features/patient/presentation/screens/patient_dashboard.dart';
import '../features/profile/presentation/screens/caregiver_profile_screen.dart';
import '../features/profile/presentation/screens/edit_patient_profile_screen.dart';
import '../features/profile/presentation/screens/emergency_contacts_screen.dart';
import '../features/profile/presentation/screens/health_profile_screen.dart';
import '../features/profile/presentation/screens/patient_profile_screen.dart';
import 'not_found_screen.dart';
import 'route_args.dart';

/// Every route of the app, in one place.
///
/// * URLs carry what a page needs to survive a browser reload: the patient
///   (`?patient=<uid>`), the sign-up role (`?role=`) or the check-up tab
///   (`?tab=`). Typed [route_args] objects carry the rest.
/// * Every private route goes through [RoleGuard] (auth + role, and for
///   patient pages: own data, or a patient the caregiver is linked to).
/// * Unknown URLs show [NotFoundScreen].
/// * Navigate with `AppNavigator` (see app_navigator.dart).
class AppRoutes {
  AppRoutes._();

  // ---- Public -------------------------------------------------------------
  static const String splash = '/';
  static const String login = '/login';
  static const String signup = '/signup';
  static const String forgotPassword = '/forgot-password';

  // ---- Homes (exactly one per role) -----------------------------------------
  static const String patientHome = '/patient-home';
  static const String caregiverHome = '/caregiver-home';

  /// Older names for the two homes, kept so existing code and tests work.
  static const String adaptiveTherapy = patientHome;
  static const String caregiverDashboard = caregiverHome;

  // ---- Profile -------------------------------------------------------------
  static const String patientProfile = '/patient-profile';
  static const String caregiverProfile = '/caregiver-profile';
  static const String editPatientProfile = '/edit-profile';
  static const String healthProfile = '/health-profile';
  static const String emergencyContacts = '/emergency-contacts';

  // ---- Caregiving (Module 1) -------------------------------------------------
  static const String linkedPatient = '/patient';
  static const String linkRequests = '/link-requests';

  // ---- Emotions (Module 2) ---------------------------------------------------
  static const String emotionCheckIn = '/emotion-check-in';
  static const String emotionHistory = '/emotion-history';

  // ---- Adaptive therapy (Module 3) -------------------------------------------
  static const String assessment = '/assessment';
  static const String assessmentReports = '/assessment-reports';
  static const String therapyPlan = '/therapy-plan';
  static const String therapy = TherapyRouteNames.shell;
  static const String therapyTypes = TherapyRouteNames.types;
  static const String therapyActivity = TherapyRouteNames.activityDetail;
  static const String therapyRelaxation = TherapyRouteNames.relaxation;
  static const String therapyCognitiveGame = TherapyRouteNames.cognitiveGame;
  static const String therapyMemoryExercise = TherapyRouteNames.memoryExercise;
  static const String therapyWellness = TherapyRouteNames.wellness;
  static const String therapyComplete = TherapyRouteNames.activityComplete;
  static const String therapyMindfulness = TherapyRouteNames.mindfulness;
  static const String therapyRoutine = TherapyRouteNames.routine;
  static const String assessmentSession = '/assessment/session';
  static const String assessmentResults = '/assessment/results';

  // ---- Life story (Module 4) -------------------------------------------------
  static const String lifeStoryHub = '/life-story';
  static const String memoryLibrary = '/life-story/library';
  static const String lifeTimeline = '/life-story/timeline';
  static const String relationshipMap = '/life-story/relationships';
  static const String recallPrompts = '/life-story/recall';
  static const String recallSession = '/life-story/recall-session';
  static const String recallProgress = '/life-story/progress';
  static const String newMemory = '/life-story/memory';

  /// Paths from earlier versions of the app (bookmarks, open tabs).
  static const Map<String, String> _legacy = {
    '/adaptive-therapy': patientHome,
    '/caregiver-dashboard': caregiverHome,
    '/linked-patient': linkedPatient,
    '/edit-patient-profile': editPatientProfile,
    '/life-story-hub': lifeStoryHub,
    '/new-memory': newMemory,
    '/memory-library': memoryLibrary,
    '/life-timeline': lifeTimeline,
    '/relationship-map': relationshipMap,
    '/recall-prompts': recallPrompts,
  };

  static String homeFor(String? role) =>
      role == RoleConstants.caregiver ? caregiverHome : patientHome;

  /// Builds a route name with its query, e.g. `/life-story?patient=abc`.
  static String withQuery(String path, Map<String, String> query) =>
      query.isEmpty
      ? path
      : Uri(path: path, queryParameters: query).toString();

  /// The page for a route, or null for an unknown route.
  static Widget? pageFor(RouteSettings settings) {
    final uri = Uri.tryParse(settings.name ?? splash) ?? Uri(path: splash);
    final path = _legacy[uri.path] ?? (uri.path.isEmpty ? splash : uri.path);
    final q = uri.queryParameters;
    final args = settings.arguments;

    // Patient id: typed args win, then the URL (after a reload), then the
    // older `{'patientId': ...}` map form.
    String? patientId;
    PatientArgs? patientArgs;
    if (args is PatientArgs) {
      patientArgs = args;
      patientId = args.patientId;
    } else {
      patientId = q['patient'];
      if (patientId == null && args is Map) {
        patientId = args['patientId'] as String?;
      }
    }

    Widget scoped(
      Widget Function(GuardedPage page) build, {
      String? role,
      bool patientRequired = true,
    }) => RoleGuard(
      key: ValueKey('$path|$patientId'),
      allowedRole: role,
      patientScoped: true,
      patientId: patientId,
      patientRequired: patientRequired,
      builder: (_, page) => build(page),
    );

    switch (path) {
      case splash:
        return const SplashScreen();
      case login:
        return const LoginScreen();
      case signup:
        UserRole? role;
        if (args is SignupArgs) {
          role = args.role;
        } else if (args is UserRole) {
          role = args;
        } else if (args is String) {
          role = UserRole.fromString(args);
        } else if (q['role'] != null) {
          role = UserRole.fromString(q['role']);
        }
        return SignupScreen(initialRole: role);
      case forgotPassword:
        return const ForgotPasswordScreen();

      case patientHome:
        return const RoleGuard(
          allowedRole: RoleConstants.patient,
          child: PatientDashboard(),
        );
      case caregiverHome:
        return const RoleGuard(
          allowedRole: RoleConstants.caregiver,
          child: CaregiverDashboard(),
        );

      case patientProfile:
        return const RoleGuard(
          allowedRole: RoleConstants.patient,
          child: PatientProfileScreen(),
        );
      case caregiverProfile:
        return const RoleGuard(
          allowedRole: RoleConstants.caregiver,
          child: CaregiverProfileScreen(),
        );
      case editPatientProfile:
        // Own profile, or a linked patient's profile for a caregiver.
        return scoped(
          (page) => EditPatientProfileScreen(
            profile: page.patient ?? patientArgs?.profile,
          ),
          patientRequired: false,
        );
      case healthProfile:
        return scoped((page) => HealthProfileScreen(patientId: page.patientId));
      case emergencyContacts:
        return scoped(
          (page) => EmergencyContactsScreen(patientId: page.patientId),
        );

      case linkedPatient:
        return scoped(
          (page) => LinkedPatientScreen(patientProfile: page.patient),
          role: RoleConstants.caregiver,
        );
      case linkRequests:
        return const RoleGuard(
          allowedRole: RoleConstants.patient,
          child: LinkRequestsScreen(),
        );

      case emotionCheckIn:
        return scoped(
          (page) => EmotionCheckInScreen(
            patientId: page.patientId!,
            patientName: page.patientName,
          ),
          role: RoleConstants.patient,
        );
      case emotionHistory:
        return scoped(
          (page) => EmotionHistoryScreen(
            patientId: page.patientId!,
            patientName: page.patientName,
          ),
        );

      case assessment:
        var tab = TherapyModuleTab.home;
        if (args is AssessmentArgs) {
          tab = args.tab;
        } else if (args is TherapyModuleTab) {
          tab = args;
        } else {
          tab = TherapyModuleTab.values.firstWhere(
            (t) => t.name == q['tab'],
            orElse: () => TherapyModuleTab.home,
          );
        }
        return RoleGuard(
          allowedRole: RoleConstants.patient,
          child: AssessmentModule(initialTab: tab),
        );
      case therapy:
        return const RoleGuard(
          allowedRole: RoleConstants.patient,
          child: PatientTherapyShell(),
        );
      case therapyTypes:
        return _patientOnly(
          (context) => RecommendationTypesScreen(
            onSelect: (item) => Navigator.of(
              context,
            ).pushNamed(item.routeName, arguments: item),
          ),
        );
      case therapyActivity:
        // From "All activities" the argument is the list item; its activity
        // id picks the activity (before, every item showed breathing).
        final activity = args is TherapyActivity
            ? args
            : MockTherapyCatalog.byId(
                    args is TherapyTypeItem ? args.activityId : q['id'],
                  ) ??
                  MockTherapyCatalog.breathing;
        return _patientOnly(
          (context) => ActivityDetailScreen(
            activity: activity,
            onStart: () => Navigator.of(
              context,
            ).pushNamed(TherapyRouteNames.runnerFor(activity)),
          ),
        );
      case therapyRelaxation:
        return _patientOnly(
          (context) => RelaxationExerciseScreen(
            onComplete: (result) => Navigator.of(
              context,
            ).pushReplacementNamed(therapyComplete, arguments: result),
          ),
        );
      case therapyMindfulness:
        return _patientOnly(
          (context) => MindfulnessExerciseScreen(
            onComplete: (result) => Navigator.of(
              context,
            ).pushReplacementNamed(therapyComplete, arguments: result),
          ),
        );
      case therapyRoutine:
        return _patientOnly(
          (context) => DailyRoutineScreen(
            onComplete: (result) => Navigator.of(
              context,
            ).pushReplacementNamed(therapyComplete, arguments: result),
          ),
        );
      case therapyCognitiveGame:
        return _patientOnly(
          (context) => AdaptiveCognitiveGameScreen(
            onComplete: (result) => Navigator.of(
              context,
            ).pushReplacementNamed(therapyComplete, arguments: result),
          ),
        );
      case therapyMemoryExercise:
        return _patientOnly(
          (context) => MemoryExerciseScreen(
            onComplete: (result) => Navigator.of(
              context,
            ).pushReplacementNamed(therapyComplete, arguments: result),
          ),
        );
      case therapyWellness:
        return _patientOnly((_) => const WellnessTipsScreen(showBack: true));
      case therapyComplete:
        return _patientOnly(
          (context) => ActivityCompleteScreen(
            result: args is TherapyActivityResult ? args : null,
            // Next activity opens on top of the therapy page, so Back
            // returns there.
            onStartNext: (next) =>
                Navigator.of(context).pushNamedAndRemoveUntil(
                  next.route,
                  (r) => r.settings.name == therapy || r.isFirst,
                  arguments: next.activity,
                ),
            onViewNext: () => Navigator.of(context).pushNamedAndRemoveUntil(
              therapyTypes,
              (r) => r.settings.name == therapy,
            ),
            onBackHome: () => Navigator.of(context).pushNamedAndRemoveUntil(
              therapy,
              (r) => r.settings.name == patientHome,
            ),
          ),
        );
      case assessmentSession:
        // After a reload the chosen activities are gone; the session picks a
        // fresh set itself.
        final session = args is AssessmentSessionArgs ? args : null;
        return _patientOnly(
          (_) => AssessmentSessionScreen(
            activities: session?.activities,
            previousCombinations: session?.previousCombinations ?? const [],
          ),
        );
      case assessmentResults:
        // A finished check-up. After a reload the report is gone, so show
        // the reports list instead.
        if (args is AssessmentSessionReport) {
          return _patientOnly(
            (context) => AssessmentResultsScreen(
              report: args,
              onDone: () => Navigator.of(context).maybePop(),
            ),
          );
        }
        return const RoleGuard(
          allowedRole: RoleConstants.patient,
          child: AssessmentModule(initialTab: TherapyModuleTab.reports),
        );
      case assessmentReports:
        return scoped(
          (page) => AssessmentReportsScreen(patientId: page.patientId!),
        );
      case therapyPlan:
        return scoped(
          (page) => CaregiverTherapyDashboardScreen(
            patient: page.patient!,
            caregiverName: page.viewer.name,
          ),
          role: RoleConstants.caregiver,
        );

      case lifeStoryHub:
        return scoped(
          (page) => LifeStoryHubScreen(
            patientId: page.patientId,
            patientName: page.patientName,
            readOnly: page.viewerIsPatient,
          ),
        );
      case memoryLibrary:
        return scoped(
          (page) => MemoryLibraryScreen(
            patientId: page.patientId,
            readOnly: page.viewerIsPatient,
          ),
        );
      case lifeTimeline:
        return scoped(
          (page) => LifeTimelineScreen(
            patientId: page.patientId,
            patientName: page.patientName,
            readOnly: page.viewerIsPatient,
          ),
        );
      case relationshipMap:
        return scoped(
          (page) => RelationshipMapScreen(
            patientId: page.patientId,
            patientName: page.patientName,
            readOnly: page.viewerIsPatient,
          ),
        );
      case recallPrompts:
        return scoped(
          (page) => RecallPromptsScreen(
            patientId: page.patientId,
            readOnly: page.viewerIsPatient,
          ),
        );
      case recallSession:
        return scoped((page) => RecallSessionScreen(patientId: page.patientId!));
      case recallProgress:
        return scoped(
          (page) => RecallProgressScreen(
            patientId: page.patientId!,
            patientName: page.patientName,
          ),
        );
      case newMemory:
        // Only caregivers manage memories (matches the Firestore rules).
        final edit = args is MemoryEditArgs ? args : null;
        return scoped(
          (page) => NewMemoryScreen(
            patientId: page.patientId,
            existingMemory: edit?.memory,
            initialEra: edit?.era,
          ),
          role: RoleConstants.caregiver,
        );
    }
    return null;
  }

  static Widget _patientOnly(WidgetBuilder builder) => RoleGuard(
    allowedRole: RoleConstants.patient,
    builder: (context, _) => builder(context),
  );

  /// `MaterialApp.onGenerateRoute`.
  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final page = pageFor(settings);
    if (page == null) return onUnknownRoute(settings);
    return MaterialPageRoute<dynamic>(settings: settings, builder: (_) => page);
  }

  /// `MaterialApp.onUnknownRoute`.
  static Route<dynamic> onUnknownRoute(RouteSettings settings) =>
      MaterialPageRoute<dynamic>(
        settings: settings,
        builder: (_) => NotFoundScreen(path: settings.name),
      );

  /// A deep link or browser reload opens only that page (not every prefix of
  /// its path), so `/life-story/library` does not stack the splash screen
  /// underneath. Back from it falls back to the user's home.
  static List<Route<dynamic>> onGenerateInitialRoutes(String name) => [
    onGenerateRoute(RouteSettings(name: name)),
  ];

  /// Same pages as a plain `routes:` table, for tests that build a
  /// MaterialApp with `routes: AppRoutes.routes`.
  static Map<String, WidgetBuilder> get routes => {
    for (final path in const [
      splash, login, signup, forgotPassword, patientHome, caregiverHome,
      patientProfile, caregiverProfile, editPatientProfile, healthProfile,
      emergencyContacts, linkedPatient, linkRequests, emotionCheckIn,
      emotionHistory, assessment, assessmentReports, therapyPlan, therapy,
      therapyTypes, therapyActivity, therapyRelaxation, therapyCognitiveGame,
      therapyMemoryExercise, therapyWellness, therapyComplete,
      therapyMindfulness, therapyRoutine, assessmentSession, assessmentResults,
      lifeStoryHub, memoryLibrary, lifeTimeline, relationshipMap,
      recallPrompts, recallSession, recallProgress, newMemory,
    ])
      path: (context) =>
          pageFor(ModalRoute.of(context)?.settings ?? RouteSettings(name: path)) ??
          NotFoundScreen(path: path),
  };
}
