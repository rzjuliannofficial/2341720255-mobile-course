import 'package:_12_week_12_testing_quality_assurance/core/clock.dart';
import 'package:_12_week_12_testing_quality_assurance/core/failures.dart';
import 'package:_12_week_12_testing_quality_assurance/features/ai_assistant/domain/entities/ai_prompt_guard.dart';
import 'package:_12_week_12_testing_quality_assurance/features/ai_assistant/domain/entities/chat_message.dart';
import 'package:_12_week_12_testing_quality_assurance/features/ai_assistant/domain/repositories/ai_assistant_repository.dart';
import 'package:_12_week_12_testing_quality_assurance/features/ai_assistant/domain/usecases/send_ai_prompt.dart';
import 'package:_12_week_12_testing_quality_assurance/features/announcements/domain/entities/announcement.dart';
import 'package:_12_week_12_testing_quality_assurance/features/notes/domain/entities/note.dart';
import 'package:_12_week_12_testing_quality_assurance/features/notes/domain/entities/notes_query.dart';
import 'package:_12_week_12_testing_quality_assurance/features/notes/domain/repositories/note_repository.dart';
import 'package:_12_week_12_testing_quality_assurance/features/notes/domain/usecases/add_note.dart';
import 'package:_12_week_12_testing_quality_assurance/features/notes/domain/usecases/delete_note.dart';
import 'package:_12_week_12_testing_quality_assurance/features/notes/domain/usecases/get_notes.dart';
import 'package:_12_week_12_testing_quality_assurance/features/notes/domain/usecases/search_notes.dart';
import 'package:flutter_test/flutter_test.dart';

class _SpyNoteRepository implements NoteRepository {
  int addCalls = 0;
  int deleteCalls = 0;
  String? lastTitle;
  String? lastBody;

  @override
  Future<({Note? note, Failure? failure})> addNote({
    required String title,
    String body = '',
  }) async {
    addCalls++;
    lastTitle = title;
    lastBody = body;
    return (
      note: Note(
        id: 10,
        title: title,
        body: body,
        updatedAt: DateTime(2026, 5, 20, 9),
        dirty: true,
      ),
      failure: null,
    );
  }

  @override
  Future<({bool success, Failure? failure})> deleteNote(int id) async {
    deleteCalls++;
    return (success: true, failure: null);
  }

  @override
  Future<({List<Note> notes, Failure? failure})> fetchNotes() async =>
      (notes: const <Note>[], failure: null);

  @override
  Future<({List<Note> notes, bool hasMore, Failure? failure})> fetchNotesPage({
    required int limit,
    required int offset,
  }) async => (notes: const <Note>[], hasMore: false, failure: null);
}

class _SpyAiRepository implements AiAssistantRepository {
  String? lastSanitizedPrompt;
  int askCalls = 0;

  @override
  Future<({AiReply? reply, Failure? failure})> askAssistant({
    required String sanitizedPrompt,
    required String contextSummary,
    bool allowOfflineFallback = true,
  }) async {
    askCalls++;
    lastSanitizedPrompt = sanitizedPrompt;
    return (
      reply: const AiReply(
        text: 'Ringkasan siap digunakan.',
        source: AiReplySource.geminiApi,
      ),
      failure: null,
    );
  }
}

void main() {
  group('AddNote & DeleteNote Domain Rules', () {
    late _SpyNoteRepository repo;
    late AddNote addNote;
    late DeleteNote deleteNote;

    setUp(() {
      repo = _SpyNoteRepository();
      addNote = AddNote(repo);
      deleteNote = DeleteNote(repo);
    });

    test(
      'rejects blank and whitespace-only title without hitting repo',
      () async {
        final result = await addNote(title: '   \n\t  ', body: 'Isi');

        expect(result.note, isNull);
        expect(result.failure, isA<ValidationFailure>());
        expect(repo.addCalls, 0);
      },
    );

    test('accepts exact 100-character trimmed title boundary', () async {
      final exact100 = 'A' * 100;
      final result = await addNote(title: '  $exact100  ', body: '  Body  ');

      expect(result.failure, isNull);
      expect(result.note?.title, exact100);
      expect(result.note?.body, 'Body');
      expect(repo.addCalls, 1);
      expect(repo.lastTitle, exact100);
      expect(repo.lastBody, 'Body');
    });

    test('rejects 101-character title with ValidationFailure', () async {
      final overLimit = 'B' * 101;
      final result = await addNote(title: overLimit);

      expect(result.note, isNull);
      expect(result.failure, isA<ValidationFailure>());
      expect(repo.addCalls, 0);
    });

    test('DeleteNote rejects non-positive IDs (0 and -5)', () async {
      final zeroRes = await deleteNote(0);
      final negRes = await deleteNote(-5);

      expect(zeroRes.success, isFalse);
      expect(zeroRes.failure, isA<ValidationFailure>());
      expect(negRes.success, isFalse);
      expect(negRes.failure, isA<ValidationFailure>());
      expect(repo.deleteCalls, 0);
    });

    test('DeleteNote delegates positive ID to repository', () async {
      final res = await deleteNote(7);

      expect(res.success, isTrue);
      expect(res.failure, isNull);
      expect(repo.deleteCalls, 1);
    });
  });

  group('SearchNotes Filter & Sort Edge Cases', () {
    const search = SearchNotes();
    final sampleNotes = [
      Note(
        id: 1,
        title: 'Zebra Architecture',
        body: 'Catatan bersih',
        updatedAt: DateTime(2026, 5, 18, 10),
        dirty: false,
      ),
      Note(
        id: 2,
        title: 'alpha Riverpod',
        body: 'Perlu sinkronisasi',
        updatedAt: DateTime(2026, 5, 19, 12),
        dirty: true,
      ),
      Note(
        id: 3,
        title: 'Beta Testing',
        body: 'Cari lewat body FLUTTER',
        updatedAt: DateTime(2026, 5, 20, 8),
        dirty: false,
      ),
    ];

    test(
      'default query sorts newestFirst and preserves input immutability',
      () {
        final result = search(sampleNotes, const NotesQuery());

        expect(result.map((n) => n.id), [3, 2, 1]);
        expect(() => result.clear(), throwsUnsupportedError);
      },
    );

    test('case-insensitive search matches title and body with whitespace', () {
      final byBody = search(
        sampleNotes,
        const NotesQuery(query: '  flutter  '),
      );
      final byTitle = search(sampleNotes, const NotesQuery(query: 'ALPhA'));

      expect(byBody.single.id, 3);
      expect(byTitle.single.id, 2);
    });

    test('combines dirtyOnly filter and titleAsc sort deterministically', () {
      final syncedSorted = search(
        sampleNotes,
        const NotesQuery(
          syncFilter: NoteSyncFilter.syncedOnly,
          sortOrder: NoteSortOrder.titleAsc,
        ),
      );
      final dirtyOnly = search(
        sampleNotes,
        const NotesQuery(syncFilter: NoteSyncFilter.dirtyOnly),
      );

      expect(syncedSorted.map((n) => n.id), [3, 1]);
      expect(dirtyOnly.map((n) => n.id), [2]);
    });
  });

  group('AiPromptGuard & SendAiPrompt Boundaries', () {
    late _SpyAiRepository aiRepo;
    late SendAiPrompt sendAiPrompt;

    setUp(() {
      aiRepo = _SpyAiRepository();
      sendAiPrompt = SendAiPrompt(aiRepo);
    });

    test('rejects blank and >500 character prompts', () async {
      final emptyRes = await sendAiPrompt(
        rawPrompt: '   ',
        requestsUsedToday: 0,
      );
      final longRes = await sendAiPrompt(
        rawPrompt: 'X' * 501,
        requestsUsedToday: 0,
      );

      expect(emptyRes.failure, isA<ValidationFailure>());
      expect(longRes.failure, isA<ValidationFailure>());
      expect(aiRepo.askCalls, 0);
    });

    test('enforces daily quota boundary (19 allowed, 20 rejected)', () async {
      final allowed = await sendAiPrompt(
        rawPrompt: 'Ringkas catatan hari ini',
        requestsUsedToday: 19,
      );
      final blocked = await sendAiPrompt(
        rawPrompt: 'Ringkas catatan hari ini',
        requestsUsedToday: 20,
      );

      expect(allowed.failure, isNull);
      expect(allowed.reply, isNotNull);
      expect(blocked.reply, isNull);
      expect(blocked.failure, isA<ValidationFailure>());
      expect(aiRepo.askCalls, 1);
    });

    test('redacts NIK, phone, email, and API key before repository call', () async {
      const raw =
          'NIK 3573011234567890 HP 081234567890 email mhs@polinema.ac.id AIzaSyDummyKey1234567890ABCD';
      final result = await sendAiPrompt(rawPrompt: raw, requestsUsedToday: 0);

      expect(result.failure, isNull);
      expect(result.redactedTypes, ['NIK', 'Telepon', 'Email', 'API Key']);
      expect(result.sanitizedPrompt, isNot(contains('3573011234567890')));
      expect(result.sanitizedPrompt, isNot(contains('081234567890')));
      expect(result.sanitizedPrompt, isNot(contains('mhs@polinema.ac.id')));
      expect(aiRepo.lastSanitizedPrompt, result.sanitizedPrompt);
      expect(result.reply?.hadRedactedPii, isTrue);
      expect(AiPromptGuard.systemPrompt, contains('Bahasa Indonesia'));
      expect(FixedClock(DateTime(2026)).now(), DateTime(2026));
    });
  });

  group('Domain Entity Value Equality & GetNotes', () {
    test(
      'Note and Announcement implement value equality and copyWith',
      () async {
        final t = DateTime(2026, 5, 20);
        final n1 = Note(id: 1, title: 'Judul', body: 'Isi', updatedAt: t);
        final n2 = n1.copyWith(dirty: true);
        final a1 = Announcement(
          id: 1,
          title: 'Info',
          content: 'Isi',
          category: 'Umum',
          publishedAt: t,
        );
        final a2 = Announcement(
          id: 1,
          title: 'Info',
          content: 'Isi',
          category: 'Umum',
          publishedAt: t,
        );

        expect(n1, Note(id: 1, title: 'Judul', body: 'Isi', updatedAt: t));
        expect(n1 == n2, isFalse);
        expect(n2.hashCode, isNot(n1.hashCode));
        expect(n2.toString(), contains('Judul'));
        expect(a1, a2);
        expect(a1.hashCode, a2.hashCode);

        final repo = _SpyNoteRepository();
        final fetched = await GetNotes(repo).call();
        expect(fetched.notes, isEmpty);
      },
    );
  });
}
