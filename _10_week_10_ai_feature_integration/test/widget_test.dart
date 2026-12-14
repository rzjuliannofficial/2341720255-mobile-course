import 'package:_10_week_10_ai_feature_integration/core/clock.dart';
import 'package:_10_week_10_ai_feature_integration/core/failures.dart';
import 'package:_10_week_10_ai_feature_integration/core/theme/app_theme.dart';
import 'package:_10_week_10_ai_feature_integration/features/ai_assistant/data/datasources/ai_local_cache_source.dart';
import 'package:_10_week_10_ai_feature_integration/features/ai_assistant/data/datasources/gemini_remote_source.dart';
import 'package:_10_week_10_ai_feature_integration/features/ai_assistant/data/repositories/ai_assistant_repository_impl.dart';
import 'package:_10_week_10_ai_feature_integration/features/ai_assistant/domain/repositories/ai_assistant_repository.dart';
import 'package:_10_week_10_ai_feature_integration/features/ai_assistant/presentation/pages/ai_assistant_page.dart';
import 'package:_10_week_10_ai_feature_integration/features/ai_assistant/presentation/providers/ai_assistant_providers.dart';
import 'package:_10_week_10_ai_feature_integration/features/announcements/domain/entities/announcement.dart';
import 'package:_10_week_10_ai_feature_integration/features/announcements/domain/repositories/announcement_repository.dart';
import 'package:_10_week_10_ai_feature_integration/features/announcements/presentation/pages/announcements_page.dart';
import 'package:_10_week_10_ai_feature_integration/features/announcements/presentation/providers/announcements_providers.dart';
import 'package:_10_week_10_ai_feature_integration/features/audit/presentation/pages/audit_page.dart';
import 'package:_10_week_10_ai_feature_integration/features/notes/domain/entities/note.dart';
import 'package:_10_week_10_ai_feature_integration/features/notes/domain/repositories/note_repository.dart';
import 'package:_10_week_10_ai_feature_integration/features/notes/presentation/pages/notes_page.dart';
import 'package:_10_week_10_ai_feature_integration/features/notes/presentation/providers/notes_providers.dart';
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
  Future<({Note? note, Failure? failure})> addNote({
    required String title,
    String body = '',
  }) async => (
    note: Note(
      id: 1,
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
          title: 'Seminar Integrasi AI Mobile',
          content: 'Pelajari Gemini API dan PII protection.',
          category: 'Akademik',
          publishedAt: DateTime(2026, 10, 26, 9, 0),
          isUrgent: true,
        ),
      ],
      failure: null,
    );
  }

  @override
  Future<({Announcement? announcement, Failure? failure})> getAnnouncementById(
    int id,
  ) async => (announcement: null, failure: null);
}

class FakeKeyVault implements ApiKeyVault {
  FakeKeyVault([this._key]);
  String? _key;

  @override
  Future<void> clearApiKey() async => _key = null;

  @override
  Future<String?> readApiKey() async => _key;

  @override
  Future<void> saveApiKey(String apiKey) async => _key = apiKey;
}

class FakeCacheStore implements AiCacheStore {
  final Map<String, String> _map = {};

  @override
  Future<String?> readCachedReply(String promptKey) async => _map[promptKey];

  @override
  Future<void> writeCachedReply(String promptKey, String responseText) async {
    _map[promptKey] = responseText;
  }
}

class FakeRemoteGateway implements AiRemoteGateway {
  @override
  Future<String> generateReply({
    required String apiKey,
    required String prompt,
    required String contextSummary,
  }) async {
    return 'Ringkasan AI: Semua catatan aman dan pengumuman UTS aktif.';
  }
}

void main() {
  final fixedClock = FixedClock(DateTime(2026, 10, 26, 12, 0));

  testWidgets(
    'AiAssistantPage sends prompt with PII masking and Gemini reply',
    (tester) async {
      final vault = FakeKeyVault('test-gemini-key-999');
      final repo = AiAssistantRepositoryImpl(
        apiKeyVault: vault,
        cacheStore: FakeCacheStore(),
        remoteGateway: FakeRemoteGateway(),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appClockProvider.overrideWithValue(fixedClock),
            aiStreamChunkDelayProvider.overrideWithValue(Duration.zero),
            apiKeyVaultProvider.overrideWithValue(vault),
            aiAssistantRepositoryProvider.overrideWithValue(repo),
            noteRepositoryProvider.overrideWithValue(StubNoteRepository()),
            announcementRepositoryProvider.overrideWithValue(
              StubAnnouncementRepository(),
            ),
          ],
          child: const MaterialApp(home: AiAssistantPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Asisten Akademik Siap Membantu'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('ai-prompt-field')),
        'Cek jadwal untuk NIK 3507123456789012',
      );
      await tester.tap(find.byKey(const Key('ai-send-button')));
      await tester.pumpAndSettle();

      expect(
        find.text('Cek jadwal untuk NIK [NIK_DISAMARKAN]'),
        findsOneWidget,
      );
      expect(find.text('Privasi: NIK disamarkan otomatis'), findsOneWidget);
      expect(
        find.text('Ringkasan AI: Semua catatan aman dan pengumuman UTS aktif.'),
        findsOneWidget,
      );
      expect(find.text('Gemini API'), findsOneWidget);
    },
  );

  testWidgets('ApiKeyDialog saves encrypted key via vault', (tester) async {
    final vault = FakeKeyVault();
    final repo = AiAssistantRepositoryImpl(
      apiKeyVault: vault,
      cacheStore: FakeCacheStore(),
      remoteGateway: FakeRemoteGateway(),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appClockProvider.overrideWithValue(fixedClock),
          aiStreamChunkDelayProvider.overrideWithValue(Duration.zero),
          apiKeyVaultProvider.overrideWithValue(vault),
          aiAssistantRepositoryProvider.overrideWithValue(repo),
          noteRepositoryProvider.overrideWithValue(StubNoteRepository()),
          announcementRepositoryProvider.overrideWithValue(
            StubAnnouncementRepository(),
          ),
        ],
        child: const MaterialApp(home: AiAssistantPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tanpa Key (Fallback)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('ai-key-settings-button')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('api-key-input')),
      'AIzaDemoKey12345',
    );
    await tester.tap(find.byKey(const Key('save-api-key-button')));
    await tester.pumpAndSettle();

    expect(find.text('Key Tersimpan'), findsOneWidget);
    expect(await vault.readApiKey(), 'AIzaDemoKey12345');
  });

  testWidgets('NotesPage renders cleanly', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appClockProvider.overrideWithValue(fixedClock),
          noteRepositoryProvider.overrideWithValue(StubNoteRepository()),
        ],
        child: const MaterialApp(home: NotesPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Clean Architecture Notes'), findsOneWidget);
  });

  testWidgets('AnnouncementsPage renders cleanly', (tester) async {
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
    expect(find.text('Seminar Integrasi AI Mobile'), findsOneWidget);
  });

  testWidgets('AuditPage renders cleanly', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: AuditPage())),
    );
    await tester.pumpAndSettle();
    expect(find.text('AI Security & Quality Audit'), findsOneWidget);
  });

  test('ThemeModeNotifier toggles cleanly', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(themeModeProvider), ThemeMode.light);
    container.read(themeModeProvider.notifier).toggle();
    expect(container.read(themeModeProvider), ThemeMode.dark);
  });
}
