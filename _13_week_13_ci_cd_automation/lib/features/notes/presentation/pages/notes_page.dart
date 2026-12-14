import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/failures.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/note.dart';
import '../providers/notes_providers.dart';
import '../widgets/add_note_dialog.dart';
import '../widgets/empty_search_state.dart';
import '../widgets/note_card.dart';
import '../widgets/notes_search_bar.dart';

/// Performance-optimized Notes screen using select(), const widgets,
/// RepaintBoundary per row, and lazy paginated infinite scroll.
class NotesPage extends ConsumerStatefulWidget {
  const NotesPage({super.key});

  @override
  ConsumerState<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends ConsumerState<NotesPage> {
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 200) {
      ref.read(notesNotifierProvider.notifier).loadMore();
    }
  }

  Future<void> _openAddDialog() async {
    final draft = await showDialog<({String title, String body})>(
      context: context,
      builder: (_) => const AddNoteDialog(),
    );
    if (draft == null || !mounted) return;

    final result = await ref
        .read(notesNotifierProvider.notifier)
        .addNote(title: draft.title, body: draft.body);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.success
              ? 'Catatan berhasil ditambahkan'
              : (result.error ?? 'Gagal menambahkan catatan'),
        ),
        backgroundColor: result.success
            ? Theme.of(context).colorScheme.secondary
            : Theme.of(context).colorScheme.error,
      ),
    );
  }

  Future<void> _confirmAndDelete(Note note) async {
    final noteId = note.id;
    if (noteId == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Catatan?'),
        content: Text(
          'Catatan "${note.title}" akan dihapus dari SQLite lokal.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            key: const Key('confirm-delete-button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final result = await ref
        .read(notesNotifierProvider.notifier)
        .deleteNote(noteId);
    if (!mounted || result.success) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.error ?? 'Gagal menghapus catatan'),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
  }

  void _toggleTheme() => ref.read(themeModeProvider.notifier).toggle();

  Future<void> _refreshNotes() =>
      ref.read(notesNotifierProvider.notifier).refresh();

  void _resetSearch() => ref.read(notesQueryProvider.notifier).reset();

  @override
  Widget build(BuildContext context) {
    ref.read(perfMetricsProvider).recordNotePageRebuild();

    final rawCount = ref.watch(
      notesNotifierProvider.select((v) => v.value?.items.length ?? 0),
    );
    final isLoadingMore = ref.watch(
      notesNotifierProvider.select((v) => v.value?.isLoadingMore ?? false),
    );
    final filteredState = ref.watch(filteredNotesProvider);
    final isDefaultQuery = ref.watch(
      notesQueryProvider.select((q) => q.isDefault),
    );
    final queryText = ref.watch(notesQueryProvider.select((q) => q.query));
    final clock = ref.watch(appClockProvider);
    final isDark = ref.watch(
      themeModeProvider.select((m) => m == ThemeMode.dark),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Clean Architecture Notes',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            Text(
              'Minggu 12: Testing & Quality Assurance',
              style: TextStyle(fontSize: 12, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('theme-toggle-button'),
            icon: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            ),
            tooltip: 'Ubah Tema',
            onPressed: _toggleTheme,
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Segarkan Catatan',
            onPressed: _refreshNotes,
          ),
        ],
      ),
      body: Column(
        children: [
          const NotesSearchBar(),
          Expanded(
            child: filteredState.when(
              loading: () => const _NotesLoadingView(),
              error: (error, _) =>
                  _NotesErrorView(error: error, onRetry: _refreshNotes),
              data: (notes) {
                if (rawCount == 0 && isDefaultQuery) {
                  return _EmptyNotesView(onAddPressed: _openAddDialog);
                }
                if (notes.isEmpty) {
                  return EmptySearchState(
                    queryText: queryText,
                    onReset: _resetSearch,
                  );
                }
                return RefreshIndicator(
                  onRefresh: _refreshNotes,
                  child: ListView.builder(
                    scrollCacheExtent: const ScrollCacheExtent.pixels(400),
                    controller: _scrollController,
                    padding: const EdgeInsets.all(12),
                    itemCount: notes.length + (isLoadingMore ? 1 : 0),
                    itemBuilder: (_, index) {
                      if (index >= notes.length) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      final note = notes[index];
                      ref.read(perfMetricsProvider).recordNoteCardBuild();
                      return RepaintBoundary(
                        key: ValueKey('note-${note.id ?? index}'),
                        child: NoteCard(
                          note: note,
                          clock: clock,
                          onDelete: () => _confirmAndDelete(note),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add-note-fab'),
        onPressed: _openAddDialog,
        icon: const Icon(Icons.add),
        label: const Text('Catatan Baru'),
      ),
    );
  }
}

class _NotesLoadingView extends StatelessWidget {
  const _NotesLoadingView();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text('Memuat halaman catatan secara lazy...'),
        ],
      ),
    );
  }
}

class _NotesErrorView extends StatelessWidget {
  const _NotesErrorView({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final message = error is Failure ? (error as Failure).message : '$error';
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 48, color: theme.colorScheme.error),
            const SizedBox(height: 12),
            Text(
              'Gagal Memuat Catatan',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const Key('retry-notes-button'),
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyNotesView extends StatelessWidget {
  const _EmptyNotesView({required this.onAddPressed});

  final VoidCallback onAddPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.note_alt_outlined,
              size: 64,
              color: theme.colorScheme.primary.withValues(alpha: 0.45),
            ),
            const SizedBox(height: 16),
            Text(
              'Belum ada catatan.',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tambahkan catatan untuk menguji daftar terpaginasi dan filter cepat.',
              textAlign: TextAlign.center,
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: onAddPressed,
              icon: const Icon(Icons.add),
              label: const Text('Buat Catatan Baru'),
            ),
          ],
        ),
      ),
    );
  }
}
