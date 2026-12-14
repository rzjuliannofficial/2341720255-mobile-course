import '../../../../core/failures.dart';
import '../entities/ai_prompt_guard.dart';
import '../entities/chat_message.dart';
import '../repositories/ai_assistant_repository.dart';

/// Use case: validates input, enforces daily quota, masks PII, and sends prompt.
class SendAiPrompt {
  const SendAiPrompt(this._repository);

  final AiAssistantRepository _repository;

  /// Maximum requests allowed per day to control cloud API cost.
  static const dailyRequestLimit = 20;

  Future<
    ({
      AiReply? reply,
      String sanitizedPrompt,
      List<String> redactedTypes,
      Failure? failure,
    })
  >
  call({
    required String rawPrompt,
    required int requestsUsedToday,
    String contextSummary = '',
    bool allowOfflineFallback = true,
  }) async {
    final trimmed = rawPrompt.trim();
    if (trimmed.isEmpty) {
      return (
        reply: null,
        sanitizedPrompt: '',
        redactedTypes: const <String>[],
        failure: const ValidationFailure('Pertanyaan AI tidak boleh kosong.'),
      );
    }

    if (trimmed.length > 500) {
      return (
        reply: null,
        sanitizedPrompt: '',
        redactedTypes: const <String>[],
        failure: const ValidationFailure(
          'Pertanyaan maksimal 500 karakter untuk menghemat token.',
        ),
      );
    }

    if (requestsUsedToday >= dailyRequestLimit) {
      return (
        reply: null,
        sanitizedPrompt: '',
        redactedTypes: const <String>[],
        failure: const ValidationFailure(
          'Batas kuota harian 20 permintaan tercapai. Gunakan cache atau coba besok.',
        ),
      );
    }

    final guard = AiPromptGuard.sanitizePrompt(trimmed);
    final result = await _repository.askAssistant(
      sanitizedPrompt: guard.sanitizedText,
      contextSummary: contextSummary,
      allowOfflineFallback: allowOfflineFallback,
    );

    if (result.failure != null || result.reply == null) {
      return (
        reply: null,
        sanitizedPrompt: guard.sanitizedText,
        redactedTypes: guard.redactedTypes,
        failure:
            result.failure ??
            const ServerFailure('Gagal memperoleh respons dari asisten AI.'),
      );
    }

    return (
      reply: result.reply!.hadRedactedPii || guard.redactedTypes.isEmpty
          ? result.reply
          : AiReply(
              text: result.reply!.text,
              source: result.reply!.source,
              hadRedactedPii: true,
            ),
      sanitizedPrompt: guard.sanitizedText,
      redactedTypes: guard.redactedTypes,
      failure: null,
    );
  }
}
