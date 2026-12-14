import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../../core/failures.dart';
import '../../../announcements/domain/entities/announcement.dart';
import '../../../announcements/presentation/providers/announcements_providers.dart';
import '../../../notes/data/datasources/database_helper.dart';
import '../../../notes/presentation/providers/notes_providers.dart';
import '../../data/datasources/ai_local_cache_source.dart';
import '../../data/datasources/gemini_remote_source.dart';
import '../../data/datasources/secure_api_key_vault.dart';
import '../../data/repositories/ai_assistant_repository_impl.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/repositories/ai_assistant_repository.dart';
import '../../domain/usecases/send_ai_prompt.dart';

/// Shared HTTP client disposed automatically when provider container closes.
final httpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

/// Configurable delay between streamed chunks (overridden to zero in tests).
final aiStreamChunkDelayProvider = Provider<Duration>(
  (ref) => const Duration(milliseconds: 18),
);

/// Secure key vault backed by [SecureApiKeyVault].
final apiKeyVaultProvider = Provider<ApiKeyVault>(
  (ref) => const SecureApiKeyVault(),
);

/// Local SQLite cache store for AI responses.
final aiCacheStoreProvider = Provider<AiCacheStore>((ref) {
  return AiLocalCacheSource(
    openDb: openNotesDb,
    clock: ref.watch(appClockProvider),
  );
});

/// Remote Gemini HTTP gateway.
final aiRemoteGatewayProvider = Provider<AiRemoteGateway>((ref) {
  return GeminiRemoteSource(client: ref.watch(httpClientProvider));
});

/// Repository implementation coordinating cache, API key vault, and fallback.
final aiAssistantRepositoryProvider = Provider<AiAssistantRepository>((ref) {
  return AiAssistantRepositoryImpl(
    apiKeyVault: ref.watch(apiKeyVaultProvider),
    cacheStore: ref.watch(aiCacheStoreProvider),
    remoteGateway: ref.watch(aiRemoteGatewayProvider),
  );
});

/// Use case enforcing PII redaction and daily rate limit.
final sendAiPromptProvider = Provider<SendAiPrompt>((ref) {
  return SendAiPrompt(ref.watch(aiAssistantRepositoryProvider));
});

/// Immutable UI state for the campus AI assistant conversation.
class AiChatState {
  const AiChatState({
    this.messages = const [],
    this.isGenerating = false,
    this.hasApiKey = false,
    this.requestsToday = 0,
    this.allowOfflineFallback = true,
    this.errorMessage,
  });

  final List<ChatMessage> messages;
  final bool isGenerating;
  final bool hasApiKey;
  final int requestsToday;
  final bool allowOfflineFallback;
  final String? errorMessage;

  AiChatState copyWith({
    List<ChatMessage>? messages,
    bool? isGenerating,
    bool? hasApiKey,
    int? requestsToday,
    bool? allowOfflineFallback,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AiChatState(
      messages: messages ?? this.messages,
      isGenerating: isGenerating ?? this.isGenerating,
      hasApiKey: hasApiKey ?? this.hasApiKey,
      requestsToday: requestsToday ?? this.requestsToday,
      allowOfflineFallback: allowOfflineFallback ?? this.allowOfflineFallback,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// ViewModel managing AI conversation, key storage status, and streaming UI.
class AiChatNotifier extends Notifier<AiChatState> {
  int _messageSeq = 0;

  @override
  AiChatState build() {
    unawaited(refreshKeyStatus());
    unawaited(
      ref
          .read(announcementsNotifierProvider.future)
          .catchError((Object _) => const <Announcement>[]),
    );
    return const AiChatState();
  }

  Future<void> refreshKeyStatus() async {
    final key = await ref.read(apiKeyVaultProvider).readApiKey();
    if (!ref.mounted) return;
    state = state.copyWith(hasApiKey: key != null && key.isNotEmpty);
  }

  Future<void> saveApiKey(String key) async {
    await ref.read(apiKeyVaultProvider).saveApiKey(key);
    await refreshKeyStatus();
  }

  Future<void> clearApiKey() async {
    await ref.read(apiKeyVaultProvider).clearApiKey();
    await refreshKeyStatus();
  }

  void setAllowOfflineFallback(bool allowed) {
    state = state.copyWith(allowOfflineFallback: allowed);
  }

  void clearChat() {
    state = state.copyWith(messages: const [], clearError: true);
  }

  void dismissError() {
    state = state.copyWith(clearError: true);
  }

  Future<void> sendMessage(String rawPrompt) async {
    if (state.isGenerating) return;

    final trimmed = rawPrompt.trim();
    if (trimmed.isEmpty) {
      state = state.copyWith(
        errorMessage: 'Tuliskan pertanyaan sebelum mengirim ke asisten AI.',
      );
      return;
    }

    final clock = ref.read(appClockProvider);
    final contextSummary = _buildAnonymizedContext();

    state = state.copyWith(isGenerating: true, clearError: true);

    final result = await ref
        .read(sendAiPromptProvider)
        .call(
          rawPrompt: trimmed,
          requestsUsedToday: state.requestsToday,
          contextSummary: contextSummary,
          allowOfflineFallback: state.allowOfflineFallback,
        );

    if (!ref.mounted) return;

    if (result.failure != null || result.reply == null) {
      final msg = result.failure is Failure
          ? result.failure!.message
          : 'Terjadi gangguan pada layanan AI.';
      state = state.copyWith(isGenerating: false, errorMessage: msg);
      return;
    }

    final userMessage = ChatMessage(
      id: 'msg-${++_messageSeq}',
      role: ChatRole.user,
      text: result.sanitizedPrompt,
      timestamp: clock.now(),
      redactedPiiTypes: result.redactedTypes,
    );

    final reply = result.reply!;
    final assistantId = 'msg-${++_messageSeq}';
    final initialAssistant = ChatMessage(
      id: assistantId,
      role: ChatRole.assistant,
      text: '',
      timestamp: clock.now(),
      source: reply.source,
      redactedPiiTypes: result.redactedTypes,
      isStreaming: true,
    );

    final nextQuota = reply.source == AiReplySource.geminiApi
        ? state.requestsToday + 1
        : state.requestsToday;

    state = state.copyWith(
      messages: [...state.messages, userMessage, initialAssistant],
      requestsToday: nextQuota,
    );

    await _streamAssistantText(assistantId: assistantId, fullText: reply.text);
  }

  Future<void> _streamAssistantText({
    required String assistantId,
    required String fullText,
  }) async {
    final chunkDelay = ref.read(aiStreamChunkDelayProvider);
    final words = fullText.split(' ');
    final buffer = StringBuffer();

    if (chunkDelay == Duration.zero || words.length <= 1) {
      _updateAssistantMessage(assistantId, fullText, isStreaming: false);
      if (ref.mounted) {
        state = state.copyWith(isGenerating: false);
      }
      return;
    }

    for (var i = 0; i < words.length; i++) {
      if (!ref.mounted) return;
      if (i > 0) buffer.write(' ');
      buffer.write(words[i]);
      _updateAssistantMessage(
        assistantId,
        buffer.toString(),
        isStreaming: i < words.length - 1,
      );
      await Future<void>.delayed(chunkDelay);
    }

    if (ref.mounted) {
      state = state.copyWith(isGenerating: false);
    }
  }

  void _updateAssistantMessage(
    String id,
    String text, {
    required bool isStreaming,
  }) {
    if (!ref.mounted) return;
    final updated = state.messages
        .map(
          (m) =>
              m.id == id ? m.copyWith(text: text, isStreaming: isStreaming) : m,
        )
        .toList();
    state = state.copyWith(messages: updated);
  }

  String _buildAnonymizedContext() {
    final notes = ref.read(notesNotifierProvider).value?.items ?? const [];
    final announcements =
        ref.read(announcementsNotifierProvider).value ?? const [];

    final parts = <String>[];
    if (notes.isNotEmpty) {
      final titles = notes.take(3).map((n) => n.title).join('; ');
      parts.add('Catatan: $titles');
    }
    if (announcements.isNotEmpty) {
      final titles = announcements.take(2).map((a) => a.title).join('; ');
      parts.add('Pengumuman: $titles');
    }
    return parts.join(' | ');
  }
}

final aiChatNotifierProvider = NotifierProvider<AiChatNotifier, AiChatState>(
  AiChatNotifier.new,
);
