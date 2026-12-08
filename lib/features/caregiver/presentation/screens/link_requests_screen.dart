import 'package:flutter/material.dart';
import '../../../../core/widgets/app_ui_kit.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/utils/snackbar_utils.dart';
import '../../../../core/widgets/app_error_widget.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../services/auth_state_service.dart';
import '../../data/models/caregiver_patient_link.dart';
import '../../data/models/link_request.dart';
import '../../data/repositories/caregiver_repository_impl.dart';
import '../../domain/repositories/caregiver_repository.dart';

/// Patient-side screen: approve or decline caregiver requests, and remove
/// caregivers that already have access. Nothing is shared with a caregiver
/// until the patient approves here.
class LinkRequestsScreen extends StatefulWidget {
  final CaregiverRepository? repository;

  const LinkRequestsScreen({super.key, this.repository});

  @override
  State<LinkRequestsScreen> createState() => _LinkRequestsScreenState();
}

class _LinkRequestsScreenState extends State<LinkRequestsScreen> {
  late final CaregiverRepository _repository;
  String _patientId = '';
  final Set<String> _busyIds = {};

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? CaregiverRepositoryImpl();
    _patientId = AuthStateService.instance.currentFirebaseUser?.uid ?? '';
  }

  Future<void> _run(String id, Future<void> Function() action, String ok) async {
    if (_busyIds.contains(id)) return;
    setState(() => _busyIds.add(id));
    try {
      await action();
      if (mounted) SnackbarUtils.showSuccess(context, ok);
    } catch (e) {
      if (mounted) {
        SnackbarUtils.showError(
          context,
          AppException.fromFirebaseException(e).message,
        );
      }
    } finally {
      if (mounted) setState(() => _busyIds.remove(id));
    }
  }

  Future<void> _confirmRemove(CaregiverPatientLink link) async {
    final name = link.caregiverName.isNotEmpty ? link.caregiverName : 'this caregiver';
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove caregiver'),
        content: Text(
          '$name will no longer be able to see or edit your information.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await _run(
        link.id,
        () => _repository.removeLink(linkId: link.id),
        'Caregiver removed.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('Caregiver Access')),
      body: AppBackdrop(child: _patientId.isEmpty
          ? const AppErrorWidget(message: 'Please sign in again.')
          : StreamBuilder<List<LinkRequest>>(
              stream: _repository.streamPendingRequests(patientId: _patientId),
              builder: (context, requestSnap) {
                return StreamBuilder<List<CaregiverPatientLink>>(
                  stream: _repository.streamLinkedCaregivers(
                    patientId: _patientId,
                  ),
                  builder: (context, linkSnap) {
                    if (requestSnap.hasError || linkSnap.hasError) {
                      return AppErrorWidget(
                        message: (requestSnap.error ?? linkSnap.error).toString(),
                        onRetry: () => setState(() {}),
                      );
                    }
                    if (!requestSnap.hasData || !linkSnap.hasData) {
                      return const AppLoader(message: 'Loading...');
                    }
                    final requests = requestSnap.data!;
                    final links = linkSnap.data!;
                    return ListView(
                      padding: const EdgeInsets.all(24),
                      children: [
                        const Text(
                          'Pending requests',
                          style: TextStyle(
                            color: AppColors.titleNavy,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'A caregiver can only see your information after you approve.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 12),
                        if (requests.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Text('No pending requests.'),
                          ),
                        for (final r in requests) _requestCard(r),
                        const SizedBox(height: 24),
                        const Text(
                          'Caregivers with access',
                          style: TextStyle(
                            color: AppColors.titleNavy,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (links.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Text('No caregivers are linked yet.'),
                          ),
                        for (final l in links) _linkCard(l),
                      ],
                    );
                  },
                );
              },
            )),
    );
  }

  Widget _requestCard(LinkRequest r) {
    final busy = _busyIds.contains(r.id);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              r.caregiverName.isNotEmpty ? r.caregiverName : 'Caregiver',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            if (r.caregiverEmail.isNotEmpty) Text(r.caregiverEmail),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: busy
                        ? null
                        : () => _run(
                              r.id,
                              () => _repository.declineRequest(requestId: r.id),
                              'Request declined.',
                            ),
                    child: const Text('Decline'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: busy
                        ? null
                        : () => _run(
                              r.id,
                              () => _repository.approveRequest(request: r),
                              'Caregiver approved.',
                            ),
                    child: busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Approve'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _linkCard(CaregiverPatientLink l) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: const Icon(Icons.verified_user_outlined, color: AppColors.primary),
        title: Text(l.caregiverName.isNotEmpty ? l.caregiverName : 'Caregiver'),
        subtitle: l.caregiverEmail.isNotEmpty ? Text(l.caregiverEmail) : null,
        trailing: IconButton(
          icon: const Icon(Icons.person_remove_outlined, color: Colors.red),
          tooltip: 'Remove caregiver',
          onPressed: _busyIds.contains(l.id) ? null : () => _confirmRemove(l),
        ),
      ),
    );
  }
}
