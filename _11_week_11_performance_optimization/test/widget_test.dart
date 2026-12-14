import 'package:_11_week_11_performance_optimization/core/clock.dart';
import 'package:_11_week_11_performance_optimization/core/failures.dart';
import 'package:_11_week_11_performance_optimization/core/theme/app_theme.dart';
import 'package:_11_week_11_performance_optimization/features/announcements/domain/entities/announcement.dart';
import 'package:_11_week_11_performance_optimization/features/announcements/domain/repositories/announcement_repository.dart';
import 'package:_11_week_11_performance_optimization/features/announcements/presentation/pages/announcements_page.dart';
import 'package:_11_week_11_performance_optimization/features/announcements/presentation/providers/announcements_providers.dart';
import 'package:_11_week_11_performance_optimization/features/audit/presentation/pages/audit_page.dart';
import 'package:_11_week_11_performance_optimization/features/notes/domain/entities/note.dart';
import 'package:_11_week_11_performance_optimization/features/notes/domain/repositories/note_repository.dart';
import 'package:_11_week_11_performance_optimization/features/notes/presentation/pages/notes_page.dart';
import 'package:_11_week_11_performance_optimization/features/notes/presentation/providers/notes_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class StubNoteRepository implements NoteRepository {
  StubNoteRepository({this.notes = const []});

  final List<Note> notes;

  @override
  Future<({List<Note> notes, Failure? failure})> fetchNotes() async =>
      (notes: notes, failure: null);

  @override
  Future<({List<Note> notes, bool hasMore, Failure? failure})> fetchNotesPage({
    required int limit,
    required int offset,
  }) async {
    final slice = notes.skip(offset).take(limit).toList();
    return (
      notes: slice,
      hasMore: offset + limit < notes.length,
      failure: null,
    );
  }

  @override
  Future<({Note? note, Failure? failure})> addNote({
    required String title,
    String body = '',
  }) async => (
    note: Note(
      id: notes.length + 1,
      title: title,
      body: body,
      updatedAt: DateTime(2026, 10, 26),
      dirty: true,
    ),
    failure: null,
  );

  @override
  Future<({bool success, Failure? failure})> deleteNote(int id) async =>
      (success: true, failure: null);
}

class StubAnnouncementRepository implements AnnouncementRepository {
  @override
  Future<({List<Announcement> announcements, Failure? failure})>
  fetchAnnouncements({String? category}) async {
    return (
      announcements: [
        Announcement(
          id: 1,
          title: 'Optimasi SWR Cache Kampus',
          content: 'Cache tampil seketika sebelum network refresh.',
          category: 'Akademik',
          publishedAt: DateTime(2026, 10, 26, 9, 0),
          isUrgent: true,
        ),
      ],
      failure: null,
    );
  }

  @override
  Stream<
    ({List<Announcement> announcements, bool isFromCache, Failure? failure})
  >
  watchAnnouncements({String? category}) async* {
    final res = await fetchAnnouncements(category: category);
    yield (
      announcements: res.announcements,
      isFromCache: true,
      failure: res.failure,
    );
  }

  @override
  Future<({Announcement? announcement, Failure? failure})> getAnnouncementById(
    int id,
  ) async => (announcement: null, failure: null);
}

void main() {
  final fixedClock = FixedClock(DateTime(2026, 10, 26, 12, 0));

  testWidgets(
    'NotesPage loads paginated batch and triggers loadMore on scroll',
    (tester) async {
      final manyNotes = List.generate(
        35,
        (i) => Note(
          id: i + 1,
          title: 'Catatan Optimasi #${i + 1}',
          body: 'Item terpaginasi pada batch SQLite.',
          updatedAt: DateTime(2026, 10, 26, 12).subtract(Duration(minutes: i)),
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appClockProvider.overrideWithValue(fixedClock),
            noteRepositoryProvider.overrideWithValue(
              StubNoteRepository(notes: manyNotes),
            ),
          ],
          child: const MaterialApp(home: NotesPage()),
        ),
      );
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(NotesPage)),
      );
      expect(container.read(notesNotifierProvider).value?.items.length, 20);
      expect(container.read(notesNotifierProvider).value?.hasMore, isTrue);

      await tester.drag(find.byType(ListView), const Offset(0, -3500));
      await tester.pumpAndSettle();

      expect(container.read(notesNotifierProvider).value?.items.length, 35);
      expect(container.read(notesNotifierProvider).value?.hasMore, isFalse);
    },
  );

  testWidgets('AnnouncementsPage displays SWR announcement stream', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appClockProvider.overrideWithValue(fixedClock),
          announcementRepositoryProvider.overrideWithValue(
            StubAnnouncementRepository(),
          ),
        ],
        child: const MaterialApp(home: AnnouncementsPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Optimasi SWR Cache Kampus'), findsOneWidget);
  });

  testWidgets('AuditPage renders live performance telemetry and checks', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: AuditPage())),
    );
    await tester.pumpAndSettle();

    expect(find.text('Performance & Audit'), findsOneWidget);
    expect(find.text('1. Telemetri Runtime Aplikasi'), findsOneWidget);
    expect(find.text('Rebuild NotesPage'), findsOneWidget);
  });

  test('ThemeModeNotifier toggles cleanly', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(themeModeProvider), ThemeMode.light);
    container.read(themeModeProvider.notifier).toggle();
    expect(container.read(themeModeProvider), ThemeMode.dark);
  });
}
