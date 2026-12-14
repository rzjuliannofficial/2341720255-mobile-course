import 'package:flutter/foundation.dart';

import '../clock.dart';
import 'telemetry_sanitizer.dart';

/// Immutable crash or non-fatal error record captured for release monitoring.
class CrashReport {
  const CrashReport({
    required this.id,
    required this.message,
    required this.stackSummary,
    required this.fatal,
    required this.appVersion,
    required this.timestampUtc,
  });

  final String id;
  final String message;
  final String stackSummary;
  final bool fatal;
  final String appVersion;
  final DateTime timestampUtc;
}

/// Port for crash reporting (backed by Firebase Crashlytics in production or
/// [LocalCrashReporter] for deterministic offline verification and tests).
abstract interface class CrashReporter {
  Future<void> recordError(
    Object error,
    StackTrace stack, {
    bool fatal = false,
    String? reason,
  });

  void recordFlutterFatalError(FlutterErrorDetails details);

  List<CrashReport> get reports;
}

/// In-memory sanitized crash reporter for local beta verification and tests.
class LocalCrashReporter implements CrashReporter {
  LocalCrashReporter({required this.appVersion, AppClock? clock})
    : _clock = clock ?? const SystemClock();

  final String appVersion;
  final AppClock _clock;
  final List<CrashReport> _reports = [];
  int _counter = 0;

  @override
  List<CrashReport> get reports => List<CrashReport>.unmodifiable(_reports);

  @override
  Future<void> recordError(
    Object error,
    StackTrace stack, {
    bool fatal = false,
    String? reason,
  }) async {
    _counter += 1;
    final rawMessage = reason != null ? '$reason: $error' : '$error';
    final rawStack = stack.toString().split('\n').take(3).join(' | ');
    _reports.insert(
      0,
      CrashReport(
        id: 'CR-${_counter.toString().padLeft(3, '0')}',
        message: TelemetrySanitizer.redact(rawMessage),
        stackSummary: TelemetrySanitizer.redact(
          rawStack.isEmpty ? 'no-stack' : rawStack,
        ),
        fatal: fatal,
        appVersion: appVersion,
        timestampUtc: _clock.now().toUtc(),
      ),
    );
  }

  @override
  void recordFlutterFatalError(FlutterErrorDetails details) {
    recordError(
      details.exception,
      details.stack ?? StackTrace.current,
      fatal: true,
      reason: 'FlutterError',
    );
  }
}
