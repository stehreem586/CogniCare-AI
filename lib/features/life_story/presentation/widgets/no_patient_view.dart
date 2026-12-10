import 'package:flutter/material.dart';
import '../../../../core/widgets/app_scaffold.dart';

import '../../../../core/widgets/app_ui_kit.dart';
import '../../data/patient_scope.dart';

/// Shown by a life-story screen opened without a patient (see
/// [PatientScope]): never another patient's data.
class NoPatientView extends StatelessWidget {
  const NoPatientView({super.key, this.title = 'Life story'});

  final String title;

  @override
  Widget build(BuildContext context) => AppScaffold(
    key: const ValueKey('no-patient-view'),
    title: title,
    body: const Center(
      child: AppEmptyState(
        icon: Icons.person_search_rounded,
        title: 'No patient selected',
        message: PatientScope.noPatientMessage,
      ),
    ),
  );
}
