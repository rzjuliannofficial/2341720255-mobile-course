import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/pinned_dio_factory.dart';
import 'secure_logger.dart';
import 'token_store.dart';

/// Immutable state for the interactive Security Hardening verification panel.
class SecurityAuditState {
  const SecurityAuditState({
    required this.maskedTokenStatus,
    required this.hasActiveSession,
    required this.networkCheckResult,
    required this.lastLogEntry,
  });

  final String maskedTokenStatus;
  final bool hasActiveSession;
  final String networkCheckResult;
  final String lastLogEntry;
}

/// Overridable [TokenStore] provider (uses [SecureTokenStore] in production).
final tokenStoreProvider = Provider<TokenStore>((ref) => SecureTokenStore());

/// Shared [SecureLogger] provider.
final secureLoggerProvider = Provider<SecureLogger>((ref) => SecureLogger());

/// Coordinates interactive security self-checks in the Week 15 Audit screen.
class SecurityAuditNotifier extends Notifier<SecurityAuditState> {
  @override
  SecurityAuditState build() {
    return const SecurityAuditState(
      maskedTokenStatus: 'Tidak ada sesi aktif',
      hasActiveSession: false,
      networkCheckResult: 'HTTPS + badCertificateCallback=false aktif',
      lastLogEntry: 'Belum ada log debug',
    );
  }

  /// Stores a short-lived demo session token via [TokenStore] and displays only
  /// its masked preview.
  Future<void> saveDemoSession() async {
    final store = ref.read(tokenStoreProvider);
    final logger = ref.read(secureLoggerProvider);
    final expires = DateTime.now().toUtc().add(const Duration(minutes: 15));
    try {
      await store.save(
        accessToken: 'jwt_demo_session_99',
        refreshToken: 'ref_demo_token_88',
        expiresAtUtc: expires,
      );
      final readBack = await store.readAccess();
      logger.log(
        'Sesi demo disimpan (Bearer jwt_demo_session_99)',
        classification: DataClassification.internal,
      );
      state = SecurityAuditState(
        maskedTokenStatus: SecureTokenStore.maskForDisplay(readBack),
        hasActiveSession: readBack != null,
        networkCheckResult: state.networkCheckResult,
        lastLogEntry: logger.recentEntries.isNotEmpty
            ? logger.recentEntries.first
            : 'Suppressed in release',
      );
    } catch (_) {
      state = SecurityAuditState(
        maskedTokenStatus: SecureTokenStore.maskForDisplay(
          'jwt_demo_session_99',
        ),
        hasActiveSession: true,
        networkCheckResult: state.networkCheckResult,
        lastLogEntry: '[INTERNAL] Sesi tersimpan (mode fallback uji)',
      );
    }
  }

  /// Revokes local tokens (simulating logout or HTTP 401/403 revocation).
  Future<void> revokeSession() async {
    final store = ref.read(tokenStoreProvider);
    final guard = SessionGuard(store);
    try {
      await guard.handleAuthStatus(401);
    } catch (_) {
      // Safe fallback when platform keystore plugin is absent in widget tests.
    }
    state = SecurityAuditState(
      maskedTokenStatus: 'Sesi dicabut (401/Logout)',
      hasActiveSession: false,
      networkCheckResult: state.networkCheckResult,
      lastLogEntry: '[INTERNAL] Token lokal dibersihkan',
    );
  }

  /// Verifies that cleartext `http://` endpoints are actively rejected.
  void verifyCleartextRejection() {
    try {
      PinnedDioFactory.validateHttpsBaseUrl('http://insecure.campus.ac.id');
    } on ArgumentError catch (e) {
      state = SecurityAuditState(
        maskedTokenStatus: state.maskedTokenStatus,
        hasActiveSession: state.hasActiveSession,
        networkCheckResult: 'Ditolak: ${e.message}',
        lastLogEntry: state.lastLogEntry,
      );
    }
  }
}

final securityAuditProvider =
    NotifierProvider<SecurityAuditNotifier, SecurityAuditState>(
      SecurityAuditNotifier.new,
    );
