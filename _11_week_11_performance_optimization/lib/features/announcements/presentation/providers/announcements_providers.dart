import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../notes/data/datasources/database_helper.dart';
import '../../../notes/presentation/providers/notes_providers.dart';
import '../../data/datasources/announcements_local_cache.dart';
import '../../data/datasources/announcements_remote_source.dart';
import '../../data/repositories/announcement_repository_impl.dart';
import '../../domain/entities/announcement.dart';
import '../../domain/repositories/announcement_repository.dart';
import '../../domain/usecases/get_announcements.dart';

/// Remote data source provider using shared [appClockProvider].
final announcementsRemoteSourceProvider = Provider<AnnouncementsRemoteSource>((
  ref,
) {
  return MockAnnouncementsRemoteSource(clock: ref.watch(appClockProvider));
});

/// SQLite SWR local cache provider for announcements.
final announcementsLocalCacheProvider = Provider<AnnouncementsLocalCache>((
  ref,
) {
  return SqliteAnnouncementsCache(
    openDb: openNotesDb,
    clock: ref.watch(appClockProvider),
  );
});

/// Repository implementation provider configured with SWR cache and metrics.
final announcementRepositoryProvider = Provider<AnnouncementRepository>((ref) {
  return AnnouncementRepositoryImpl(
    remoteSource: ref.watch(announcementsRemoteSourceProvider),
    localCache: ref.watch(announcementsLocalCacheProvider),
    metrics: ref.watch(perfMetricsProvider),
  );
});

final getAnnouncementsProvider = Provider<GetAnnouncements>((ref) {
  return GetAnnouncements(ref.watch(announcementRepositoryProvider));
});

/// Holds the active category filter chip in the Announcements tab.
class SelectedCategoryNotifier extends Notifier<String> {
  @override
  String build() => 'Semua';

  void select(String category) => state = category;
}

final selectedCategoryProvider =
    NotifierProvider<SelectedCategoryNotifier, String>(
      SelectedCategoryNotifier.new,
    );

/// ViewModel streaming Stale-While-Revalidate announcements.
class AnnouncementsNotifier extends StreamNotifier<List<Announcement>> {
  @override
  Stream<List<Announcement>> build() async* {
    final category = ref.watch(selectedCategoryProvider);
    final repo = ref.watch(announcementRepositoryProvider);
    await for (final event in repo.watchAnnouncements(category: category)) {
      if (event.failure != null) {
        throw event.failure!;
      }
      yield event.announcements;
    }
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
  }
}

final announcementsNotifierProvider =
    StreamNotifierProvider<AnnouncementsNotifier, List<Announcement>>(
      AnnouncementsNotifier.new,
    );
