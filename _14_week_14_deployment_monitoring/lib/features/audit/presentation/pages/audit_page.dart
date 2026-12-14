import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../widgets/audit_widgets.dart';

/// Displays Week 14 Beta Deployment, Crashlytics & Analytics monitoring panel.
class AuditPage extends ConsumerWidget {
  const AuditPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = ref.watch(
      themeModeProvider.select((m) => m == ThemeMode.dark),
    );

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E293B),
        foregroundColor: Colors.white,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Deployment & Monitoring',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            Text(
              'Minggu 14: Rilis Beta, Crash Reporting & Analytics',
              style: TextStyle(fontSize: 12, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            ),
            tooltip: 'Ubah Tema',
            onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const MidReviewSummaryBanner(),
          const SizedBox(height: 16),
          Text(
            '1. Kandidat Rilis Beta & Versi',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 8),
          const BuildMetadataCard(),
          const SizedBox(height: 20),
          Text(
            '2. Verifikasi Telemetri (Crash & Analytics)',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 8),
          const TelemetryConsoleCard(),
          const SizedBox(height: 20),
          Text(
            '3. Alur Triage & Kebijakan Rollback',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 8),
          const PeerReviewFindingsCard(),
          const SizedBox(height: 12),
          const SterilityStatusList(),
        ],
      ),
    );
  }
}
