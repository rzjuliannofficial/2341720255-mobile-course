import 'package:_15_week_15_secure_mobile_development/core/clock.dart';
import 'package:_15_week_15_secure_mobile_development/core/failures.dart';
import 'package:_15_week_15_secure_mobile_development/core/security/security_providers.dart';
import 'package:_15_week_15_secure_mobile_development/core/security/token_store.dart';
import 'package:_15_week_15_secure_mobile_development/core/theme/app_theme.dart';
import 'package:_15_week_15_secure_mobile_development/features/ai_assistant/domain/entities/chat_message.dart';
import 'package:_15_week_15_secure_mobile_development/features/ai_assistant/domain/repositories/ai_assistant_repository.dart';
import 'package:_15_week_15_secure_mobile_development/features/ai_assistant/presentation/pages/ai_assistant_page.dart';
import 'package:_15_week_15_secure_mobile_development/features/ai_assistant/presentation/providers/ai_assistant_providers.dart';
import 'package:_15_week_15_secure_mobile_development/features/announcements/domain/entities/announcement.dart';
import 'package:_15_week_15_secure_mobile_development/features/announcements/domain/repositories/announcement_repository.dart';
import 'package:_15_week_15_secure_mobile_development/features/announcements/presentation/pages/announcements_page.dart';
import 'package:_15_week_15_secure_mobile_development/features/announcements/presentation/providers/announcements_providers.dart';
import 'package:_15_week_15_secure_mobile_development/features/audit/presentation/pages/audit_page.dart';
import 'package:_15_week_15_secure_mobile_development/features/notes/domain/entities/note.dart';
import 'package:_15_week_15_secure_mobile_development/features/notes/domain/repositories/note_repository.dart';
import 'package:_15_week_15_secure_mobile_development/features/notes/presentation/providers/notes_providers.dart';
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

    testWidgets('AuditPage renders Week 15 OWASP hardening controls', (
      tester,
    ) async {
      final fakeStore = _MemoryTokenStore();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [tokenStoreProvider.overrideWithValue(fakeStore)],
          child: MaterialApp(theme: AppTheme.light(), home: const AuditPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Security Hardening & OWASP'), findsOneWidget);
      expect(find.text('1.3.0+15'), findsOneWidget);

      await tester.tap(find.byKey(const Key('save-demo-token-btn')));
      await tester.pumpAndSettle();
      expect(find.text('jwt_***99'), findsOneWidget);
      expect(find.textContaining('jwt_demo_session_99'), findsNothing);

      await tester.tap(find.byKey(const Key('test-cleartext-btn')));
      await tester.pumpAndSettle();
      expect(find.textContaining('wajib HTTPS'), findsOneWidget);

      await tester.tap(find.byKey(const Key('revoke-token-btn')));
      await tester.pumpAndSettle();
      expect(find.text('Sesi dicabut (401/Logout)'), findsOneWidget);
      expect(await fakeStore.readAccess(), isNull);
    });
  });
}

class _MemoryTokenStore implements TokenStore {
  String? _access;
  String? _refresh;
  DateTime? _expires;

  @override
  Future<void> save({
    required String accessToken,
    required String refreshToken,
    required DateTime expiresAtUtc,
  }) async {
    _access = accessToken;
    _refresh = refreshToken;
    _expires = expiresAtUtc;
  }

  @override
  Future<String?> readAccess() async => _access;

  @override
  Future<String?> readRefresh() async => _refresh;

  @override
  Future<DateTime?> readExpiresAtUtc() async => _expires;

  @override
  Future<bool> isAccessExpired() async => _expires == null;

  @override
  Future<void> clear() async {
    _access = null;
    _refresh = null;
    _expires = null;
  }
}
