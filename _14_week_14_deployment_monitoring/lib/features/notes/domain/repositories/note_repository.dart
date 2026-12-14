import '../../../../core/failures.dart';
import '../entities/note.dart';

/// Contract interface for Note data operations including paginated loading.
abstract interface class NoteRepository {
  /// Fetches all stored notes ordered by recent updates.
  Future<({List<Note> notes, Failure? failure})> fetchNotes();

  /// Fetches a bounded page of notes using SQL LIMIT/OFFSET pagination.
  Future<({List<Note> notes, bool hasMore, Failure? failure})> fetchNotesPage({
    required int limit,
    required int offset,
  });

  /// Adds a new note with [title] and optional [body].
  Future<({Note? note, Failure? failure})> addNote({
    required String title,
    String body = '',
  });

  /// Deletes a note by its [id].
  Future<({bool success, Failure? failure})> deleteNote(int id);
}
