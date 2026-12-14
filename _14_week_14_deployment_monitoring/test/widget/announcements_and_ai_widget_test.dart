import 'package:_14_week_14_deployment_monitoring/core/clock.dart';
import 'package:_14_week_14_deployment_monitoring/core/failures.dart';
import 'package:_14_week_14_deployment_monitoring/core/theme/app_theme.dart';
import 'package:_14_week_14_deployment_monitoring/features/ai_assistant/domain/entities/chat_message.dart';
import 'package:_14_week_14_deployment_monitoring/features/ai_assistant/domain/repositories/ai_assistant_repository.dart';
import 'package:_14_week_14_deployment_monitoring/features/ai_assistant/presentation/pages/ai_assistant_page.dart';
import 'package:_14_week_14_deployment_monitoring/features/ai_assistant/presentation/providers/ai_assistant_providers.dart';
import 'package:_14_week_14_deployment_monitoring/features/announcements/domain/entities/announcement.dart';
import 'package:_14_week_14_deployment_monitoring/features/announcements/domain/repositories/announcement_repository.dart';
import 'package:_14_week_14_deployment_monitoring/features/announcements/presentation/pages/announcements_page.dart';
import 'package:_14_week_14_deployment_monitoring/features/announcements/presentation/providers/announcements_providers.dart';
import 'package:_14_week_14_deployment_monitoring/features/audit/presentation/pages/audit_page.dart';
import 'package:_14_week_14_deployment_monitoring/features/notes/domain/entities/note.dart';
import 'package:_14_week_14_deployment_monitoring/features/notes/domain/repositories/note_repository.dart';
import 'package:_14_week_14_deployment_monitoring/features/notes/presentation/providers/notes_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _WidgetFakeAnnouncementRepo implements AnnouncementRepository {
  Failure? nextFailure;
  final List<Announcement> items = [
    Announcement(
      id: 1,
      title: 'Pengumuman Akademik Penting',
      content: 'Jadwal ujian akhir semester telah terbit.',
      category: 'Akademik',
      publishedAt: DateTime(2026, 5, 20, 8),
      isUrgent: true,
    ),
    Announcement(
      id: 2,
      title: 'Beasiswa Riset Mahasiswa',
      content: 'Pendaftaran hibah penelitian dibuka.',
      category: 'Beasiswa',
      publishedAt: DateTime(2026, 5, 19, 10),
    ),
  ];

  @override
  Future<({List<Announcement> announcements, Failure? failure})>
  fetchAnnouncements({String? category}) async =>
      (announcements: items, failure: null);

  @override
  Future<({Announcement? announcement, Failure? failure})> getAnnouncementById(
    int id,
  ) async => (announcement: items.firstOrNull, failure: null);

  @override
  Stream<
    ({List<Announcement> announcements, bool isFromCache, Failure? failure})
  >
  watchAnnouncements({String? category}) async* {
    if (nextFailure != null) {
      yield (
        announcements: const <Announcement>[],
        isFromCache: false,
        failure: nextFailure,
      );
      return;
    }
    final filtered = category == null || category == 'Semua'
        ? items
        : items.where((a) => a.category == category).toList();
    yield (announcements: filtered, isFromCache: false, failure: null);
  }
}

class _WidgetFakeVault implements ApiKeyVault {
  String? key;
  @override
  Future<void> clearApiKey() async => key = null;
  @override
  Future<String?> readApiKey() async => key;
  @override
  Future<void> saveApiKey(String apiKey) async => key = apiKey;
}

class _WidgetFakeAiRepo implements AiAssistantRepository {
  @override
  Future<({AiReply? reply, Failure? failure})> askAssistant({
    required String sanitizedPrompt,
    required String contextSummary,
    bool allowOfflineFallback = true,
  }) async {
    return (
      reply: AiReply(
        text: 'Mode terisolasi: "$sanitizedPrompt"',
        source: AiReplySource.offlineFallback,
      ),
      failure: null,
    );
  }
}

class _WidgetEmptyNoteRepo implements NoteRepository {
  @override
  Future<({Note? note, Failure? failure})> addNote({
    required String title,
    String body = '',
  }) async => (note: null, failure: null);

  @override
  Future<({bool success, Failure? failure})> deleteNote(int id) async =>
      (success: true, failure: null);

  @override
  Future<({List<Note> notes, Failure? failure})> fetchNotes() async =>
      (notes: const <Note>[], failure: null);

  @override
  Future<({List<Note> notes, bool hasMore, Failure? failure})> fetchNotesPage({
    required int limit,
    required int offset,
  }) async => (notes: const <Note>[], hasMore: false, failure: null);
}

void main() {
  group('AnnouncementsPage Widget Behavior', () {
    testWidgets('filters by category chip and retries on network failure', (
      tester,
    ) async {
      final repo = _WidgetFakeAnnouncementRepo();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appClockProvider.overrideWithValue(
              FixedClock(DateTime(2026, 5, 20, 12)),
            ),
            announcementRepositoryProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const AnnouncementsPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pengumuman Akademik Penting'), findsOneWidget);
      expect(find.text('Beasiswa Riset Mahasiswa'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilterChip, 'Beasiswa'));
      await tester.pumpAndSettle();
      expect(find.text('Beasiswa Riset Mahasiswa'), findsOneWidget);
      expect(find.text('Pengumuman Akademik Penting'), findsNothing);

      // Simulate error then recover via retry key
      repo.nextFailure = const NetworkFailure('Koneksi gagal');
      await tester.tap(find.widgetWithText(FilterChip, 'Semua'));
      await tester.pumpAndSettle();
      expect(find.text('Gagal Memuat Pengumuman'), findsOneWidget);

      repo.nextFailure = null;
      await tester.tap(find.byKey(const Key('retry-announcements-button')));
      await tester.pumpAndSettle();
      expect(find.text('Pengumuman Akademik Penting'), findsOneWidget);
    });
  });

  group('AiAssistantPage & AuditPage Widget Behavior', () {
    testWidgets('saves API key, redacts PII in chat bubble, and clears chat', (
      tester,
    ) async {
      final vault = _WidgetFakeVault();
      final announcementRepo = _WidgetFakeAnnouncementRepo();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appClockProvider.overrideWithValue(
              FixedClock(DateTime(2026, 5, 20, 12)),
            ),
            aiStreamChunkDelayProvider.overrideWithValue(Duration.zero),
            apiKeyVaultProvider.overrideWithValue(vault),
            aiAssistantRepositoryProvider.overrideWithValue(
              _WidgetFakeAiRepo(),
            ),
            announcementRepositoryProvider.overrideWithValue(announcementRepo),
            noteRepositoryProvider.overrideWithValue(_WidgetEmptyNoteRepo()),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const AiAssistantPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open ApiKeyDialog and validate short key error
      await tester.tap(find.byKey(const Key('ai-key-settings-button')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('api-key-input')), '123');
      await tester.tap(find.byKey(const Key('save-api-key-button')));
      await tester.pumpAndSettle();
      expect(find.text('API key minimal 8 karakter'), findsOneWidget);

      // Save valid key
      await tester.enterText(
        find.byKey(const Key('api-key-input')),
        'AIzaSyDummySecretKey1234',
      );
      await tester.tap(find.byKey(const Key('save-api-key-button')));
      await tester.pumpAndSettle();
      expect(vault.key, 'AIzaSyDummySecretKey1234');

      // Wait out confirmation SnackBar so bottom send button is unobstructed
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      // Send prompt containing PII
      await tester.enterText(
        find.byKey(const Key('ai-prompt-field')),
        'Cek NIK 3573011234567890 untuk jadwal ujian',
      );
      await tester.tap(find.byKey(const Key('ai-send-button')));
      await tester.pumpAndSettle();

      expect(find.textContaining('[NIK_DISAMARKAN]'), findsWidgets);
      expect(find.textContaining('3573011234567890'), findsNothing);

      // Clear chat via app bar button
      await tester.tap(find.byKey(const Key('clear-chat-button')));
      await tester.pumpAndSettle();
      expect(find.text('Asisten Akademik Siap Membantu'), findsOneWidget);
    });

    testWidgets('AuditPage renders Week 14 monitoring console & telemetry', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(theme: AppTheme.light(), home: const AuditPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Deployment & Monitoring'), findsOneWidget);
      expect(find.text('1.2.0+14'), findsOneWidget);

      await tester.tap(find.byKey(const Key('log-beta-event-btn')));
      await tester.pumpAndSettle();
      expect(find.textContaining('beta_feedback_sent'), findsOneWidget);

      await tester.tap(find.byKey(const Key('trigger-non-fatal-btn')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Bearer [REDACTED_TOKEN]'), findsOneWidget);
      expect(find.textContaining('secret_demo_12345'), findsNothing);
    });
  });
}
