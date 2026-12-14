import 'package:_15_week_15_secure_mobile_development/core/failures.dart';
import 'package:_15_week_15_secure_mobile_development/features/ai_assistant/domain/entities/chat_message.dart';
import 'package:_15_week_15_secure_mobile_development/features/ai_assistant/domain/repositories/ai_assistant_repository.dart';
import 'package:_15_week_15_secure_mobile_development/features/ai_assistant/domain/usecases/send_ai_prompt.dart';
import 'package:_15_week_15_secure_mobile_development/features/announcements/data/datasources/announcements_local_cache.dart';
import 'package:_15_week_15_secure_mobile_development/features/announcements/data/datasources/announcements_remote_source.dart';
import 'package:_15_week_15_secure_mobile_development/features/announcements/data/models/announcement_model.dart';
import 'package:_15_week_15_secure_mobile_development/features/announcements/data/repositories/announcement_repository_impl.dart';
import 'package:_15_week_15_secure_mobile_development/features/notes/data/datasources/database_helper.dart';
import 'package:_15_week_15_secure_mobile_development/features/notes/domain/entities/note.dart';
import 'package:_15_week_15_secure_mobile_development/features/notes/domain/entities/notes_query.dart';
import 'package:_15_week_15_secure_mobile_development/features/notes/domain/usecases/search_notes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _CapturingAiRepo implements AiAssistantRepository {
  String capturedPrompt = '';

  @override
  Future<({AiReply? reply, Failure? failure})> askAssistant({
    required String sanitizedPrompt,
    required String contextSummary,
    bool allowOfflineFallback = true,
  }) async {
    capturedPrompt = sanitizedPrompt;
    return (
      reply: const AiReply(text: 'OK', source: AiReplySource.geminiApi),
      failure: null,
    );
  }
}

class _ThrowingRemoteSource implements AnnouncementsRemoteSource {
  @override
  Future<List<AnnouncementModel>> getAnnouncements() async =>
      throw const ServerFailure('503 Service Unavailable');
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('Regression Guards (Bug Fixes Permanently Locked)', () {
    test('BUG-01: search with leading/trailing spaces and mixed case still matches', () {
      const search = SearchNotes();
      final notes = [
        Note(
          id: 1,
          title: 'Clean Architecture',
          body: 'Pemisahan layer domain dan data',
          updatedAt: DateTime(2026, 5, 20),
        ),
      ];

      // Previously, untrimmed mixed-case queries missed exact matches.
      final hits = search(notes, const NotesQuery(query: '   CLEAN   '));
      expect(hits.length, 1);
    });

    test('BUG-02: remote failure with empty local cache never silently becomes success', () async {
      final db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 3, onCreate: createNotesSchema),
      );
      addTearDown(db.close);

      final repo = AnnouncementRepositoryImpl(
        remoteSource: _ThrowingRemoteSource(),
        localCache: SqliteAnnouncementsCache(openDb: () async => db),
      );

      final res = await repo.fetchAnnouncements();
      expect(res.failure, isA<ServerFailure>());
      expect(res.failure?.message, contains('503'));
    });

    test('BUG-03: SendAiPrompt never passes unredacted phone numbers or NIK to network layer', () async {
      final spy = _CapturingAiRepo();
      final useCase = SendAiPrompt(spy);

      await useCase(
        rawPrompt: 'Hubungi 081999888777 atau NIK 3573012345678901',
        requestsUsedToday: 0,
      );

      expect(spy.capturedPrompt, isNot(contains('081999888777')));
      expect(spy.capturedPrompt, isNot(contains('3573012345678901')));
      expect(spy.capturedPrompt, contains('[TELEPON_DISAMARKAN]'));
      expect(spy.capturedPrompt, contains('[NIK_DISAMARKAN]'));
    });
  });
}
