import 'dart:convert';

import 'package:_15_week_15_secure_mobile_development/core/clock.dart';
import 'package:_15_week_15_secure_mobile_development/core/failures.dart';
import 'package:_15_week_15_secure_mobile_development/features/ai_assistant/data/datasources/ai_local_cache_source.dart';
import 'package:_15_week_15_secure_mobile_development/features/ai_assistant/data/datasources/gemini_remote_source.dart';
import 'package:_15_week_15_secure_mobile_development/features/ai_assistant/data/repositories/ai_assistant_repository_impl.dart';
import 'package:_15_week_15_secure_mobile_development/features/ai_assistant/domain/entities/chat_message.dart';
import 'package:_15_week_15_secure_mobile_development/features/ai_assistant/domain/repositories/ai_assistant_repository.dart';
import 'package:_15_week_15_secure_mobile_development/features/announcements/data/datasources/announcements_local_cache.dart';
import 'package:_15_week_15_secure_mobile_development/features/announcements/data/datasources/announcements_remote_source.dart';
import 'package:_15_week_15_secure_mobile_development/features/announcements/data/models/announcement_model.dart';
import 'package:_15_week_15_secure_mobile_development/features/announcements/data/repositories/announcement_repository_impl.dart';
import 'package:_15_week_15_secure_mobile_development/features/announcements/domain/entities/announcement.dart';
import 'package:_15_week_15_secure_mobile_development/features/announcements/domain/usecases/get_announcements.dart';
import 'package:_15_week_15_secure_mobile_development/features/notes/data/datasources/database_helper.dart';
import 'package:_15_week_15_secure_mobile_development/features/notes/data/repositories/note_repository_impl.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeFailingAnnouncementsRemote implements AnnouncementsRemoteSource {
  const _FakeFailingAnnouncementsRemote({required this.failure});
  final Failure failure;

  @override
  Future<List<AnnouncementModel>> getAnnouncements() async => throw failure;
}

class _FakeSuccessAnnouncementsRemote implements AnnouncementsRemoteSource {
  const _FakeSuccessAnnouncementsRemote(this.items);
  final List<AnnouncementModel> items;

  @override
  Future<List<AnnouncementModel>> getAnnouncements() async => items;
}

class _MemoryApiKeyVault implements ApiKeyVault {
  String? _stored;
  _MemoryApiKeyVault([this._stored]);

  @override
  Future<void> clearApiKey() async => _stored = null;

  @override
  Future<String?> readApiKey() async => _stored;

  @override
  Future<void> saveApiKey(String apiKey) async => _stored = apiKey;
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  Future<Database> openMemoryDb() async {
    return databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 3, onCreate: createNotesSchema),
    );
  }

  group('SQLite NoteRepositoryImpl & AI Cache Integration', () {
    late Database db;
    late NoteRepositoryImpl noteRepo;
    final clock = FixedClock(DateTime(2026, 5, 20, 14, 0));

    setUp(() async {
      db = await openMemoryDb();
      noteRepo = NoteRepositoryImpl(openDb: () async => db, clock: clock);
    });

    tearDown(() async {
      await db.close();
    });

    test(
      'persists notes, paginates cleanly with LIMIT/OFFSET, and deletes',
      () async {
        for (var i = 1; i <= 5; i++) {
          final added = await noteRepo.addNote(
            title: 'Catatan $i',
            body: 'Detail $i',
          );
          expect(added.failure, isNull);
          expect(added.note?.id, i);
        }

        final page1 = await noteRepo.fetchNotesPage(limit: 3, offset: 0);
        final page2 = await noteRepo.fetchNotesPage(limit: 3, offset: 3);

        expect(page1.notes.length, 3);
        expect(page1.hasMore, isTrue);
        expect(page2.notes.length, 2);
        expect(page2.hasMore, isFalse);

        final deleted = await noteRepo.deleteNote(1);
        final missing = await noteRepo.deleteNote(999);
        final remaining = await noteRepo.fetchNotes();

        expect(deleted.success, isTrue);
        expect(missing.success, isFalse);
        expect(missing.failure, isA<LocalFailure>());
        expect(remaining.notes.length, 4);
      },
    );

    test(
      'AiAssistantRepositoryImpl hits cache on second identical query',
      () async {
        var httpCalls = 0;
        final mockHttp = MockClient((request) async {
          httpCalls++;
          return http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {'text': 'Ringkasan akademik dari Gemini.'},
                    ],
                  },
                },
              ],
            }),
            200,
          );
        });

        final repo = AiAssistantRepositoryImpl(
          apiKeyVault: _MemoryApiKeyVault('AIzaSyValidTestKey1234567890'),
          cacheStore: AiLocalCacheSource(openDb: () async => db, clock: clock),
          remoteGateway: GeminiRemoteSource(client: mockHttp),
        );

        final first = await repo.askAssistant(
          sanitizedPrompt: 'Ringkas catatan kuliah',
          contextSummary: 'Catatan: Flutter Week 12',
        );
        final second = await repo.askAssistant(
          sanitizedPrompt: '  ringkas catatan kuliah ',
          contextSummary: 'Catatan: Flutter Week 12',
        );

        expect(httpCalls, 1);
        expect(first.reply?.source, AiReplySource.geminiApi);
        expect(second.reply?.source, AiReplySource.localCache);
        expect(second.reply?.text, 'Ringkasan akademik dari Gemini.');
      },
    );

    test(
      'GeminiRemoteSource maps HTTP 429 and 401 to typed ServerFailure',
      () async {
        final rateLimitClient = MockClient(
          (_) async => http.Response('Too many', 429),
        );
        final authClient = MockClient(
          (_) async => http.Response('Unauthorized', 401),
        );

        await expectLater(
          () =>
              GeminiRemoteSource(client: rateLimitClient)
                  .generateReply(apiKey: 'k', prompt: 'p', contextSummary: ''),
          throwsA(isA<ServerFailure>()),
        );

        await expectLater(
          () =>
              GeminiRemoteSource(client: authClient)
                  .generateReply(apiKey: 'k', prompt: 'p', contextSummary: ''),
          throwsA(isA<ServerFailure>()),
        );
      },
    );
  });

  group('AnnouncementRepositoryImpl SWR & Error Propagation', () {
    late Database db;
    late SqliteAnnouncementsCache cache;
    final clock = FixedClock(DateTime(2026, 5, 20, 10, 0));

    setUp(() async {
      db = await openMemoryDb();
      cache = SqliteAnnouncementsCache(openDb: () async => db, clock: clock);
    });

    tearDown(() async {
      await db.close();
    });

    test(
      'propagates NetworkFailure instead of masking empty cache as success',
      () async {
        final repo = AnnouncementRepositoryImpl(
          remoteSource: const _FakeFailingAnnouncementsRemote(
            failure: NetworkFailure('Koneksi kampus terputus.'),
          ),
          localCache: cache,
        );

        final events = await repo.watchAnnouncements().toList();
        final fetchRes = await repo.fetchAnnouncements();

        expect(events.single.failure, isA<NetworkFailure>());
        expect(events.single.announcements, isEmpty);
        expect(fetchRes.failure, isA<NetworkFailure>());
        expect(fetchRes.announcements, isEmpty);
      },
    );

    test('watchAnnouncements yields stale cache immediately then fresh network data', () async {
      final stale = [
        AnnouncementModel(
          id: 1,
          title: 'Cache Lama',
          content: 'Info cache',
          category: 'Akademik',
          publishedAt: DateTime(2026, 5, 19),
        ),
      ];
      await cache.writeCached(stale);

      final fresh = [
        AnnouncementModel(
          id: 2,
          title: 'Pengumuman Terbaru',
          content: 'Info baru',
          category: 'Akademik',
          publishedAt: DateTime(2026, 5, 20),
        ),
        AnnouncementModel(
          id: 3,
          title: 'Info Beasiswa',
          content: 'Daftar sekarang',
          category: 'Beasiswa',
          publishedAt: DateTime(2026, 5, 18),
        ),
      ];

      final repo = AnnouncementRepositoryImpl(
        remoteSource: _FakeSuccessAnnouncementsRemote(fresh),
        localCache: cache,
      );

      final events = await repo
          .watchAnnouncements(category: 'Akademik')
          .toList();

      expect(events.length, 2);
      expect(events[0].isFromCache, isTrue);
      expect(events[0].announcements.map((a) => a.title), ['Cache Lama']);
      expect(events[1].isFromCache, isFalse);
      expect(events[1].announcements.map((a) => a.title), [
        'Pengumuman Terbaru',
      ]);
      expect(events[1].announcements.single, isA<Announcement>());

      final getAnnouncements = GetAnnouncements(repo);
      final byUseCase = await getAnnouncements(category: 'Beasiswa');
      expect(byUseCase.announcements.single.title, 'Info Beasiswa');
    });

    test('AiAssistantRepositoryImpl uses offline fallback or throws when disallowed', () async {
      final failingClient = MockClient(
        (_) async => http.Response('Service down', 503),
      );
      final emptyDb = await openMemoryDb();
      addTearDown(emptyDb.close);

      final repo = AiAssistantRepositoryImpl(
        apiKeyVault: _MemoryApiKeyVault(),
        cacheStore: AiLocalCacheSource(
          openDb: () async => emptyDb,
          clock: clock,
        ),
        remoteGateway: GeminiRemoteSource(client: failingClient),
      );

      final disallowed = await repo.askAssistant(
        sanitizedPrompt: 'Ringkas catatan',
        contextSummary: '',
        allowOfflineFallback: false,
      );
      expect(disallowed.failure, isA<ValidationFailure>());

      final offline = await repo.askAssistant(
        sanitizedPrompt: 'Ringkas catatan',
        contextSummary: 'Catatan: Arsitektur',
        allowOfflineFallback: true,
      );
      expect(offline.reply?.source, AiReplySource.offlineFallback);

      final remoteItems = await MockAnnouncementsRemoteSource(clock: clock)
          .getAnnouncements();
      expect(remoteItems.length, 4);
    });
  });
}
