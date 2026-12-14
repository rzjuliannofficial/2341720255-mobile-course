import 'package:sqflite/sqflite.dart';

import '../../../../core/clock.dart';

/// Contract for local caching of sanitized AI responses to cut API cost.
abstract interface class AiCacheStore {
  Future<String?> readCachedReply(String promptKey);
  Future<void> writeCachedReply(String promptKey, String responseText);
}

/// SQLite-backed implementation of [AiCacheStore].
class AiLocalCacheSource implements AiCacheStore {
  const AiLocalCacheSource({
    required this.openDb,
    this.clock = const SystemClock(),
  });

  final Future<Database> Function() openDb;
  final AppClock clock;

  @override
  Future<String?> readCachedReply(String promptKey) async {
    try {
      final db = await openDb();
      final rows = await db.query(
        'ai_cache',
        columns: ['response_text'],
        where: 'prompt_key = ?',
        whereArgs: [promptKey],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      return rows.first['response_text'] as String?;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> writeCachedReply(String promptKey, String responseText) async {
    try {
      final db = await openDb();
      await db.insert('ai_cache', {
        'prompt_key': promptKey,
        'response_text': responseText,
        'created_at': clock.now().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    } catch (_) {
      // Cache write errors must never block returning a valid reply.
    }
  }
}
