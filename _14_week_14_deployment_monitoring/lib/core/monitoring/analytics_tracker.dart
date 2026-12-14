import '../clock.dart';
import 'telemetry_sanitizer.dart';

/// Immutable non-sensitive analytics event for beta release monitoring.
class AnalyticsEvent {
  const AnalyticsEvent({
    required this.name,
    required this.parameters,
    required this.timestampUtc,
  });

  final String name;
  final Map<String, Object> parameters;
  final DateTime timestampUtc;
}

/// Port for product analytics (backed by Firebase Analytics in production or
/// [LocalAnalyticsTracker] for deterministic offline verification and tests).
abstract interface class AnalyticsTracker {
  Future<void> logEvent({
    required String name,
    Map<String, Object> parameters = const {},
  });

  List<AnalyticsEvent> get events;
}

/// Validates event names (`snake_case`, <= 40 chars) and strips PII parameters.
class LocalAnalyticsTracker implements AnalyticsTracker {
  LocalAnalyticsTracker({AppClock? clock})
    : _clock = clock ?? const SystemClock();

  static final RegExp _validEventName = RegExp(r'^[a-z][a-z0-9_]{0,39}$');

  final AppClock _clock;
  final List<AnalyticsEvent> _events = [];

  @override
  List<AnalyticsEvent> get events => List<AnalyticsEvent>.unmodifiable(_events);

  @override
  Future<void> logEvent({
    required String name,
    Map<String, Object> parameters = const {},
  }) async {
    if (!_validEventName.hasMatch(name)) {
      throw ArgumentError.value(
        name,
        'name',
        'Nama event Analytics harus snake_case (maks 40 karakter).',
      );
    }
    _events.insert(
      0,
      AnalyticsEvent(
        name: name,
        parameters: TelemetrySanitizer.sanitizeParams(parameters),
        timestampUtc: _clock.now().toUtc(),
      ),
    );
  }
}
