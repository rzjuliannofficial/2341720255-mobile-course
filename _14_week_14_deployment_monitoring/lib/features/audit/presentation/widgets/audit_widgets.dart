import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_build_config.dart';
import '../../../../core/monitoring/monitoring_providers.dart';
import '../../../notes/presentation/providers/notes_providers.dart';

/// Displays Week 14 beta deployment and monitoring summary banner.
class MidReviewSummaryBanner extends StatelessWidget {
  const MidReviewSummaryBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF1E293B) : const Color(0xFFEEF2FF);
    final border = isDark ? const Color(0xFF475569) : const Color(0xFFC7D2FE);

    return Card(
      color: bg,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(
              Icons.monitor_heart_outlined,
              color: theme.colorScheme.primary,
              size: 28,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Rilis Beta & Observabilitas: FlutterError.onError dan PlatformDispatcher.onError terpasang sebelum runApp. Semua log crash dan event Analytics disaring dari PII sebelum direkam.',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 12.5,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Displays active beta candidate version, track, and crash-free indicator.
class BuildMetadataCard extends ConsumerWidget {
  const BuildMetadataCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appBuildConfigProvider);
    final monitoring = ref.watch(monitoringProvider);

    return Card(
      key: const Key('release-metadata-card'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            _MetricRow(
              label: 'Kandidat Rilis (AAB)',
              value: config.version.fullVersion,
            ),
            const Divider(height: 12),
            _MetricRow(label: 'Tag Rilis Git', value: config.version.gitTag),
            const Divider(height: 12),
            const _MetricRow(
              label: 'Track Distribusi',
              value: 'Internal Testing',
            ),
            const Divider(height: 12),
            _MetricRow(
              label: 'Crash-Free Sessions',
              value: '${monitoring.crashFreeSessionRate.toStringAsFixed(1)}%',
            ),
            const Divider(height: 12),
            _MetricRow(
              label: 'Event / Non-Fatal Tercatat',
              value:
                  '${monitoring.analyticsEvents.length} event / ${monitoring.nonFatalCount} non-fatal',
            ),
          ],
        ),
      ),
    );
  }
}

/// Interactive console to trigger non-sensitive Analytics and non-fatal error.
class TelemetryConsoleCard extends ConsumerWidget {
  const TelemetryConsoleCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final monitoring = ref.watch(monitoringProvider);
    final theme = Theme.of(context);

    return Card(
      key: const Key('telemetry-console-card'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  key: const Key('log-beta-event-btn'),
                  onPressed: () => ref
                      .read(monitoringProvider.notifier)
                      .logBetaFeedbackEvent(screenName: 'monitoring'),
                  icon: const Icon(Icons.analytics_outlined, size: 18),
                  label: const Text('Kirim Event Beta'),
                ),
                OutlinedButton.icon(
                  key: const Key('trigger-non-fatal-btn'),
                  onPressed: () => ref
                      .read(monitoringProvider.notifier)
                      .triggerNonFatalTestError(),
                  icon: const Icon(Icons.bug_report_outlined, size: 18),
                  label: const Text('Uji Non-Fatal Error'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (monitoring.analyticsEvents.isEmpty &&
                monitoring.crashReports.isEmpty)
              Text(
                'Belum ada event atau laporan crash pada sesi ini. Tekan tombol di atas untuk verifikasi telemetri.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            for (final ev in monitoring.analyticsEvents.take(2))
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '[Analytics] ${ev.name} ${ev.parameters}',
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                ),
              ),
            for (final cr in monitoring.crashReports.take(2))
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '[${cr.fatal ? "FATAL" : "NON-FATAL"}] ${cr.id}: ${cr.message}',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Lists release management and triage steps for Week 14.
class PeerReviewFindingsCard extends StatelessWidget {
  const PeerReviewFindingsCard({super.key});

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Column(
        children: [
          _AuditTile(
            tag: 'Kandidat Rilis',
            title: 'Naikkan build number (+14) dan bangun AAB release',
            detail: 'Kaitkan artefak AAB dengan commit terverifikasi dan catatan rilis internal.',
          ),
          Divider(height: 1),
          _AuditTile(
            tag: 'Crashlytics',
            title: 'FlutterError.onError + PlatformDispatcher.onError',
            detail: 'Menangkap error sinkron dan asinkron lengkap dengan versi aplikasi dan stack trace tersamar.',
          ),
          Divider(height: 1),
          _AuditTile(
            tag: 'Analytics',
            title: 'Event non-sensitif beta_feedback_sent',
            detail: 'Hanya mencatat screen_name, app_version, dan release_track tanpa PII atau isi formulir.',
          ),
          Divider(height: 1),
          _AuditTile(
            tag: 'Triage & Rollback',
            title: 'Tahan promosi jika alur utama terdampak crash',
            detail: 'Reproduksi bug dengan stack trace sebelum menyimpulkan akar masalah atau merilis patch.',
          ),
        ],
      ),
    );
  }
}

class _AuditTile extends StatelessWidget {
  const _AuditTile({
    required this.tag,
    required this.title,
    required this.detail,
  });

  final String tag;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      leading: CircleAvatar(
        radius: 16,
        backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.12),
        child: Icon(Icons.check, size: 18, color: theme.colorScheme.primary),
      ),
      title: Text(
        '[$tag] $title',
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          detail,
          style: TextStyle(
            fontSize: 12,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

/// Shows live runtime counters from [perfMetricsProvider].
class LivePerfMetricsCard extends ConsumerWidget {
  const LivePerfMetricsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metrics = ref.watch(perfMetricsProvider);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            _MetricRow(
              label: 'Rebuild NotesPage',
              value: '${metrics.notePageRebuilds}x',
            ),
            const Divider(height: 12),
            _MetricRow(
              label: 'Catatan Dimuat (Paginasi)',
              value: '${metrics.loadedNotesCount} item',
            ),
            const Divider(height: 12),
            _MetricRow(
              label: 'SWR Cache Hit / Refresh',
              value: '${metrics.swrCacheHits} / ${metrics.swrNetworkRefreshes}',
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            color: theme.colorScheme.primary,
          ),
        ),
      ],
    );
  }
}

/// Lists privacy and monitoring hygiene status for Week 14.
class SterilityStatusList extends StatelessWidget {
  const SterilityStatusList({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        _StatusCard(
          title: 'TelemetrySanitizer menyamarkan token, email, HP & NIK',
          detail: 'Diterapkan otomatis sebelum pencatatan crash & analytics',
          badge: 'Aktif',
        ),
        SizedBox(height: 8),
        _StatusCard(
          title: 'Laporan rilis terdokumentasi di docs/release-report.md',
          detail:
              'Mencakup versi, temuan, keputusan go/no-go, & log AI tersamar',
          badge: 'Lengkap',
        ),
      ],
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.title,
    required this.detail,
    required this.badge,
  });

  final String title;
  final String detail;
  final String badge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final badgeBg = isDark ? const Color(0xFF064E3B) : const Color(0xFFD1FAE5);
    final badgeFg = isDark ? const Color(0xFFA7F3D0) : const Color(0xFF065F46);

    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: badgeBg,
          child: Icon(Icons.verified, color: badgeFg, size: 20),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        subtitle: Text(
          detail,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 10.5,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: badgeBg,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            badge,
            style: TextStyle(
              color: badgeFg,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}
