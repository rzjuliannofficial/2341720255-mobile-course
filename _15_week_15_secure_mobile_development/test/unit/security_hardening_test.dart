import 'package:_15_week_15_secure_mobile_development/core/clock.dart';
import 'package:_15_week_15_secure_mobile_development/core/network/pinned_dio_factory.dart';
import 'package:_15_week_15_secure_mobile_development/core/security/input_security_guard.dart';
import 'package:_15_week_15_secure_mobile_development/core/security/secure_logger.dart';
import 'package:_15_week_15_secure_mobile_development/core/security/token_store.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeTokenStore implements TokenStore {
  FakeTokenStore({AppClock? clock}) : _clock = clock ?? const SystemClock();

  final AppClock _clock;
  String? _access;
  String? _refresh;
  DateTime? _expiresAtUtc;

  @override
  Future<void> save({
    required String accessToken,
    required String refreshToken,
    required DateTime expiresAtUtc,
  }) async {
    if (accessToken.trim().isEmpty || refreshToken.trim().isEmpty) {
      throw ArgumentError('Token tidak boleh kosong');
    }
    _access = accessToken.trim();
    _refresh = refreshToken.trim();
    _expiresAtUtc = expiresAtUtc.toUtc();
  }

  @override
  Future<String?> readAccess() async => _access;

  @override
  Future<String?> readRefresh() async => _refresh;

  @override
  Future<DateTime?> readExpiresAtUtc() async => _expiresAtUtc;

  @override
  Future<bool> isAccessExpired() async {
    if (_expiresAtUtc == null) return true;
    return !_clock.now().toUtc().isBefore(_expiresAtUtc!);
  }

  @override
  Future<void> clear() async {
    _access = null;
    _refresh = null;
    _expiresAtUtc = null;
  }
}

void main() {
  group('TokenStore & SessionGuard (OWASP M1, M3, M9)', () {
    test('saves, masks, detects expiry, and clears tokens on logout', () async {
      final now = DateTime.utc(2026, 12, 14, 10, 0);
      final store = FakeTokenStore(clock: FixedClock(now));

      await store.save(
        accessToken: 'jwt_access_secret_99',
        refreshToken: 'ref_secret_88',
        expiresAtUtc: now.add(const Duration(minutes: 10)),
      );

      expect(await store.readAccess(), 'jwt_access_secret_99');
      expect(await store.isAccessExpired(), isFalse);
      expect(
        SecureTokenStore.maskForDisplay(await store.readAccess()),
        'jwt_***99',
      );

      await store.clear();
      expect(await store.readAccess(), isNull);
      expect(await store.readRefresh(), isNull);
      expect(await store.isAccessExpired(), isTrue);
    });

    test('SessionGuard revokes local tokens on HTTP 401 and 403', () async {
      final now = DateTime.utc(2026, 12, 14, 10, 0);
      final store = FakeTokenStore(clock: FixedClock(now));
      final guard = SessionGuard(store);

      await store.save(
        accessToken: 'access_1',
        refreshToken: 'refresh_1',
        expiresAtUtc: now.add(const Duration(minutes: 15)),
      );

      expect(await guard.handleAuthStatus(200), isTrue);
      expect(await store.readAccess(), 'access_1');

      expect(await guard.handleAuthStatus(401), isFalse);
      expect(await store.readAccess(), isNull);

      await store.save(
        accessToken: 'access_2',
        refreshToken: 'refresh_2',
        expiresAtUtc: now.add(const Duration(minutes: 15)),
      );
      expect(await guard.handleAuthStatus(403), isFalse);
      expect(await store.readAccess(), isNull);
    });

    test('detects expired access token deterministically', () async {
      final now = DateTime.utc(2026, 12, 14, 10, 30);
      final store = FakeTokenStore(clock: FixedClock(now));
      await store.save(
        accessToken: 'expired_tok',
        refreshToken: 'refresh_tok',
        expiresAtUtc: DateTime.utc(2026, 12, 14, 10, 0),
      );

      expect(await store.isAccessExpired(), isTrue);
    });
  });

  group('PinnedDioFactory (OWASP M5, M8)', () {
    test('accepts clean HTTPS URL and rejects cleartext HTTP or userinfo', () {
      final dio = PinnedDioFactory.buildPinnedDio(
        baseUrl: 'https://api.polinema.ac.id',
      );
      expect(dio.options.baseUrl, 'https://api.polinema.ac.id');

      expect(
        () => PinnedDioFactory.validateHttpsBaseUrl(
          'http://insecure.polinema.ac.id',
        ),
        throwsArgumentError,
      );
      expect(
        () => PinnedDioFactory.validateHttpsBaseUrl(
          'https://admin:pass123@api.polinema.ac.id',
        ),
        throwsArgumentError,
      );
    });
  });

  group('SecureLogger (OWASP M6 & UU PDP)', () {
    test('suppresses all logs in release mode and blocks Terbatas tier', () {
      final releaseLogger = SecureLogger(isDebugMode: false);
      expect(
        releaseLogger.log(
          'Debug message',
          classification: DataClassification.publik,
        ),
        isFalse,
      );
      expect(releaseLogger.recentEntries, isEmpty);

      final debugLogger = SecureLogger(isDebugMode: true);
      expect(
        debugLogger.log(
          'Token mentah rahasia',
          classification: DataClassification.terbatas,
        ),
        isFalse,
      );
      expect(
        debugLogger.log(
          'Request oleh mhs@polinema.ac.id Bearer secret_abc',
          classification: DataClassification.internal,
        ),
        isTrue,
      );
      expect(debugLogger.recentEntries.first, contains('[REDACTED_EMAIL]'));
      expect(
        debugLogger.recentEntries.first,
        contains('Bearer [REDACTED_TOKEN]'),
      );
      expect(debugLogger.recentEntries.first, isNot(contains('secret_abc')));
    });
  });

  group('InputSecurityGuard Negative Tests (OWASP M3 & M4)', () {
    test('rejects blank, control characters, and oversize inputs', () {
      expect(
        InputSecurityGuard.validateTextInput('  Catatan aman  ', maxLength: 50),
        'Catatan aman',
      );
      expect(
        () => InputSecurityGuard.validateTextInput('   ', maxLength: 50),
        throwsArgumentError,
      );
      expect(
        () =>
            InputSecurityGuard.validateTextInput('bad\x00byte', maxLength: 50),
        throwsArgumentError,
      );
      expect(
        () => InputSecurityGuard.validateTextInput('a' * 51, maxLength: 50),
        throwsArgumentError,
      );
    });

    test('denies cross-user IDOR access when owner IDs do not match', () {
      expect(
        () => InputSecurityGuard.assertOwnerAccess(
          currentUserId: 'mhs-2341720255',
          resourceOwnerId: 'mhs-2341720255',
        ),
        returnsNormally,
      );
      expect(
        () => InputSecurityGuard.assertOwnerAccess(
          currentUserId: 'mhs-2341720255',
          resourceOwnerId: 'mhs-9999999999',
        ),
        throwsStateError,
      );
      expect(
        () => InputSecurityGuard.assertOwnerAccess(
          currentUserId: null,
          resourceOwnerId: 'mhs-2341720255',
        ),
        throwsStateError,
      );
    });
  });
}
