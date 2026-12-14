import 'package:flutter/foundation.dart';

import '../../features/notes/domain/entities/note.dart';
import '../../features/notes/domain/entities/notes_query.dart';
import '../../features/notes/domain/usecases/search_notes.dart';

/// Top-level isolate entrypoint required by [compute].
List<Note> _runSearchInIsolate(({List<Note> notes, NotesQuery query}) payload) {
  return const SearchNotes().call(payload.notes, payload.query);
}

/// Offloads heavy search/sort work to a background isolate when list >= 200 items.
Future<({List<Note> notes, bool usedIsolate})> executeSearchOffMainThread(
  List<Note> notes,
  NotesQuery query, {
  int isolateThreshold = 200,
}) async {
  if (notes.length < isolateThreshold) {
    return (notes: const SearchNotes().call(notes, query), usedIsolate: false);
  }
  final result = await compute(_runSearchInIsolate, (
    notes: notes,
    query: query,
  ));
  return (notes: result, usedIsolate: true);
}
