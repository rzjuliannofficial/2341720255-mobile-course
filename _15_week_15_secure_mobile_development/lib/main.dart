import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/config/app_build_config.dart';
import 'core/monitoring/crash_reporter.dart';
import 'core/monitoring/monitoring_providers.dart';
import 'core/theme/app_theme.dart';
import 'routes.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  final buildConfig = AppBuildConfig.fromEnvironment();
  final crashReporter = LocalCrashReporter(
    appVersion: buildConfig.version.fullVersion,
  );

  // Wire global Flutter & async platform error handlers before runApp.
  FlutterError.onError = crashReporter.recordFlutterFatalError;
  PlatformDispatcher.instance.onError = (error, stack) {
    crashReporter.recordError(error, stack, fatal: true);
    return true;
  };

  // Cap raster image memory budget to prevent OOM on low-RAM mobile devices.
  PaintingBinding.instance.imageCache
    ..maximumSizeBytes = 32 * 1024 * 1024
    ..maximumSize = 100;

  runApp(
    ProviderScope(
      overrides: [
        appBuildConfigProvider.overrideWithValue(buildConfig),
        crashReporterProvider.overrideWithValue(crashReporter),
      ],
      child: const MidProjectReviewApp(),
    ),
  );
}

class MidProjectReviewApp extends ConsumerWidget {
  const MidProjectReviewApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    return MaterialApp.router(
      title: 'Minggu 15: Secure Mobile Development',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      routerConfig: appRouter,
    );
  }
}
