import '../../../../core/failures.dart';
import '../../../../core/performance/perf_metrics.dart';
import '../../domain/entities/announcement.dart';
import '../../domain/repositories/announcement_repository.dart';
import '../datasources/announcements_local_cache.dart';
import '../datasources/announcements_remote_source.dart';

/// Implementation of [AnnouncementRepository] with Stale-While-Revalidate cache.
class AnnouncementRepositoryImpl implements AnnouncementRepository {
  const AnnouncementRepositoryImpl({
    required this.remoteSource,
    this.localCache,
    this.metrics,
  });

  final AnnouncementsRemoteSource remoteSource;
  final AnnouncementsLocalCache? localCache;
  final PerfMetricsTracker? metrics;

  List<Announcement> _filter(List<Announcement> items, String? category) {
    if (category == null || category.isEmpty || category == 'Semua') {
      return items;
    }
    return items
        .where((a) => a.category.toLowerCase() == category.toLowerCase())
        .toList();
  }

  @override
  Stream<
    ({List<Announcement> announcements, bool isFromCache, Failure? failure})
  >
  watchAnnouncements({String? category}) async* {
    var hasCachedData = false;
    if (localCache != null) {
      final cachedModels = await localCache!.readCached();
      if (cachedModels.isNotEmpty) {
        hasCachedData = true;
        metrics?.recordSwrCacheHit();
        final entities = _filter(
          cachedModels.map((m) => m.toEntity()).toList(),
          category,
        );
        yield (announcements: entities, isFromCache: true, failure: null);
      }
    }

    try {
      metrics?.recordSwrNetworkRefresh();
      final freshModels = await remoteSource.getAnnouncements();
      await localCache?.writeCached(freshModels);
      final entities = _filter(
        freshModels.map((m) => m.toEntity()).toList(),
        category,
      );
      yield (announcements: entities, isFromCache: false, failure: null);
    } on Failure catch (f) {
      if (!hasCachedData) {
        yield (
          announcements: const <Announcement>[],
          isFromCache: false,
          failure: f,
        );
      }
    } catch (e) {
      if (!hasCachedData) {
        yield (
          announcements: const <Announcement>[],
          isFromCache: false,
          failure: NetworkFailure('Gagal memuat pengumuman: $e'),
        );
      }
    }
  }

  @override
  Future<({List<Announcement> announcements, Failure? failure})>
  fetchAnnouncements({String? category}) async {
    try {
      metrics?.recordSwrNetworkRefresh();
      final models = await remoteSource.getAnnouncements();
      await localCache?.writeCached(models);
      final entities = _filter(
        models.map((m) => m.toEntity()).toList(),
        category,
      );
      return (announcements: entities, failure: null);
    } on Failure catch (f) {
      final cached = await localCache?.readCached() ?? const [];
      if (cached.isNotEmpty) {
        metrics?.recordSwrCacheHit();
        return (
          announcements: _filter(
            cached.map((m) => m.toEntity()).toList(),
            category,
          ),
          failure: null,
        );
      }
      return (announcements: const <Announcement>[], failure: f);
    } catch (e) {
      return (
        announcements: const <Announcement>[],
        failure: NetworkFailure('Gagal memuat pengumuman: $e'),
      );
    }
  }

  @override
  Future<({Announcement? announcement, Failure? failure})> getAnnouncementById(
    int id,
  ) async {
    try {
      final models = await remoteSource.getAnnouncements();
      final match = models.where((m) => m.id == id).firstOrNull;
      if (match == null) {
        return (
          announcement: null,
          failure: const LocalFailure('Pengumuman tidak ditemukan.'),
        );
      }
      return (announcement: match.toEntity(), failure: null);
    } on Failure catch (f) {
      return (announcement: null, failure: f);
    } catch (e) {
      return (
        announcement: null,
        failure: NetworkFailure('Gagal membaca detail pengumuman: $e'),
      );
    }
  }
}
