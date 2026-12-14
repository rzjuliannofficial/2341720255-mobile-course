import 'dart:async';

import 'package:_15_week_15_secure_mobile_development/core/clock.dart';
import 'package:_15_week_15_secure_mobile_development/core/failures.dart';
import 'package:_15_week_15_secure_mobile_development/core/theme/app_theme.dart';
import 'package:_15_week_15_secure_mobile_development/features/ai_assistant/domain/entities/chat_message.dart';
import 'package:_15_week_15_secure_mobile_development/features/ai_assistant/domain/repositories/ai_assistant_repository.dart';
import 'package:_15_week_15_secure_mobile_development/features/ai_assistant/presentation/providers/ai_assistant_providers.dart';
import 'package:_15_week_15_secure_mobile_development/features/announcements/domain/entities/announcement.dart';
import 'package:_15_week_15_secure_mobile_development/features/announcements/domain/repositories/announcement_repository.dart';
import 'package:_15_week_15_secure_mobile_development/features/announcements/presentation/providers/announcements_providers.dart';
import 'package:_15_week_15_secure_mobile_development/features/notes/domain/entities/note.dart';
import 'package:_15_week_15_secure_mobile_development/features/notes/domain/entities/notes_query.dart';
import 'package:_15_week_15_secure_mobile_development/features/notes/domain/repositories/note_repository.dart';
import 'package:_15_week_15_secure_mobile_development/features/notes/presentation/providers/notes_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeNoteRepository implements NoteRepository {
  final List<Note> items = [];
  Failure? nextFailure;
  int _nextId = 1;

  @override
  Future<({Note? note, Failure? failure})> addNote({
    required String title,
    String body = '',
  }) async {
    if (nextFailure != null) return (note: null, failure: nextFailure);
    final created = Note(
      id: _nextId++,
      title: title,
      body: body,
      updatedAt: DateTime(2026, 5, 20, 12).add(Duration(minutes: _nextId)),
      dirty: true,
    );
    items.insert(0, created);
    return (note: created, failure: null);
  }

  @override
  Future<({bool success, Failure? failure})> deleteNote(int id) async {
    if (nextFailure != null) return (success: false, failure: nextFailure);
    items.removeWhere((n) => n.id == id);
    return (success: true, failure: null);
  }

  @override
  Future<({List<Note> notes, Failure? failure})> fetchNotes() async {
    if (nextFailure != null) {
      return (notes: const <Note>[], failure: nextFailure);
    }
    return (notes: List<Note>.unmodifiable(items), failure: null);
  }

  @override
  Future<({List<Note> notes, bool hasMore, Failure? failure})> fetchNotesPage({
    required int limit,
    required int offset,
  }) async {
    if (nextFailure != null) {
      return (notes: const <Note>[], hasMore: false, failure: nextFailure);
    }
    final slice = items.skip(offset).take(limit).toList();
    final hasMore = offset + limit < items.length;
    return (notes: slice, hasMore: hasMore, failure: null);
  }
}

class _FakeAnnouncementRepository implements AnnouncementRepository {
  Failure? failure;
  final List<Announcement> items = [
    Announcement(
      id: 1,
      title: 'UAS Semester Genap',
      content: 'Dilaksanakan pekan depan.',
      category: 'Akademik',
      publishedAt: DateTime(2026, 5, 20, 9),
      isUrgent: true,
    ),
    Announcement(
      id: 2,
      title: 'Beasiswa JTI',
      content: 'Terbuka hingga Jumat.',
      category: 'Beasiswa',
      publishedAt: DateTime(2026, 5, 19, 9),
    ),
  ];

  @override
  Future<({List<Announcement> announcements, Failure? failure})>
  fetchAnnouncements({String? category}) async {
    if (failure != null) {
      return (announcements: const <Announcement>[], failure: failure);
    }
    return (announcements: items, failure: null);
  }

  @override
  Future<({Announcement? announcement, Failure? failure})> getAnnouncementById(
    int id,
  ) async => (announcement: items.firstOrNull, failure: null);

  @override
  Stream<
    ({List<Announcement> announcements, bool isFromCache, Failure? failure})
  >
  watchAnnouncements({String? category}) async* {
    if (failure != null) {
      yield (
        announcements: const <Announcement>[],
        isFromCache: false,
        failure: failure,
      );
      return;
    }
    final filtered = category == null || category == 'Semua'
        ? items
        : items.where((a) => a.category == category).toList();
    yield (announcements: filtered, isFromCache: false, failure: null);
  }
}

class _FakeVault implements ApiKeyVault {
  String? key;
  @override
  Future<void> clearApiKey() async => key = null;
  @override
  Future<String?> readApiKey() async => key;
  @override
  Future<void> saveApiKey(String apiKey) async => key = apiKey;
}

class _FakeAiRepository implements AiAssistantRepository {
  @override
  Future<({AiReply? reply, Failure? failure})> askAssistant({
    required String sanitizedPrompt,
    required String contextSummary,
    bool allowOfflineFallback = true,
  }) async {
    return (
      reply: AiReply(
        text: 'Jawaban untuk: $sanitizedPrompt',
        source: AiReplySource.geminiApi,
      ),
      failure: null,
    );
  }
}

void main() {
  group('Riverpod NotesNotifier & Query Providers (Headless)', () {
    test('paginates loadMore, filters via filteredNotesProvider, and handles error', () async {
      final repo = _FakeNoteRepository();
      for (var i = 1; i <= 25; i++) {
        await repo.addNote(title: 'Materi $i', body: 'Pembahasan $i');
      }

      final container = ProviderContainer(
        overrides: [
          appClockProvider.overrideWithValue(FixedClock(DateTime(2026, 5, 20))),
          noteRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);

      final page1 = await container.read(notesNotifierProvider.future);
      expect(page1.items.length, 20);
      expect(page1.hasMore, isTrue);

      await container.read(notesNotifierProvider.notifier).loadMore();
      final afterLoadMore = container.read(notesNotifierProvider).requireValue;
      expect(afterLoadMore.items.length, 25);
      expect(afterLoadMore.hasMore, isFalse);

      container.read(notesQueryProvider.notifier).setQuery('Materi 25');
      container
          .read(notesQueryProvider.notifier)
          .setSortOrder(NoteSortOrder.titleAsc);
      final filtered = container.read(filteredNotesProvider).requireValue;
      expect(filtered.single.title, 'Materi 25');

      repo.nextFailure = const LocalFailure('Disk penuh');
      await container.read(notesNotifierProvider.notifier).refresh();
      expect(container.read(notesNotifierProvider).hasError, isTrue);
    });
  });

  group('AnnouncementsNotifier, AiChatNotifier & ThemeModeNotifier', () {
    test(
      'AnnouncementsNotifier switches category and emits Failure on error',
      () async {
        final announcementRepo = _FakeAnnouncementRepository();
        final container = ProviderContainer(
          overrides: [
            announcementRepositoryProvider.overrideWithValue(announcementRepo),
          ],
        );
        addTearDown(container.dispose);

        final errors = <Object>[];
        final errorCompleter = Completer<Object>();
        final sub = container.listen(announcementsNotifierProvider, (_, next) {
          if (next.hasError && next.error != null) {
            errors.add(next.error!);
            if (!errorCompleter.isCompleted) {
              errorCompleter.complete(next.error!);
            }
          }
        }, fireImmediately: true);
        addTearDown(sub.close);

        final all = await container.read(announcementsNotifierProvider.future);
        expect(all.length, 2);

        container.read(selectedCategoryProvider.notifier).select('Beasiswa');
        final scholarship = await container.read(
          announcementsNotifierProvider.future,
        );
        expect(scholarship.single.title, 'Beasiswa JTI');

        announcementRepo.failure = const NetworkFailure('Server offline');
        await container.read(announcementsNotifierProvider.notifier).refresh();
        final caught = await errorCompleter.future.timeout(
          const Duration(seconds: 3),
        );
        expect(caught, isA<NetworkFailure>());
        expect(errors, isNotEmpty);
      },
    );

    test(
      'AiChatNotifier updates messages, increments quota, and toggles theme',
      () async {
        final container = ProviderContainer(
          overrides: [
            appClockProvider.overrideWithValue(
              FixedClock(DateTime(2026, 5, 20)),
            ),
            aiStreamChunkDelayProvider.overrideWithValue(Duration.zero),
            apiKeyVaultProvider.overrideWithValue(_FakeVault()),
            aiAssistantRepositoryProvider.overrideWithValue(
              _FakeAiRepository(),
            ),
            announcementRepositoryProvider.overrideWithValue(
              _FakeAnnouncementRepository(),
            ),
            noteRepositoryProvider.overrideWithValue(_FakeNoteRepository()),
          ],
        );
        addTearDown(container.dispose);

        final notifier = container.read(aiChatNotifierProvider.notifier);
        await notifier.saveApiKey('AIzaSyFakeKey');
        expect(container.read(aiChatNotifierProvider).hasApiKey, isTrue);

        await notifier.sendMessage('Ringkas jadwal NIK 3573011234567890');
        final chat = container.read(aiChatNotifierProvider);
        expect(chat.requestsToday, 1);
        expect(chat.messages.length, 2);
        expect(chat.messages.first.text, isNot(contains('3573011234567890')));
        expect(chat.messages.last.text, contains('Jawaban untuk:'));

        container.read(themeModeProvider.notifier).toggle();
        expect(container.read(themeModeProvider).name, 'dark');
      },
    );
  });
}
