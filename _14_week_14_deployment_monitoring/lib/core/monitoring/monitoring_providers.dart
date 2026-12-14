import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_build_config.dart';
import 'analytics_tracker.dart';
import 'crash_reporter.dart';

/// Snapshot of runtime crash and analytics telemetry for the monitoring UI.
class MonitoringSnapshot {
  const MonitoringSnapshot({
    required this.crashReports,
    required this.analyticsEvents,
    required this.sessionsObserved,
  });

  final List<CrashReport> crashReports;
  final List<AnalyticsEvent> analyticsEvents;
  final int sessionsObserved;

  int get fatalCount => crashReports.where((r) => r.fatal).length;
  int get nonFatalCount => crashReports.where((r) => !r.fatal).length;

  /// Percentage of observed sessions without a fatal crash.
  double get crashFreeSessionRate {
    if (sessionsObserved <= 0) return 100.0;
    final crashFree = (sessionsObserved - fatalCount).clamp(
      0,
      sessionsObserved,
    );
    return (crashFree / sessionsObserved) * 100.0;
  }
}

/// Shared crash reporter instance wired in `main()` and overridden in tests.
final crashReporterProvider = Provider<CrashReporter>((ref) {
  final config = ref.watch(appBuildConfigProvider);
  return LocalCrashReporter(appVersion: config.version.fullVersion);
});

/// Shared analytics tracker instance wired in `main()` and overridden in tests.
final analyticsTrackerProvider = Provider<AnalyticsTracker>(
  (ref) => LocalAnalyticsTracker(),
);

/// Manages interactive beta monitoring actions (non-fatal test & analytics).
class MonitoringNotifier extends Notifier<MonitoringSnapshot> {
  @override
  MonitoringSnapshot build() {
    final reporter = ref.watch(crashReporterProvider);
    final tracker = ref.watch(analyticsTrackerProvider);
    return MonitoringSnapshot(
      crashReports: reporter.reports,
      analyticsEvents: tracker.events,
      sessionsObserved: 1,
    );
  }

  /// Logs the planned non-sensitive `beta_feedback_sent` event.
  Future<void> logBetaFeedbackEvent({String screenName = 'monitoring'}) async {
    final tracker = ref.read(analyticsTrackerProvider);
    final config = ref.read(appBuildConfigProvider);
    await tracker.logEvent(
      name: 'beta_feedback_sent',
      parameters: {
        'screen_name': screenName,
        'app_version': config.version.fullVersion,
        'release_track': 'internal_testing',
      },
    );
    state = MonitoringSnapshot(
      crashReports: ref.read(crashReporterProvider).reports,
      analyticsEvents: tracker.events,
      sessionsObserved: state.sessionsObserved,
    );
  }

  /// Sends a controlled non-fatal error to verify crash pipeline wiring.
  Future<void> triggerNonFatalTestError() async {
    final reporter = ref.read(crashReporterProvider);
    await reporter.recordError(
      StateError(
        'Simulasi non-fatal beta check (token Bearer secret_demo_12345)',
      ),
      StackTrace.current,
      fatal: false,
      reason: 'beta_telemetry_verification',
    );
    state = MonitoringSnapshot(
      crashReports: reporter.reports,
      analyticsEvents: ref.read(analyticsTrackerProvider).events,
      sessionsObserved: state.sessionsObserved,
    );
  }
}

final monitoringProvider =
    NotifierProvider<MonitoringNotifier, MonitoringSnapshot>(
      MonitoringNotifier.new,
    );
