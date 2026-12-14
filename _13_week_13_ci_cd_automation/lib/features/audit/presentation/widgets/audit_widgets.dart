import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_build_config.dart';
import '../../../notes/presentation/providers/notes_providers.dart';

/// Displays Week 13 CI/CD automation summary banner.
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
              Icons.build_circle_outlined,
              color: theme.colorScheme.primary,
              size: 28,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Pipeline CI/CD Otomatis: Setiap push dan pull request menjalankan dart format, flutter analyze --fatal-infos, flutter test --coverage, lalu membangun artefak APK dan AAB dengan izin minimum contents: read.',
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

/// Displays active SemVer, git tag, and public `--dart-define` metadata.
class BuildMetadataCard extends ConsumerWidget {
  const BuildMetadataCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appBuildConfigProvider);
    final nextPatch = config.version.nextPatch();

    return Card(
      key: const Key('build-metadata-card'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            _MetricRow(
              label: 'Versi Rilis (SemVer)',
              value: config.version.fullVersion,
            ),
            const Divider(height: 12),
            _MetricRow(label: 'Tag Rilis Git', value: config.version.gitTag),
            const Divider(height: 12),
            _MetricRow(
              label: 'Kandidat Patch Berikutnya',
              value: nextPatch.fullVersion,
            ),
            const Divider(height: 12),
            _MetricRow(label: 'Environment', value: config.environment),
            const Divider(height: 12),
            _MetricRow(
              label: 'Konfigurasi Publik Aman',
              value: config.hasSafePublicConfig ? 'HTTPS Valid' : 'Perlu Cek',
            ),
          ],
        ),
      ),
    );
  }
}

/// Lists the 4 automated GitHub Actions pipeline stages configured in Week 13.
class PeerReviewFindingsCard extends StatelessWidget {
  const PeerReviewFindingsCard({super.key});

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Column(
        children: [
          _AuditTile(
            tag: 'Format & Lint',
            title: 'dart format --set-exit-if-changed & analyze --fatal-infos',
            detail: 'Memblokir merge bila ada ketidakrapian format atau info/warning analisis statis.',
          ),
          Divider(height: 1),
          _AuditTile(
            tag: 'Test & LCOV',
            title: 'flutter test --coverage pada runner ubuntu-latest',
            detail: 'Seluruh unit test, fake repository, dan widget test wajib hijau sebelum build.',
          ),
          Divider(height: 1),
          _AuditTile(
            tag: 'APK & AAB',
            title: 'flutter build apk --release & build appbundle --release',
            detail: 'Artefak diunggah lewat actions/upload-artifact@v4 dengan retensi 7 hari.',
          ),
          Divider(height: 1),
          _AuditTile(
            tag: 'Least Privilege',
            title:
                'permissions: contents: read & concurrency cancel-in-progress',
            detail: 'Menghindari izin tulis berlebih dan membatalkan run lama pada ref yang sama.',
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

/// Lists secret hygiene and CI quality gate status for Week 13.
class SterilityStatusList extends StatelessWidget {
  const SterilityStatusList({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        _StatusCard(
          title: 'Zero hardcoded secrets & keystore di repositori',
          detail: '--dart-define hanya untuk konfigurasi publik, bukan rahasia',
          badge: 'Aman',
        ),
        SizedBox(height: 8),
        _StatusCard(
          title: 'Domain bebas package Flutter / Dio / SQLite',
          detail: 'Pure Dart: uji cepat di runner CI tanpa emulator',
          badge: '0 Pelanggaran',
        ),
        SizedBox(height: 8),
        _StatusCard(
          title: 'Workflow .github/workflows/flutter-ci.yml aktif',
          detail: 'format + analyze --fatal-infos + test --coverage + APK/AAB',
          badge: 'Siap CI',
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
