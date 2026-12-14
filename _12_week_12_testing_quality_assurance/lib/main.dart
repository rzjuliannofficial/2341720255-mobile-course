import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'routes.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Cap raster image memory budget to prevent OOM on low-RAM mobile devices.
  PaintingBinding.instance.imageCache
    ..maximumSizeBytes = 32 * 1024 * 1024
    ..maximumSize = 100;

  runApp(const ProviderScope(child: MidProjectReviewApp()));
}

class MidProjectReviewApp extends ConsumerWidget {
  const MidProjectReviewApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    return MaterialApp.router(
      title: 'Minggu 12: Testing & Quality Assurance',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      routerConfig: appRouter,
    );
  }
}
