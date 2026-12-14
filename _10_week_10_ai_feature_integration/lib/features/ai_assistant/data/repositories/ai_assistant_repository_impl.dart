import '../../../../core/failures.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/repositories/ai_assistant_repository.dart';
import '../datasources/ai_local_cache_source.dart';
import '../datasources/gemini_remote_source.dart';

/// Repository coordinating local cache, Gemini API, and graceful offline fallback.
class AiAssistantRepositoryImpl implements AiAssistantRepository {
  const AiAssistantRepositoryImpl({
    required this.apiKeyVault,
    required this.cacheStore,
    required this.remoteGateway,
  });

  final ApiKeyVault apiKeyVault;
  final AiCacheStore cacheStore;
  final AiRemoteGateway remoteGateway;

  @override
  Future<({AiReply? reply, Failure? failure})> askAssistant({
    required String sanitizedPrompt,
    required String contextSummary,
    bool allowOfflineFallback = true,
  }) async {
    final cacheKey = _normalizeCacheKey(sanitizedPrompt, contextSummary);
    final cached = await cacheStore.readCachedReply(cacheKey);
    if (cached != null && cached.trim().isNotEmpty) {
      return (
        reply: AiReply(text: cached, source: AiReplySource.localCache),
        failure: null,
      );
    }

    final apiKey = await apiKeyVault.readApiKey();
    if (apiKey == null || apiKey.isEmpty) {
      if (!allowOfflineFallback) {
        return (
          reply: null,
          failure: const ValidationFailure(
            'API key AI belum diatur. Atur kunci di menu pengaturan atau aktifkan fallback offline.',
          ),
        );
      }
      return (
        reply: AiReply(
          text: _buildOfflineFallbackReply(
            prompt: sanitizedPrompt,
            contextSummary: contextSummary,
            reason: 'API key belum dikonfigurasi',
          ),
          source: AiReplySource.offlineFallback,
        ),
        failure: null,
      );
    }

    try {
      final replyText = await remoteGateway.generateReply(
        apiKey: apiKey,
        prompt: sanitizedPrompt,
        contextSummary: contextSummary,
      );
      await cacheStore.writeCachedReply(cacheKey, replyText);
      return (
        reply: AiReply(text: replyText, source: AiReplySource.geminiApi),
        failure: null,
      );
    } on Failure catch (failure) {
      if (!allowOfflineFallback) {
        return (reply: null, failure: failure);
      }
      return (
        reply: AiReply(
          text: _buildOfflineFallbackReply(
            prompt: sanitizedPrompt,
            contextSummary: contextSummary,
            reason: failure.message,
          ),
          source: AiReplySource.offlineFallback,
        ),
        failure: null,
      );
    }
  }

  String _normalizeCacheKey(String prompt, String contextSummary) {
    final p = prompt.trim().toLowerCase();
    final c = contextSummary.trim().toLowerCase();
    return '$p||${c.hashCode}';
  }

  String _buildOfflineFallbackReply({
    required String prompt,
    required String contextSummary,
    required String reason,
  }) {
    final lower = prompt.toLowerCase();
    if (lower.contains('ringkas') || lower.contains('catatan')) {
      final hasNotes = contextSummary.contains('Catatan:');
      final summaryLine = hasNotes
          ? contextSummary
          : 'Belum ada catatan tersimpan untuk diringkas.';
      return '[Mode Offline Fallback - $reason]\n'
          'Ringkasan data lokal Anda:\n$summaryLine';
    }
    if (lower.contains('pengumuman') || lower.contains('jadwal')) {
      return '[Mode Offline Fallback - $reason]\n'
          'Berdasarkan konteks kampus terbaru:\n'
          '${contextSummary.isEmpty ? 'Buka tab Pengumuman untuk melihat daftar lengkap.' : contextSummary}';
    }
    return '[Mode Offline Fallback - $reason]\n'
        'Layanan cloud AI tidak aktif, namun aplikasi tetap berjalan offline. '
        'Anda dapat meninjau catatan dan pengumuman lokal atau mengatur API key Gemini pada ikon kunci di pojok kanan atas.';
  }
}
