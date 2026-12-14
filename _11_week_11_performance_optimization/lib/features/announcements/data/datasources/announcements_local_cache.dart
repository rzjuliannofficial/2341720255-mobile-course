import 'package:sqflite/sqflite.dart';

import '../../../../core/clock.dart';
import '../models/announcement_model.dart';

/// Contract for persisting cached announcements for Stale-While-Revalidate.
abstract interface class AnnouncementsLocalCache {
  Future<List<AnnouncementModel>> readCached();
  Future<void> writeCached(List<AnnouncementModel> items);
}

/// SQLite-backed SWR cache store for campus announcements.
class SqliteAnnouncementsCache implements AnnouncementsLocalCache {
  const SqliteAnnouncementsCache({
    required this.openDb,
    this.clock = const SystemClock(),
  });

  final Future<Database> Function() openDb;
  final AppClock clock;

  @override
  Future<List<AnnouncementModel>> readCached() async {
    try {
      final db = await openDb();
      final rows = await db.query(
        'cached_announcements',
        orderBy: 'published_at DESC',
      );
      return rows
          .map(
            (r) => AnnouncementModel(
              id: (r['id'] as num?)?.toInt() ?? 0,
              title: r['title'] as String? ?? '',
              content: r['content'] as String? ?? '',
              category: r['category'] as String? ?? 'Umum',
              publishedAt:
                  DateTime.tryParse(r['published_at'] as String? ?? '') ??
                  DateTime.fromMillisecondsSinceEpoch(0),
              isUrgent: ((r['is_urgent'] as num?)?.toInt() ?? 0) == 1,
            ),
          )
          .toList();
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> writeCached(List<AnnouncementModel> items) async {
    try {
      final db = await openDb();
      final nowIso = clock.now().toIso8601String();
      await db.transaction((txn) async {
        await txn.delete('cached_announcements');
        for (final item in items) {
          await txn.insert('cached_announcements', {
            'id': item.id,
            'title': item.title,
            'content': item.content,
            'category': item.category,
            'published_at': item.publishedAt.toIso8601String(),
            'is_urgent': item.isUrgent ? 1 : 0,
            'cached_at': nowIso,
          });
        }
      });
    } catch (_) {
      // Cache persistence failure should not mask fresh network results.
    }
  }
}
