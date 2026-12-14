import 'dart:async';

import 'package:_12_week_12_testing_quality_assurance/core/clock.dart';
import 'package:_12_week_12_testing_quality_assurance/core/failures.dart';
import 'package:_12_week_12_testing_quality_assurance/core/theme/app_theme.dart';
import 'package:_12_week_12_testing_quality_assurance/features/notes/domain/entities/note.dart';
import 'package:_12_week_12_testing_quality_assurance/features/notes/domain/repositories/note_repository.dart';
import 'package:_12_week_12_testing_quality_assurance/features/notes/presentation/pages/notes_page.dart';
import 'package:_12_week_12_testing_quality_assurance/features/notes/presentation/providers/notes_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _WidgetFakeNoteRepository implements NoteRepository {
  _WidgetFakeNoteRepository({this.initialNotes = const []}) {
    _items.addAll(initialNotes);
    for (final n in initialNotes) {
      if ((n.id ?? 0) >= _nextId) _nextId = (n.id ?? 0) + 1;
    }
  }

  final List<Note> initialNotes;
  final List<Note> _items = [];
  Failure? failureToThrow;
  Completer<void>? gate;
  int _nextId = 1;

  @override
  Future<({Note? note, Failure? failure})> addNote({
    required String title,
    String body = '',
  }) async {
    final created = Note(
      id: _nextId++,
      title: title,
      body: body,
      updatedAt: DateTime(2026, 5, 20, 12, 0),
      dirty: true,
    );
    _items.insert(0, created);
    return (note: created, failure: null);
  }

  @override
  Future<({bool success, Failure? failure})> deleteNote(int id) async {
    _items.removeWhere((n) => n.id == id);
    return (success: true, failure: null);
  }

  @override
  Future<({List<Note> notes, Failure? failure})> fetchNotes() async {
    if (failureToThrow != null) {
      return (notes: const <Note>[], failure: failureToThrow);
    }
    return (notes: List<Note>.unmodifiable(_items), failure: null);
  }

  @override
  Future<({List<Note> notes, bool hasMore, Failure? failure})> fetchNotesPage({
    required int limit,
    required int offset,
  }) async {
    if (gate != null && !gate!.isCompleted) {
      await gate!.future;
    }
    if (failureToThrow != null) {
      return (notes: const <Note>[], hasMore: false, failure: failureToThrow);
    }
    final slice = _items.skip(offset).take(limit).toList();
    return (
      notes: slice,
      hasMore: offset + limit < _items.length,
      failure: null,
    );
  }
}

Widget _wrapNotesApp(_WidgetFakeNoteRepository repo) {
  return ProviderScope(
    overrides: [
      appClockProvider.overrideWithValue(FixedClock(DateTime(2026, 5, 20, 12))),
      noteRepositoryProvider.overrideWithValue(repo),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: const NotesPage(),
    ),
  );
}

void main() {
  group('NotesPage UI States (Loading, Empty, Error & Retry)', () {
    testWidgets('renders loading spinner first then empty state on 0 notes', (
      tester,
    ) async {
      final gate = Completer<void>();
      final repo = _WidgetFakeNoteRepository()..gate = gate;

      await tester.pumpWidget(_wrapNotesApp(repo));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        find.text('Memuat halaman catatan secara lazy...'),
        findsOneWidget,
      );

      gate.complete();
      await tester.pumpAndSettle();

      expect(find.text('Belum ada catatan.'), findsOneWidget);
      expect(find.byKey(const Key('add-note-fab')), findsOneWidget);
    });

    testWidgets('renders Failure message on error and recovers on Retry tap', (
      tester,
    ) async {
      final repo = _WidgetFakeNoteRepository(
        initialNotes: [
          Note(
            id: 1,
            title: 'Catatan Pulih',
            body: 'Berhasil dipulihkan',
            updatedAt: DateTime(2026, 5, 20, 11),
          ),
        ],
      )..failureToThrow = const LocalFailure('Database lokal korup.');

      await tester.pumpWidget(_wrapNotesApp(repo));
      await tester.pumpAndSettle();

      expect(find.text('Gagal Memuat Catatan'), findsOneWidget);
      expect(find.text('Database lokal korup.'), findsOneWidget);

      repo.failureToThrow = null;
      await tester.tap(find.byKey(const Key('retry-notes-button')));
      await tester.pumpAndSettle();

      expect(find.text('Catatan Pulih'), findsOneWidget);
    });
  });

  group('NotesPage Interactions (Validation, Search, EmptyReset, Delete)', () {
    testWidgets(
      'shows validation error on blank submit, then adds and deletes note',
      (tester) async {
        final repo = _WidgetFakeNoteRepository();
        await tester.pumpWidget(_wrapNotesApp(repo));
        await tester.pumpAndSettle();

        // Open AddNoteDialog
        await tester.tap(find.byKey(const Key('add-note-fab')));
        await tester.pumpAndSettle();

        // Trigger blank validation error
        await tester.tap(find.byKey(const Key('save-note-button')));
        await tester.pumpAndSettle();
        expect(find.text('Judul tidak boleh kosong'), findsOneWidget);

        // Enter valid data and save
        await tester.enterText(
          find.byKey(const Key('note-title-field')),
          'Belajar Testing Week 12',
        );
        await tester.enterText(
          find.byKey(const Key('note-body-field')),
          'Arrange Act Assert lengkap',
        );
        await tester.tap(find.byKey(const Key('save-note-button')));
        await tester.pumpAndSettle();

        expect(find.text('Belajar Testing Week 12'), findsOneWidget);

        // Search non-existent keyword -> EmptySearchState -> Reset Pencarian
        await tester.enterText(
          find.byKey(const Key('notes-search-field')),
          'tidak-ditemukan-xyz',
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('reset-search-button')), findsOneWidget);

        await tester.tap(find.byKey(const Key('reset-search-button')));
        await tester.pumpAndSettle();
        expect(find.text('Belajar Testing Week 12'), findsOneWidget);

        // Tap delete icon -> confirm dialog -> verify deleted
        await tester.tap(find.byKey(const Key('delete-note-1')));
        await tester.pumpAndSettle();
        expect(find.text('Hapus Catatan?'), findsOneWidget);

        await tester.tap(find.byKey(const Key('confirm-delete-button')));
        await tester.pumpAndSettle();

        expect(find.text('Belajar Testing Week 12'), findsNothing);
        expect(find.text('Belum ada catatan.'), findsOneWidget);
      },
    );

    testWidgets('opening and cancelling AddNoteDialog 5x disposes cleanly', (
      tester,
    ) async {
      final repo = _WidgetFakeNoteRepository();
      await tester.pumpWidget(_wrapNotesApp(repo));
      await tester.pumpAndSettle();

      for (var i = 0; i < 5; i++) {
        await tester.tap(find.byKey(const Key('add-note-fab')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('note-title-field')),
          'Draft $i',
        );
        await tester.tap(find.text('Batal'));
        await tester.pumpAndSettle();
      }

      expect(find.text('Belum ada catatan.'), findsOneWidget);
    });
  });
}
