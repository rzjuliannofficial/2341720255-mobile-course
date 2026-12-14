/// Sender role in an AI assistant conversation.
enum ChatRole { user, assistant }

/// Indicates where an AI reply originated for transparency and cost control.
enum AiReplySource { geminiApi, localCache, offlineFallback }

/// Immutable domain entity representing a single chat turn.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.role,
    required this.text,
    required this.timestamp,
    this.source,
    this.redactedPiiTypes = const [],
    this.isStreaming = false,
  });

  final String id;
  final ChatRole role;
  final String text;
  final DateTime timestamp;
  final AiReplySource? source;
  final List<String> redactedPiiTypes;
  final bool isStreaming;

  ChatMessage copyWith({
    String? id,
    ChatRole? role,
    String? text,
    DateTime? timestamp,
    AiReplySource? source,
    List<String>? redactedPiiTypes,
    bool? isStreaming,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      role: role ?? this.role,
      text: text ?? this.text,
      timestamp: timestamp ?? this.timestamp,
      source: source ?? this.source,
      redactedPiiTypes: redactedPiiTypes ?? this.redactedPiiTypes,
      isStreaming: isStreaming ?? this.isStreaming,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChatMessage &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          role == other.role &&
          text == other.text &&
          timestamp == other.timestamp &&
          source == other.source &&
          isStreaming == other.isStreaming;

  @override
  int get hashCode =>
      Object.hash(id, role, text, timestamp, source, isStreaming);
}

/// Immutable reply returned by [AiAssistantRepository].
class AiReply {
  const AiReply({
    required this.text,
    required this.source,
    this.hadRedactedPii = false,
  });

  final String text;
  final AiReplySource source;
  final bool hadRedactedPii;
}
