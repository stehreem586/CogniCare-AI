import 'package:flutter/material.dart';
import '../../core/widgets/app_ui_kit.dart';

import '../../app/route_args.dart';
import '../../app/routes.dart';
import 'data/repositories/adaptive_therapy_repository.dart';
import 'data/models/therapy_models.dart';
import 'presentation/screens/assessment_home_screen.dart';
import 'presentation/screens/assessment_reports_screen.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_tokens.dart';
import '../../core/widgets/app_scaffold.dart';
import 'services/assessment_service.dart';

class AssessmentModule extends StatefulWidget {
  const AssessmentModule({super.key, this.initialTab = TherapyModuleTab.home});

  final TherapyModuleTab initialTab;

  @override
  State<AssessmentModule> createState() => _AssessmentModuleState();
}

class _AssessmentModuleState extends State<AssessmentModule> {
  late Future<_AssessmentLoad> _load;

  @override
  void initState() {
    super.initState();
    _load = _loadAssessmentData();
  }

  Future<_AssessmentLoad> _loadAssessmentData() async {
    final patientId = AdaptiveTherapyRepository.requireAuthenticatedPatientId();
    final combinations =
        await AdaptiveTherapyRepository.fetchCompletedActivityCombinations(
          patientId: patientId,
        );
    final reports = await AdaptiveTherapyRepository.fetchAssessmentReports(
      patientId: patientId,
    );
    final selected = AssessmentService.selectActivities(
      previousCombinations: combinations,
    );
    return _AssessmentLoad(
      patientId: patientId,
      previousCombinations: combinations,
      reports: reports,
      selectedActivities: selected,
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<_AssessmentLoad>(
    future: _load,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting)
        return const _ModuleState(
          child: Center(child: CircularProgressIndicator()),
        );
      if (snapshot.hasError || !snapshot.hasData) {
        return _ModuleState(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Please sign in to use cognitive assessments.\n\n${snapshot.error ?? ''}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.titleNavy, fontSize: 21),
              ),
            ),
          ),
        );
      }
      return _AssessmentShell(
        load: snapshot.data!,
        initialTab: widget.initialTab,
      );
    },
  );
}

class _AssessmentShell extends StatefulWidget {
  const _AssessmentShell({required this.load, required this.initialTab});
  final _AssessmentLoad load;
  final TherapyModuleTab initialTab;

  @override
  State<_AssessmentShell> createState() => _AssessmentShellState();
}

class _AssessmentShellState extends State<_AssessmentShell> {
  late TherapyModuleTab _tab = widget.initialTab == TherapyModuleTab.reports
      ? TherapyModuleTab.reports
      : TherapyModuleTab.home;
  late List<AssessmentActivityDefinition> _selectedActivities =
      widget.load.selectedActivities;
  late List<AssessmentSessionReport> _reports = widget.load.reports;
  late List<Set<String>> _previousCombinations = [
    ...widget.load.previousCombinations,
  ];

  Future<void> _startAssessment() async {
    // The session screen saves its own results and then replaces itself with
    // the results page, handing the report back here.
    final report = await Navigator.of(context).pushNamed<Object?>(
      AppRoutes.assessmentSession,
      arguments: AssessmentSessionArgs(
        activities: _selectedActivities,
        previousCombinations: _previousCombinations,
      ),
    );
    if (report is! AssessmentSessionReport || !mounted) return;
    setState(() {
      _reports = [report, ..._reports];
      _previousCombinations = [
        ..._previousCombinations,
        {for (final activity in report.activityScores) activity.activityId},
      ];
      _selectedActivities = AssessmentService.selectActivities(
        previousCombinations: _previousCombinations,
      );
    });
  }

  void _setTab(TherapyModuleTab tab) => setState(() => _tab = tab);

  @override
  Widget build(BuildContext context) {
    final showReports = _tab == TherapyModuleTab.reports;
    return Scaffold(
      backgroundColor: AppColors.bgGradientTop,
      body: Column(
        children: [
          SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSpacing.maxContentWidth,
                ),
                child: AppPageHeader(title: 'Memory check-up'),
              ),
            ),
          ),
          Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.page,
                AppSpacing.sm,
                AppSpacing.page,
                AppSpacing.xs,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSpacing.maxContentWidth,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: AppPillTabs<TherapyModuleTab>(
                    tabs: const [
                      AppPillTab(
                        TherapyModuleTab.home,
                        'Check-up',
                        icon: Icons.psychology_rounded,
                      ),
                      AppPillTab(
                        TherapyModuleTab.reports,
                        'My progress',
                        icon: Icons.insights_rounded,
                      ),
                    ],
                    selected: showReports
                        ? TherapyModuleTab.reports
                        : TherapyModuleTab.home,
                    onChanged: _setTab,
                  ),
                ),
              ),
          ),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: IndexedStack(
                index: showReports ? 1 : 0,
                children: [
                  AssessmentHomeScreen(
                    reports: _reports,
                    onStart: _startAssessment,
                    onReports: () => _setTab(TherapyModuleTab.reports),
                  ),
                  AssessmentReportsScreen(
                    key: ValueKey(
                      '${widget.load.patientId}-reports-${_reports.length}',
                    ),
                    patientId: widget.load.patientId,
                    embedded: true,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AssessmentLoad {
  const _AssessmentLoad({
    required this.patientId,
    required this.previousCombinations,
    required this.reports,
    required this.selectedActivities,
  });
  final String patientId;
  final List<Set<String>> previousCombinations;
  final List<AssessmentSessionReport> reports;
  final List<AssessmentActivityDefinition> selectedActivities;
}

class _ModuleState extends StatelessWidget {
  const _ModuleState({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: 'Memory check-up',
    body: child,
  );
}

