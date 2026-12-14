import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../notes/presentation/providers/notes_providers.dart';

/// Displays Week 12 QA strategy summary banner.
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
              Icons.verified_outlined,
              color: theme.colorScheme.primary,
              size: 28,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Jaminan Kualitas Terstruktur: Uji perilaku berbasis Arrange-Act-Assert dengan Fake Repository, SQLite in-memory, Widget Key, Integration Test E2E, dan analisis LCOV coverage.',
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

/// Lists the 4 test tiers implemented in Week 12.
class PeerReviewFindingsCard extends StatelessWidget {
  const PeerReviewFindingsCard({super.key});

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Column(
        children: [
          _AuditTile(
            tag: 'Unit & Edge',
            title: 'Validasi batas karakter, spasi, kuota AI & redaksi PII',
            detail: 'Menguji kasus sukses, input kosong, batas 100/101 karakter, dan pembungkus Failure.',
          ),
          Divider(height: 1),
          _AuditTile(
            tag: 'Fake & SQLite',
            title: 'Fake Repository + SQLite in-memory + ProviderContainer',
            detail: 'Memastikan error tidak berubah diam-diam menjadi list kosong tanpa butuh internet.',
          ),
          Divider(height: 1),
          _AuditTile(
            tag: 'Widget & Regresi',
            title: 'Uji interaksi Key, form error, retry & regresi bug',
            detail: 'Memverifikasi empty/loading/error/data state serta tombol Reset Pencarian.',
          ),
          Divider(height: 1),
          _AuditTile(
            tag: 'Integrasi E2E',
            title:
                'Alur lengkap tambah -> cari -> hapus -> tab pengumuman & AI',
            detail: 'Didefinisikan di integration_test/app_test.dart dengan IntegrationTestWidgetsFlutterBinding.',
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

/// Lists sterility and quality gate status for Week 12.
class SterilityStatusList extends StatelessWidget {
  const SterilityStatusList({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        _StatusCard(
          title: 'Presentation steril dari HTTP & SQL mentah',
          detail: 'Semua dependensi diinjeksi lewat Riverpod untuk fake test',
          badge: '0 Pelanggaran',
        ),
        SizedBox(height: 8),
        _StatusCard(
          title: 'Domain bebas package Flutter / Dio / SQLite',
          detail: 'Pure Dart: dapat diuji di bawah milidetik tanpa emulator',
          badge: '0 Pelanggaran',
        ),
        SizedBox(height: 8),
        _StatusCard(
          title: 'Unit, Widget, Regresi, Integrasi & LCOV Coverage',
          detail: 'flutter analyze + flutter test --coverage',
          badge: 'Lolos QA Gate',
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
