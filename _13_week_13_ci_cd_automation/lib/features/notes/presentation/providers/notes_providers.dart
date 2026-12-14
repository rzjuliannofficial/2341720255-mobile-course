import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/clock.dart';
import '../../../../core/performance/perf_metrics.dart';
import '../../data/datasources/database_helper.dart';
import '../../data/repositories/note_repository_impl.dart';
import '../../domain/entities/note.dart';
import '../../domain/entities/notes_query.dart';
import '../../domain/repositories/note_repository.dart';
import '../../domain/usecases/add_note.dart';
import '../../domain/usecases/delete_note.dart';
import '../../domain/usecases/get_notes.dart';
import '../../domain/usecases/search_notes.dart';

/// Shared performance metrics tracker for live rebuild and cache telemetry.
final perfMetricsProvider = Provider<PerfMetricsTracker>(
  (ref) => PerfMetricsTracker(),
);

/// Shared clock provider overridden in deterministic tests.
final appClockProvider = Provider<AppClock>((ref) => const SystemClock());

/// Repository implementation provider backed by indexed SQLite.
final noteRepositoryProvider = Provider<NoteRepository>((ref) {
  return NoteRepositoryImpl(
    openDb: openNotesDb,
    clock: ref.watch(appClockProvider),
  );
});

final getNotesProvider = Provider<GetNotes>((ref) {
  return GetNotes(ref.watch(noteRepositoryProvider));
});

final addNoteProvider = Provider<AddNote>((ref) {
  return AddNote(ref.watch(noteRepositoryProvider));
});

final deleteNoteProvider = Provider<DeleteNote>((ref) {
  return DeleteNote(ref.watch(noteRepositoryProvider));
});

final searchNotesProvider = Provider<SearchNotes>((ref) => const SearchNotes());

/// Manages active search query, sync filter, and sort order.
class NotesQueryNotifier extends Notifier<NotesQuery> {
  @override
  NotesQuery build() => const NotesQuery();

  void setQuery(String query) {
    state = state.copyWith(query: query);
  }

  void setSyncFilter(NoteSyncFilter filter) {
    state = state.copyWith(syncFilter: filter);
  }

  void setSortOrder(NoteSortOrder sortOrder) {
    state = state.copyWith(sortOrder: sortOrder);
  }

  void reset() {
    state = const NotesQuery();
  }
}

final notesQueryProvider = NotifierProvider<NotesQueryNotifier, NotesQuery>(
  NotesQueryNotifier.new,
);

/// Immutable paginated notes state.
class PaginatedNotesState {
  const PaginatedNotesState({
    this.items = const [],
    this.hasMore = false,
    this.isLoadingMore = false,
  });

  final List<Note> items;
  final bool hasMore;
  final bool isLoadingMore;

  PaginatedNotesState copyWith({
    List<Note>? items,
    bool? hasMore,
    bool? isLoadingMore,
  }) {
    return PaginatedNotesState(
      items: items ?? this.items,
      hasMore: hasMore ?? this.hasMore,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    );
  }
}

/// ViewModel managing paginated note loading, CRUD, and typed failures.
class NotesNotifier extends AsyncNotifier<PaginatedNotesState> {
  static const pageSize = 20;

  @override
  Future<PaginatedNotesState> build() async {
    return _loadFirstPage();
  }

  Future<PaginatedNotesState> _loadFirstPage() async {
    final repo = ref.read(noteRepositoryProvider);
    final res = await repo.fetchNotesPage(limit: pageSize, offset: 0);
    if (res.failure != null) {
      throw res.failure!;
    }
    ref.read(perfMetricsProvider).setLoadedNotesCount(res.notes.length);
    return PaginatedNotesState(items: res.notes, hasMore: res.hasMore);
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_loadFirstPage);
  }

  /// Loads the next SQLite page when scrolling near bottom of viewport.
  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.isLoadingMore) return;

    state = AsyncData(current.copyWith(isLoadingMore: true));
    final repo = ref.read(noteRepositoryProvider);
    final nextPage = await repo.fetchNotesPage(
      limit: pageSize,
      offset: current.items.length,
    );
    if (!ref.mounted) return;

    if (nextPage.failure != null) {
      state = AsyncData(current.copyWith(isLoadingMore: false));
      return;
    }

    final merged = [...current.items, ...nextPage.notes];
    ref.read(perfMetricsProvider).setLoadedNotesCount(merged.length);
    state = AsyncData(
      PaginatedNotesState(
        items: merged,
        hasMore: nextPage.hasMore,
        isLoadingMore: false,
      ),
    );
  }

  Future<({bool success, String? error})> addNote({
    required String title,
    String body = '',
  }) async {
    final result = await ref
        .read(addNoteProvider)
        .call(title: title, body: body);
    if (result.failure != null) {
      return (success: false, error: result.failure!.message);
    }
    await refresh();
    return (success: true, error: null);
  }

  Future<({bool success, String? error})> deleteNote(int id) async {
    final result = await ref.read(deleteNoteProvider).call(id);
    if (result.failure != null) {
      return (success: false, error: result.failure!.message);
    }
    await refresh();
    return (success: true, error: null);
  }
}

final notesNotifierProvider =
    AsyncNotifierProvider<NotesNotifier, PaginatedNotesState>(
      NotesNotifier.new,
    );

/// Derived filtered and sorted notes list with timing instrumentation.
final filteredNotesProvider = Provider<AsyncValue<List<Note>>>((ref) {
  final pageAsync = ref.watch(notesNotifierProvider);
  final query = ref.watch(notesQueryProvider);
  final search = ref.watch(searchNotesProvider);
  final metrics = ref.watch(perfMetricsProvider);

  return pageAsync.whenData((page) {
    final watch = Stopwatch()..start();
    final filtered = search.call(page.items, query);
    watch.stop();
    metrics.recordSearchDuration(watch.elapsedMicroseconds, isolate: false);
    return filtered;
  });
});
