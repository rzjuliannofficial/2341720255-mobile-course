import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../clock.dart';

/// Abstraction over OS-backed credential storage (Android Keystore / iOS Keychain)
/// so token lifecycle and revocation can be verified deterministically in tests.
abstract interface class TokenStore {
  Future<void> save({
    required String accessToken,
    required String refreshToken,
    required DateTime expiresAtUtc,
  });

  Future<String?> readAccess();
  Future<String?> readRefresh();
  Future<DateTime?> readExpiresAtUtc();
  Future<bool> isAccessExpired();
  Future<void> clear();
}

/// Production token store backed by [FlutterSecureStorage] (never SharedPreferences).
class SecureTokenStore implements TokenStore {
  SecureTokenStore({FlutterSecureStorage? storage, AppClock? clock})
    : _storage = storage ?? const FlutterSecureStorage(),
      _clock = clock ?? const SystemClock();

  static const _accessKey = 'auth_access_token';
  static const _refreshKey = 'auth_refresh_token';
  static const _expiresKey = 'auth_expires_at_utc';

  final FlutterSecureStorage _storage;
  final AppClock _clock;

  @override
  Future<void> save({
    required String accessToken,
    required String refreshToken,
    required DateTime expiresAtUtc,
  }) async {
    final access = accessToken.trim();
    final refresh = refreshToken.trim();
    if (access.isEmpty || refresh.isEmpty) {
      throw ArgumentError('Access token dan refresh token tidak boleh kosong.');
    }
    await _storage.write(key: _accessKey, value: access);
    await _storage.write(key: _refreshKey, value: refresh);
    await _storage.write(
      key: _expiresKey,
      value: expiresAtUtc.toUtc().toIso8601String(),
    );
  }

  @override
  Future<String?> readAccess() => _storage.read(key: _accessKey);

  @override
  Future<String?> readRefresh() => _storage.read(key: _refreshKey);

  @override
  Future<DateTime?> readExpiresAtUtc() async {
    final raw = await _storage.read(key: _expiresKey);
    if (raw == null) return null;
    return DateTime.tryParse(raw)?.toUtc();
  }

  @override
  Future<bool> isAccessExpired() async {
    final expiresAt = await readExpiresAtUtc();
    if (expiresAt == null) return true;
    return !_clock.now().toUtc().isBefore(expiresAt);
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: _accessKey);
    await _storage.delete(key: _refreshKey);
    await _storage.delete(key: _expiresKey);
  }

  /// Masks a token for safe status display without ever exposing secret bytes.
  static String maskForDisplay(String? token) {
    if (token == null || token.isEmpty) return 'Tidak ada sesi aktif';
    if (token.length <= 6) return '***';
    return '${token.substring(0, 4)}***${token.substring(token.length - 2)}';
  }
}

/// Coordinates auth HTTP status checks (401/403) with local token revocation.
class SessionGuard {
  const SessionGuard(this._store);

  final TokenStore _store;

  /// Revokes local credentials when server returns 401/403 or user logs out.
  Future<bool> handleAuthStatus(int statusCode) async {
    if (statusCode == 401 || statusCode == 403) {
      await _store.clear();
      return false;
    }
    return true;
  }
}
