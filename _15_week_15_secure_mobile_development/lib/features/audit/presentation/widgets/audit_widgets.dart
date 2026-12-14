import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_build_config.dart';
import '../../../../core/security/security_providers.dart';

/// Displays Week 15 Secure Mobile Development summary banner.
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
              Icons.shield_outlined,
              color: theme.colorScheme.primary,
              size: 28,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Keamanan sebagai Properti Sistem: Token dikelola via FlutterSecureStorage, trafik cleartext HTTP ditolak, log sensitif disamarkan/dimatikan pada rilis, serta build mendukung --obfuscate.',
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

/// Interactive card to verify token lifecycle, redaction, and HTTPS enforcement.
class SecurityControlsCard extends ConsumerWidget {
  const SecurityControlsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appBuildConfigProvider);
    final sec = ref.watch(securityAuditProvider);
    final theme = Theme.of(context);

    return Card(
      key: const Key('security-controls-card'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _MetricRow(
              label: 'Versi Hardened',
              value: config.version.fullVersion,
            ),
            const Divider(height: 12),
            _MetricRow(label: 'Status Token', value: sec.maskedTokenStatus),
            const Divider(height: 12),
            _MetricRow(label: 'Kebijakan TLS', value: sec.networkCheckResult),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  key: const Key('save-demo-token-btn'),
                  onPressed: () => ref
                      .read(securityAuditProvider.notifier)
                      .saveDemoSession(),
                  icon: const Icon(Icons.key_outlined, size: 18),
                  label: const Text('Simpan Sesi Aman'),
                ),
                OutlinedButton.icon(
                  key: const Key('revoke-token-btn'),
                  onPressed: () =>
                      ref.read(securityAuditProvider.notifier).revokeSession(),
                  icon: const Icon(Icons.logout, size: 18),
                  label: const Text('Cabut Token (401)'),
                ),
                OutlinedButton.icon(
                  key: const Key('test-cleartext-btn'),
                  onPressed: () => ref
                      .read(securityAuditProvider.notifier)
                      .verifyCleartextRejection(),
                  icon: const Icon(Icons.lock_outline, size: 18),
                  label: const Text('Uji Tolak HTTP'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Log Terakhir: ${sec.lastLogEntry}',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 11,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lists the 4 concrete hardening implementations mapped to OWASP Mobile Top 10.
class PeerReviewFindingsCard extends StatelessWidget {
  const PeerReviewFindingsCard({super.key});

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Column(
        children: [
          _AuditTile(
            tag: 'M1 & M9',
            title: 'SecureTokenStore (FlutterSecureStorage) & Siklus Revoke',
            detail: 'Token disimpan di Keystore/Keychain, memiliki expiry UTC, dan dicabut otomatis pada 401/403/logout.',
          ),
          Divider(height: 1),
          _AuditTile(
            tag: 'M5 & M8',
            title: 'PinnedDioFactory + Android Network Security Config',
            detail: 'Menolak cleartext HTTP, badCertificateCallback selalu false, allowBackup=false, usesCleartextTraffic=false.',
          ),
          Divider(height: 1),
          _AuditTile(
            tag: 'M6 & PDP',
            title: 'SecureLogger & Klasifikasi Data (UU No. 27/2022)',
            detail: 'Memblokir log kelas Terbatas, menyamarkan PII/token, dan mematikan log verbose pada build release.',
          ),
          Divider(height: 1),
          _AuditTile(
            tag: 'M3, M4 & M7',
            title: 'InputSecurityGuard + Obfuscation Build Release',
            detail: 'Menolak control char/oversize/IDOR serta mendukung --obfuscate --split-debug-info=build/symbols.',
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

class _MetricRow extends StatelessWidget {
  const _MetricRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              fontFamily: 'monospace',
              color: theme.colorScheme.primary,
            ),
          ),
        ),
      ],
    );
  }
}

/// Lists documentation deliverables for Week 15 security review.
class SterilityStatusList extends StatelessWidget {
  const SterilityStatusList({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        _StatusCard(
          title: 'Threat Model & Security Review (docs/)',
          detail: 'docs/threat-model.md & docs/security-review.md',
          badge: 'Lengkap',
        ),
        SizedBox(height: 8),
        _StatusCard(
          title: 'Risk Register & Keputusan Risiko Sisa',
          detail: 'docs/risk-register.md + uji negatif & regresi',
          badge: 'Terverifikasi',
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
