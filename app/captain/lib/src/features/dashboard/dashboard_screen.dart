import 'package:flutter/material.dart';
import '../../core/captain_api.dart';
import '../../core/captain_tabs.dart';
import 'application_submitted_screen.dart';
import '../login/login_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) => const _ApprovalGate();
}

class _ApprovalGate extends StatefulWidget {
  const _ApprovalGate();

  @override
  State<_ApprovalGate> createState() => _ApprovalGateState();
}

class _ApprovalGateState extends State<_ApprovalGate> {
  late Future<Map<String, dynamic>?> _profile = CaptainApi.instance.token == null
      ? Future.value(null)
      : CaptainApi.instance.profile();

  void _refresh() => setState(() {
    _profile = CaptainApi.instance.profile();
  });

  @override
  Widget build(BuildContext context) {
    if (CaptainApi.instance.token == null) {
      return const LoginScreen();
    }
    return FutureBuilder<Map<String, dynamic>?>(
      future: _profile,
      initialData: CaptainApi.instance.lastProfile,
      builder: (context, snapshot) {
        final profile = snapshot.data ?? CaptainApi.instance.lastProfile;
        if (snapshot.connectionState != ConnectionState.done && profile == null) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (snapshot.hasError) {
          if (CaptainApi.instance.token == null) return const LoginScreen();
          if (profile == null) {
            return _ApplicationStatus(
              title: 'Unable to check application status',
              message: 'Check your connection and try again.',
              onRefresh: _refresh,
            );
          }
        }
        final status = (profile?['kyc'] as Map?)?['status'];
        if (status == 'approved') {
          return const CaptainTabs(initialTab: CaptainTab.home);
        }
        if (status == 'submitted') {
          return ApplicationSubmittedScreen(onCheckStatus: _refresh);
        }
        return _ApplicationStatus(
          title: status == 'rejected'
              ? 'Application needs changes'
              : status == 'submitted'
                  ? 'Application successfully submitted'
                  : 'Complete your application',
          message: status == 'rejected'
              ? 'Your documents need another review. Please upload the correct documents and submit again.'
              : status == 'submitted'
                  ? 'Your documents are under review. An admin will review your application within the next 24 hours. If all documents are correct and your application is approved, our team will contact you by email or phone.'
                  : 'Upload all required documents and vehicle details to submit your application for review.',
          onRefresh: _refresh,
          canResubmit: status == 'rejected',
          canComplete: status != 'submitted' && status != 'rejected',
        );
      },
    );
  }
}

class _ApplicationStatus extends StatelessWidget {
  const _ApplicationStatus({
    required this.title,
    required this.message,
    required this.onRefresh,
    this.canResubmit = false,
    this.canComplete = false,
  });

  final String title;
  final String message;
  final VoidCallback onRefresh;
  final bool canResubmit;
  final bool canComplete;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  canResubmit ? Icons.assignment_late_outlined : Icons.task_alt,
                  size: 76,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 20),
                Text(title, textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 12),
                Text(message, textAlign: TextAlign.center),
                const SizedBox(height: 24),
                FilledButton(onPressed: onRefresh, child: const Text('Check status')),
                if (canResubmit || canComplete) ...[
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () => Navigator.of(context).pushNamed('/kyc'),
                    child: Text(canResubmit ? 'Resubmit documents' : 'Upload documents'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
