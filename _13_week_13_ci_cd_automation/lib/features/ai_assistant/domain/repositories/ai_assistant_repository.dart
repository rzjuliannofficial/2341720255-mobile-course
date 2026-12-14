import '../../../../core/failures.dart';
import '../entities/chat_message.dart';

/// Secure vault contract for reading, storing, and clearing the AI API key.
abstract interface class ApiKeyVault {
  Future<String?> readApiKey();
  Future<void> saveApiKey(String apiKey);
  Future<void> clearApiKey();
}

/// Repository contract for querying the campus AI assistant safely.
abstract interface class AiAssistantRepository {
  Future<({AiReply? reply, Failure? failure})> askAssistant({
    required String sanitizedPrompt,
    required String contextSummary,
    bool allowOfflineFallback = true,
  });
}
