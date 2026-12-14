import 'dart:convert';
import 'dart:typed_data';

import 'package:_11_week_11_performance_optimization/core/clock.dart';
import 'package:_11_week_11_performance_optimization/core/network/dio_client.dart';
import 'package:_11_week_11_performance_optimization/core/performance/perf_metrics.dart';
import 'package:_11_week_11_performance_optimization/core/performance/search_isolate_runner.dart';
import 'package:_11_week_11_performance_optimization/features/announcements/data/datasources/announcements_local_cache.dart';
import 'package:_11_week_11_performance_optimization/features/announcements/data/datasources/announcements_remote_source.dart';
import 'package:_11_week_11_performance_optimization/features/announcements/data/models/announcement_model.dart';
import 'package:_11_week_11_performance_optimization/features/announcements/data/repositories/announcement_repository_impl.dart';
import 'package:_11_week_11_performance_optimization/features/notes/data/datasources/database_helper.dart';
import 'package:_11_week_11_performance_optimization/features/notes/data/repositories/note_repository_impl.dart';
import 'package:_11_week_11_performance_optimization/features/notes/domain/entities/note.dart';
import 'package:_11_week_11_performance_optimization/features/notes/domain/entities/notes_query.dart';
import 'package:_11_week_11_performance_optimization/features/notes/presentation/widgets/add_note_dialog.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _DelayedRemoteSource implements AnnouncementsRemoteSource {
  @override
  Future<List<AnnouncementModel>> getAnnouncements() async {
    await Future<void>.delayed(const Duration(milliseconds: 80));
    return [
      AnnouncementModel(
        id: 1,
        title: 'Fresh Network Announcement',
        content: 'Data terbaru dari server.',
        category: 'Akademik',
        publishedAt: DateTime(2026, 10, 26, 12, 0),
        isUrgent: true,
      ),
    ];
  }
}

class _FlakyHttpAdapter implements HttpClientAdapter {
  int attempts = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    attempts++;
    if (attempts <= 2) {
      return ResponseBody.fromString('Service Unavailable', 503);
    }
    return ResponseBody.fromString(
      jsonEncode({'ok': true}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  sqfliteFfiInit();

  test('SQLite pagination reduces initial query vs full 1000-row load', () async {
    final db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 3, onCreate: createNotesSchema),
    );
    addTearDown(db.close);

    final fixedClock = FixedClock(DateTime(2026, 10, 26, 12, 0));
    final repo = NoteRepositoryImpl(openDb: () async => db, clock: fixedClock);

    await db.transaction((txn) async {
      for (var i = 0; i < 1000; i++) {
        await txn.insert('notes', {
          'title': 'Catatan #$i',
          'body': 'Isi catatan benchmark performa $i',
          'updated_at': DateTime(
            2026,
            10,
            26,
          ).add(Duration(seconds: i)).toIso8601String(),
          'dirty': i.isEven ? 1 : 0,
        });
      }
    });

    final fullWatch = Stopwatch()..start();
    final full = await repo.fetchNotes();
    fullWatch.stop();

    final pageWatch = Stopwatch()..start();
    final page1 = await repo.fetchNotesPage(limit: 20, offset: 0);
    pageWatch.stop();

    expect(full.notes.length, 1000);
    expect(page1.notes.length, 20);
    expect(page1.hasMore, isTrue);
    // ignore: avoid_print
    print(
      '[BENCH] SQLite 1000-row fetchNotes=${fullWatch.elapsedMicroseconds}us vs '
      'fetchNotesPage(20)=${pageWatch.elapsedMicroseconds}us',
    );
  });

  test('executeSearchOffMainThread uses Isolate compute for >= 200 items', () async {
    final items = List.generate(
      1000,
      (i) => Note(
        id: i + 1,
        title: i == 777 ? 'Target Flutter Isolate' : 'Catatan Umum #$i',
        body: 'Data benchmark',
        updatedAt: DateTime(2026, 10, 26).add(Duration(seconds: i)),
      ),
    );

    final watch = Stopwatch()..start();
    final res = await executeSearchOffMainThread(
      items,
      const NotesQuery(query: 'flutter isolate'),
    );
    watch.stop();

    expect(res.usedIsolate, isTrue);
    expect(res.notes.length, 1);
    expect(res.notes.first.id, 778);
    // ignore: avoid_print
    print(
      '[BENCH] Isolate compute() search over 1000 notes=${watch.elapsedMilliseconds}ms',
    );
  });

  test('Stale-While-Revalidate serves cached data before remote refresh', () async {
    final db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 3, onCreate: createNotesSchema),
    );
    addTearDown(db.close);

    final cache = SqliteAnnouncementsCache(
      openDb: () async => db,
      clock: FixedClock(DateTime(2026, 10, 26, 12, 0)),
    );
    await cache.writeCached([
      AnnouncementModel(
        id: 1,
        title: 'Cached Announcement',
        content: 'Langsung tampil dari cache.',
        category: 'Akademik',
        publishedAt: DateTime(2026, 10, 26, 11, 0),
      ),
    ]);

    final metrics = PerfMetricsTracker();
    final repo = AnnouncementRepositoryImpl(
      remoteSource: _DelayedRemoteSource(),
      localCache: cache,
      metrics: metrics,
    );

    final watch = Stopwatch()..start();
    var cacheEmitMs = -1;
    var networkEmitMs = -1;
    final emissions = <({bool isFromCache, String title})>[];

    await for (final event in repo.watchAnnouncements()) {
      emissions.add((
        isFromCache: event.isFromCache,
        title: event.announcements.first.title,
      ));
      if (event.isFromCache && cacheEmitMs < 0) {
        cacheEmitMs = watch.elapsedMilliseconds;
      } else if (!event.isFromCache && networkEmitMs < 0) {
        networkEmitMs = watch.elapsedMilliseconds;
      }
    }
    watch.stop();

    expect(emissions.length, 2);
    expect(emissions[0].isFromCache, isTrue);
    expect(emissions[0].title, 'Cached Announcement');
    expect(emissions[1].isFromCache, isFalse);
    expect(emissions[1].title, 'Fresh Network Announcement');
    expect(metrics.swrCacheHits, 1);
    expect(metrics.swrNetworkRefreshes, 1);
    // ignore: avoid_print
    print(
      '[BENCH] SWR cacheEmit=${cacheEmitMs}ms vs remoteRevalidate=${networkEmitMs}ms',
    );
  });

  test('Dio RetryInterceptor recovers after transient 503 responses', () async {
    final dio = createOptimizedDio(retryDelays: const [Duration.zero]);
    final adapter = _FlakyHttpAdapter();
    dio.httpClientAdapter = adapter;

    final response = await dio.get<Object?>('/posts/1');
    expect(response.statusCode, 200);
    expect(adapter.attempts, 3);
  });

  testWidgets(
    'Repeated push/pop of AddNoteDialog disposes controllers cleanly',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => const AddNoteDialog(),
                    ),
                    child: const Text('Buka Dialog'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      for (var i = 0; i < 5; i++) {
        await tester.tap(find.text('Buka Dialog'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Batal'));
        await tester.pumpAndSettle();
      }

      expect(find.text('Buka Dialog'), findsOneWidget);
    },
  );
}
