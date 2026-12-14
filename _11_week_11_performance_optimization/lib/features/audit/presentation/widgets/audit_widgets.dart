import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../notes/presentation/providers/notes_providers.dart';

/// Displays Week 11 performance optimization summary banner.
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
              Icons.speed_outlined,
              color: theme.colorScheme.primary,
              size: 28,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Target Frame Budget: 16,67 ms (60 FPS). Optimasi berfokus pada isolasi rebuild Riverpod select(), pagination SQLite, SWR cache, dan pembuangan controller.',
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

/// Shows real measured runtime telemetry from [perfMetricsProvider] and [imageCache].
class LivePerfMetricsCard extends ConsumerWidget {
  const LivePerfMetricsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metrics = ref.watch(perfMetricsProvider);
    final imageCache = PaintingBinding.instance.imageCache;
    final maxMb = (imageCache.maximumSizeBytes / (1024 * 1024)).toStringAsFixed(
      0,
    );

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
              label: 'Build Item NoteCard',
              value: '${metrics.noteCardBuilds}x',
            ),
            const Divider(height: 12),
            _MetricRow(
              label: 'Catatan Dimuat (Paginasi)',
              value: '${metrics.loadedNotesCount} item',
            ),
            const Divider(height: 12),
            _MetricRow(
              label: 'SWR Cache Hit / Network Refresh',
              value: '${metrics.swrCacheHits} / ${metrics.swrNetworkRefreshes}',
            ),
            const Divider(height: 12),
            _MetricRow(
              label: 'Batas ImageCache Memori',
              value: '${imageCache.currentSizeBytes} B / $maxMb MB',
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

/// Summarizes performance optimizations implemented in Week 11.
class PeerReviewFindingsCard extends StatelessWidget {
  const PeerReviewFindingsCard({super.key});

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Column(
        children: [
          _AuditTile(
            tag: 'CPU / Build',
            title:
                'Riverpod .select(), const widget & RepaintBoundary per kartu',
            detail: 'Mencegah rebuild berulang saat state lain berubah serta mengisolasi layer repaint kartu.',
          ),
          Divider(height: 1),
          _AuditTile(
            tag: 'List & Isolate',
            title: 'Paginasi SQL LIMIT/OFFSET 20 + compute() (>= 200 item)',
            detail: 'Infinite scroll memuat batch bertahap dan pencarian dataset besar keluar dari UI thread.',
          ),
          Divider(height: 1),
          _AuditTile(
            tag: 'Jaringan & Memori',
            title:
                'Stale-While-Revalidate + RetryInterceptor + ImageCache 32 MB',
            detail: 'Data cache tampil instan sementara background fetch menyegarkan SQLite dan controller di-dispose.',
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
        child: Icon(Icons.bolt, size: 18, color: theme.colorScheme.primary),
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

/// Lists sterility and benchmark status for Week 11.
class SterilityStatusList extends StatelessWidget {
  const SterilityStatusList({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        _StatusCard(
          title: 'Presentation steril dari HTTP & SQL mentah',
          detail: 'Isolate & retry dikelola di core/network dan repository',
          badge: '0 Pelanggaran',
        ),
        SizedBox(height: 8),
        _StatusCard(
          title: 'Domain bebas package Flutter / Dio / SQLite',
          detail: 'Pure Dart: logika pagination contract & SearchNotes bersih',
          badge: '0 Pelanggaran',
        ),
        SizedBox(height: 8),
        _StatusCard(
          title: 'Benchmark Rebuild, Pagination, SWR & Leak Check',
          detail: 'Terverifikasi pada performance_benchmark_test.dart',
          badge: 'Lolos Benchmark',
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
