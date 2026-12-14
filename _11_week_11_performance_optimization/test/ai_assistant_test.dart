import 'dart:convert';

import 'package:_11_week_11_performance_optimization/core/clock.dart';
import 'package:_11_week_11_performance_optimization/core/failures.dart';
import 'package:_11_week_11_performance_optimization/features/ai_assistant/data/datasources/ai_local_cache_source.dart';
import 'package:_11_week_11_performance_optimization/features/ai_assistant/data/datasources/gemini_remote_source.dart';
import 'package:_11_week_11_performance_optimization/features/ai_assistant/data/repositories/ai_assistant_repository_impl.dart';
import 'package:_11_week_11_performance_optimization/features/ai_assistant/domain/entities/ai_prompt_guard.dart';
import 'package:_11_week_11_performance_optimization/features/ai_assistant/domain/entities/chat_message.dart';
import 'package:_11_week_11_performance_optimization/features/ai_assistant/domain/repositories/ai_assistant_repository.dart';
import 'package:_11_week_11_performance_optimization/features/ai_assistant/domain/usecases/send_ai_prompt.dart';
import 'package:_11_week_11_performance_optimization/features/notes/data/datasources/database_helper.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _InMemoryKeyVault implements ApiKeyVault {
  _InMemoryKeyVault([this._key]);
  String? _key;

  @override
  Future<void> clearApiKey() async => _key = null;

  @override
  Future<String?> readApiKey() async => _key;

  @override
  Future<void> saveApiKey(String apiKey) async => _key = apiKey;
}

class _InMemoryCacheStore implements AiCacheStore {
  final Map<String, String> _store = {};

  @override
  Future<String?> readCachedReply(String promptKey) async => _store[promptKey];

  @override
  Future<void> writeCachedReply(String promptKey, String responseText) async {
    _store[promptKey] = responseText;
  }
}

class _StubRemoteGateway implements AiRemoteGateway {
  _StubRemoteGateway({this.reply = 'Jawaban Gemini', this.error});

  final String reply;
  final Failure? error;
  int callCount = 0;

  @override
  Future<String> generateReply({
    required String apiKey,
    required String prompt,
    required String contextSummary,
  }) async {
    callCount++;
    if (error != null) throw error!;
    return reply;
  }
}

void main() {
  sqfliteFfiInit();

  group('AiPromptGuard Privacy Redaction', () {
    test('redacts NIK, Indonesian phone numbers, and emails before API call', () {
      final result = AiPromptGuard.sanitizePrompt(
        'NIK saya 3507123456789012, HP 081234567890, email mhs@polinema.ac.id',
      );

      expect(result.sanitizedText, contains('[NIK_DISAMARKAN]'));
      expect(result.sanitizedText, contains('[TELEPON_DISAMARKAN]'));
      expect(result.sanitizedText, contains('[EMAIL_DISAMARKAN]'));
      expect(result.sanitizedText, isNot(contains('3507123456789012')));
      expect(result.redactedTypes, ['NIK', 'Telepon', 'Email']);
    });
  });

  group('SendAiPrompt Use Case', () {
    test('rejects empty input and enforces daily request quota', () async {
      final repo = AiAssistantRepositoryImpl(
        apiKeyVault: _InMemoryKeyVault(),
        cacheStore: _InMemoryCacheStore(),
        remoteGateway: _StubRemoteGateway(),
      );
      final useCase = SendAiPrompt(repo);

      final emptyRes = await useCase.call(
        rawPrompt: '   ',
        requestsUsedToday: 0,
      );
      expect(emptyRes.failure, isA<ValidationFailure>());

      final quotaRes = await useCase.call(
        rawPrompt: 'Apa jadwal UTS?',
        requestsUsedToday: SendAiPrompt.dailyRequestLimit,
      );
      expect(quotaRes.failure, isA<ValidationFailure>());
      expect(quotaRes.failure?.message, contains('kuota harian'));
    });
  });

  group('GeminiRemoteSource HTTP Client', () {
    test('parses valid Gemini 200 JSON response', () async {
      final mockClient = MockClient((request) async {
        expect(request.url.queryParameters['key'], 'demo-key-1234');
        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': 'UTS dimulai 20 Oktober 2026.'},
                  ],
                },
              },
            ],
          }),
          200,
        );
      });

      final source = GeminiRemoteSource(client: mockClient);
      final text = await source.generateReply(
        apiKey: 'demo-key-1234',
        prompt: 'Kapan UTS?',
        contextSummary: '',
      );
      expect(text, 'UTS dimulai 20 Oktober 2026.');
    });

    test('maps HTTP 401 and 429 to clear ServerFailure messages', () async {
      final source401 = GeminiRemoteSource(
        client: MockClient((_) async => http.Response('{}', 401)),
      );
      await expectLater(
        source401.generateReply(
          apiKey: 'bad-key',
          prompt: 'Halo',
          contextSummary: '',
        ),
        throwsA(isA<ServerFailure>()),
      );

      final source429 = GeminiRemoteSource(
        client: MockClient((_) async => http.Response('{}', 429)),
      );
      await expectLater(
        source429.generateReply(
          apiKey: 'good-key',
          prompt: 'Halo',
          contextSummary: '',
        ),
        throwsA(isA<ServerFailure>()),
      );
    });
  });

  group('AiAssistantRepositoryImpl Cache & Fallback', () {
    test(
      'caches Gemini response so duplicate prompt avoids extra API call',
      () async {
        final gateway = _StubRemoteGateway(reply: 'Ringkasan bersih.');
        final repo = AiAssistantRepositoryImpl(
          apiKeyVault: _InMemoryKeyVault('key-valid-123'),
          cacheStore: _InMemoryCacheStore(),
          remoteGateway: gateway,
        );

        final first = await repo.askAssistant(
          sanitizedPrompt: 'Ringkas catatan',
          contextSummary: 'Catatan: Clean Architecture',
        );
        expect(first.reply?.source, AiReplySource.geminiApi);
        expect(gateway.callCount, 1);

        final second = await repo.askAssistant(
          sanitizedPrompt: 'Ringkas catatan',
          contextSummary: 'Catatan: Clean Architecture',
        );
        expect(second.reply?.source, AiReplySource.localCache);
        expect(gateway.callCount, 1);
      },
    );

    test(
      'falls back offline when API errors and allowOfflineFallback is true',
      () async {
        final repo = AiAssistantRepositoryImpl(
          apiKeyVault: _InMemoryKeyVault('key-valid-123'),
          cacheStore: _InMemoryCacheStore(),
          remoteGateway: _StubRemoteGateway(
            error: const NetworkFailure('Tidak ada internet'),
          ),
        );

        final fallbackRes = await repo.askAssistant(
          sanitizedPrompt: 'Ringkas catatan',
          contextSummary: 'Catatan: Belajar Flutter',
          allowOfflineFallback: true,
        );
        expect(fallbackRes.failure, isNull);
        expect(fallbackRes.reply?.source, AiReplySource.offlineFallback);
        expect(fallbackRes.reply?.text, contains('Mode Offline Fallback'));

        final strictRes = await repo.askAssistant(
          sanitizedPrompt: 'Ringkas catatan',
          contextSummary: 'Catatan: Belajar Flutter',
          allowOfflineFallback: false,
        );
        expect(strictRes.failure, isA<NetworkFailure>());
      },
    );

    test(
      'AiLocalCacheSource stores and retrieves cached reply via SQLite',
      () async {
        final db = await databaseFactoryFfi.openDatabase(
          inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 2, onCreate: createNotesSchema),
        );
        addTearDown(db.close);

        final cache = AiLocalCacheSource(
          openDb: () async => db,
          clock: FixedClock(DateTime(2026, 10, 26, 9, 0)),
        );
        await cache.writeCachedReply('halo||0', 'Respon dari cache SQLite');
        expect(
          await cache.readCachedReply('halo||0'),
          'Respon dari cache SQLite',
        );
      },
    );
  });
}
