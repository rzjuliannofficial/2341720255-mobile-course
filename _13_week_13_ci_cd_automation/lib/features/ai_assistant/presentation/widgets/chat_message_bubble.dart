import 'package:flutter/material.dart';

import '../../../../core/clock.dart';
import '../../../../core/format.dart';
import '../../domain/entities/chat_message.dart';

/// Displays a single user or assistant chat bubble with source & PII badges.
class ChatMessageBubble extends StatelessWidget {
  const ChatMessageBubble({
    super.key,
    required this.message,
    required this.clock,
  });

  final ChatMessage message;
  final AppClock clock;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isUser = message.role == ChatRole.user;
    final isDark = theme.brightness == Brightness.dark;

    final bubbleColor = isUser
        ? theme.colorScheme.primary
        : (isDark ? const Color(0xFF1E293B) : Colors.white);
    final textColor = isUser ? Colors.white : theme.colorScheme.onSurface;
    final borderColor = isUser
        ? theme.colorScheme.primary
        : theme.colorScheme.outlineVariant;

    return Align(
      alignment: isUser
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 330),
        child: Card(
          margin: const EdgeInsets.only(bottom: 10),
          color: bubbleColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: borderColor, width: 0.9),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      isUser ? 'Anda' : 'Asisten Kampus',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: isUser
                            ? Colors.white70
                            : theme.colorScheme.primary,
                      ),
                    ),
                    if (!isUser && message.source != null)
                      _SourceBadge(source: message.source!),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  message.text.isEmpty && message.isStreaming
                      ? 'Menyusun respons...'
                      : message.text,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.4,
                    color: textColor,
                  ),
                ),
                if (isUser && message.redactedPiiTypes.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black26,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'Privasi: ${message.redactedPiiTypes.join(", ")} disamarkan otomatis',
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  formatTimeAgo(message.timestamp, clock: clock),
                  style: TextStyle(
                    fontSize: 10.5,
                    color: isUser
                        ? Colors.white70
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SourceBadge extends StatelessWidget {
  const _SourceBadge({required this.source});

  final AiReplySource source;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (label, bg, fg) = switch (source) {
      AiReplySource.geminiApi => (
        'Gemini API',
        isDark ? const Color(0xFF064E3B) : const Color(0xFFD1FAE5),
        isDark ? const Color(0xFFA7F3D0) : const Color(0xFF065F46),
      ),
      AiReplySource.localCache => (
        'Cache Lokal',
        isDark ? const Color(0xFF1E3A8A) : const Color(0xFFDBEAFE),
        isDark ? const Color(0xFFBFDBFE) : const Color(0xFF1E40AF),
      ),
      AiReplySource.offlineFallback => (
        'Fallback Offline',
        isDark ? const Color(0xFF451A03) : const Color(0xFFFEF3C7),
        isDark ? const Color(0xFFFDE68A) : const Color(0xFF92400E),
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}
