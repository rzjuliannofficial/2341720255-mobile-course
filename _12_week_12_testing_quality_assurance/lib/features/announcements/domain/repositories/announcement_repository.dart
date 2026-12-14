import '../../../../core/failures.dart';
import '../entities/announcement.dart';

/// Contract interface for Announcement data operations including SWR streaming.
abstract interface class AnnouncementRepository {
  /// Fetches announcements optionally filtered by [category].
  Future<({List<Announcement> announcements, Failure? failure})>
  fetchAnnouncements({String? category});

  /// Emits cached announcements immediately then revalidates from remote source.
  Stream<
    ({List<Announcement> announcements, bool isFromCache, Failure? failure})
  >
  watchAnnouncements({String? category});

  /// Fetches a specific announcement by [id].
  Future<({Announcement? announcement, Failure? failure})> getAnnouncementById(
    int id,
  );
}
