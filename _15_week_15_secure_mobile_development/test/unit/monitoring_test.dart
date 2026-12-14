import 'package:_15_week_15_secure_mobile_development/core/clock.dart';
import 'package:_15_week_15_secure_mobile_development/core/monitoring/analytics_tracker.dart';
import 'package:_15_week_15_secure_mobile_development/core/monitoring/crash_reporter.dart';
import 'package:_15_week_15_secure_mobile_development/core/monitoring/telemetry_sanitizer.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final fixedClock = FixedClock(DateTime.utc(2026, 12, 14, 8, 0));

  group('TelemetrySanitizer', () {
    test('redacts bearer tokens, JWT, API keys, emails, phone, and NIK', () {
      const raw =
          'Auth failed Bearer tok_999 for mhs@polinema.ac.id NIK 3573011234567890 HP 081234567890 key AIzaSyDemoKeyValue1234567890';
      final cleaned = TelemetrySanitizer.redact(raw);

      expect(cleaned, contains('Bearer [REDACTED_TOKEN]'));
      expect(cleaned, contains('[REDACTED_EMAIL]'));
      expect(cleaned, contains('[REDACTED_NIK]'));
      expect(cleaned, contains('[REDACTED_PHONE]'));
      expect(cleaned, contains('[REDACTED_API_KEY]'));
      expect(cleaned, isNot(contains('tok_999')));
      expect(cleaned, isNot(contains('mhs@polinema.ac.id')));
      expect(cleaned, isNot(contains('3573011234567890')));
    });

    test(
      'drops blocked sensitive parameter keys while keeping safe fields',
      () {
        final safe = TelemetrySanitizer.sanitizeParams({
          'screen_name': 'home',
          'app_version': '1.2.0+14',
          'email': 'student@polinema.ac.id',
          'token': 'secret_token',
          'note_hint': 'Hubungi 081298765432',
        });

        expect(safe['screen_name'], 'home');
        expect(safe['app_version'], '1.2.0+14');
        expect(safe.containsKey('email'), isFalse);
        expect(safe.containsKey('token'), isFalse);
        expect(safe['note_hint'], 'Hubungi [REDACTED_PHONE]');
      },
    );
  });

  group('LocalCrashReporter', () {
    test(
      'records sanitized non-fatal and fatal FlutterError reports',
      () async {
        final reporter = LocalCrashReporter(
          appVersion: '1.2.0+14',
          clock: fixedClock,
        );

        await reporter.recordError(
          StateError('Sync error with Bearer abc123secret'),
          StackTrace.current,
          fatal: false,
          reason: 'beta_check',
        );
        reporter.recordFlutterFatalError(
          FlutterErrorDetails(
            exception: Exception('Render failure for user@campus.ac.id'),
            stack: StackTrace.current,
          ),
        );

        expect(reporter.reports.length, 2);
        expect(reporter.reports.first.fatal, isTrue);
        expect(reporter.reports.first.message, contains('[REDACTED_EMAIL]'));
        expect(reporter.reports.last.fatal, isFalse);
        expect(
          reporter.reports.last.message,
          contains('Bearer [REDACTED_TOKEN]'),
        );
        expect(reporter.reports.last.appVersion, '1.2.0+14');
      },
    );
  });

  group('LocalAnalyticsTracker', () {
    test(
      'logs valid snake_case event and rejects invalid event names',
      () async {
        final tracker = LocalAnalyticsTracker(clock: fixedClock);

        await tracker.logEvent(
          name: 'beta_feedback_sent',
          parameters: {'screen_name': 'home', 'email': 'drop@me.com'},
        );

        expect(tracker.events.length, 1);
        expect(tracker.events.first.name, 'beta_feedback_sent');
        expect(tracker.events.first.parameters, {'screen_name': 'home'});

        expect(
          () => tracker.logEvent(name: 'Invalid-Event Name!'),
          throwsArgumentError,
        );
      },
    );
  });
}
