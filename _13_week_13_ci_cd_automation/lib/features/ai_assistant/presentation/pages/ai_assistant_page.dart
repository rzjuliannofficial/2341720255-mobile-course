import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../notes/presentation/providers/notes_providers.dart';
import '../../domain/usecases/send_ai_prompt.dart';
import '../providers/ai_assistant_providers.dart';
import '../widgets/api_key_dialog.dart';
import '../widgets/chat_message_bubble.dart';

/// Smart campus AI assistant page with secure API key, PII guard, and fallback.
class AiAssistantPage extends ConsumerStatefulWidget {
  const AiAssistantPage({super.key});

  @override
  ConsumerState<AiAssistantPage> createState() => _AiAssistantPageState();
}

class _AiAssistantPageState extends ConsumerState<AiAssistantPage> {
  final _promptController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _promptController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
      }
    });
  }

  Future<void> _openApiKeyDialog() async {
    final hasKey = ref.read(aiChatNotifierProvider).hasApiKey;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => ApiKeyDialog(
        hasExistingKey: hasKey,
        onSave: (key) =>
            ref.read(aiChatNotifierProvider.notifier).saveApiKey(key),
        onClear: () => ref.read(aiChatNotifierProvider.notifier).clearApiKey(),
      ),
    );
    if (!mounted || saved == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          saved
              ? 'API key disimpan terenkripsi di Secure Storage.'
              : 'API key dihapus; asisten memakai mode fallback offline.',
        ),
      ),
    );
  }

  Future<void> _sendPrompt([String? presetPrompt]) async {
    final text = presetPrompt ?? _promptController.text;
    if (presetPrompt == null) {
      _promptController.clear();
    }
    await ref.read(aiChatNotifierProvider.notifier).sendMessage(text);
  }

  @override
  Widget build(BuildContext context) {
    final chatState = ref.watch(aiChatNotifierProvider);
    final clock = ref.watch(appClockProvider);
    final themeMode = ref.watch(themeModeProvider);

    ref.listen<int>(
      aiChatNotifierProvider.select((s) => s.messages.length),
      (_, _) => _scrollToBottom(),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Asisten AI Kampus',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            Text(
              'Minggu 10: Gemini API, PII Guard & Fallback',
              style: TextStyle(fontSize: 12, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('ai-key-settings-button'),
            icon: Icon(
              chatState.hasApiKey
                  ? Icons.verified_user
                  : Icons.vpn_key_outlined,
            ),
            tooltip: 'Pengaturan API Key',
            onPressed: _openApiKeyDialog,
          ),
          IconButton(
            icon: Icon(
              themeMode == ThemeMode.dark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
            ),
            tooltip: 'Ubah Tema',
            onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
          ),
          if (chatState.messages.isNotEmpty)
            IconButton(
              key: const Key('clear-chat-button'),
              icon: const Icon(Icons.delete_sweep_outlined),
              tooltip: 'Bersihkan Percakapan',
              onPressed: () =>
                  ref.read(aiChatNotifierProvider.notifier).clearChat(),
            ),
        ],
      ),
      body: Column(
        children: [
          _AiStatusStrip(
            hasApiKey: chatState.hasApiKey,
            requestsToday: chatState.requestsToday,
            allowOfflineFallback: chatState.allowOfflineFallback,
            onToggleFallback: (val) => ref
                .read(aiChatNotifierProvider.notifier)
                .setAllowOfflineFallback(val),
          ),
          if (chatState.errorMessage != null)
            _AiErrorBanner(
              message: chatState.errorMessage!,
              onDismiss: () =>
                  ref.read(aiChatNotifierProvider.notifier).dismissError(),
            ),
          Expanded(
            child: chatState.messages.isEmpty
                ? _AiEmptyState(onSelectPrompt: (prompt) => _sendPrompt(prompt))
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(12),
                    itemCount: chatState.messages.length,
                    itemBuilder: (_, index) => ChatMessageBubble(
                      message: chatState.messages[index],
                      clock: clock,
                    ),
                  ),
          ),
          if (chatState.isGenerating)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: LinearProgressIndicator(minHeight: 2),
            ),
          _PromptComposer(
            controller: _promptController,
            isGenerating: chatState.isGenerating,
            onSend: () => _sendPrompt(),
          ),
        ],
      ),
    );
  }
}

class _AiStatusStrip extends StatelessWidget {
  const _AiStatusStrip({
    required this.hasApiKey,
    required this.requestsToday,
    required this.allowOfflineFallback,
    required this.onToggleFallback,
  });

  final bool hasApiKey;
  final int requestsToday;
  final bool allowOfflineFallback;
  final ValueChanged<bool> onToggleFallback;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
        border: Border(
          bottom: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const _InfoTag(icon: Icons.security, label: 'PII Guard Aktif'),
          _InfoTag(
            icon: hasApiKey ? Icons.cloud_done_outlined : Icons.cloud_off,
            label: hasApiKey ? 'Key Tersimpan' : 'Tanpa Key (Fallback)',
          ),
          _InfoTag(
            icon: Icons.speed,
            label: 'Kuota: $requestsToday/${SendAiPrompt.dailyRequestLimit}',
          ),
          FilterChip(
            key: const Key('fallback-mode-chip'),
            label: const Text(
              'Fallback Offline',
              style: TextStyle(fontSize: 11),
            ),
            selected: allowOfflineFallback,
            onSelected: onToggleFallback,
          ),
        ],
      ),
    );
  }
}

class _InfoTag extends StatelessWidget {
  const _InfoTag({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: theme.colorScheme.primary),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _AiErrorBanner extends StatelessWidget {
  const _AiErrorBanner({required this.message, required this.onDismiss});

  final String message;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MaterialBanner(
      backgroundColor: theme.colorScheme.errorContainer,
      leading: Icon(
        Icons.warning_amber_rounded,
        color: theme.colorScheme.error,
      ),
      content: Text(
        message,
        style: TextStyle(
          fontSize: 12.5,
          color: theme.colorScheme.onErrorContainer,
        ),
      ),
      actions: [TextButton(onPressed: onDismiss, child: const Text('Tutup'))],
    );
  }
}

class _AiEmptyState extends StatelessWidget {
  const _AiEmptyState({required this.onSelectPrompt});

  final ValueChanged<String> onSelectPrompt;

  static const _quickPrompts = [
    'Ringkas catatan saya saat ini',
    'Apa jadwal pengumuman penting?',
    'Jelaskan aturan dependency Clean Architecture',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.forum_outlined,
              size: 56,
              color: theme.colorScheme.primary.withValues(alpha: 0.7),
            ),
            const SizedBox(height: 12),
            Text(
              'Asisten Akademik Siap Membantu',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Kirim pertanyaan tentang catatan kuliah atau pengumuman kampus. Data NIK, telepon, dan email otomatis disamarkan sebelum dikirim ke cloud AI.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: _quickPrompts
                  .map(
                    (prompt) => ActionChip(
                      label: Text(prompt, style: const TextStyle(fontSize: 12)),
                      onPressed: () => onSelectPrompt(prompt),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _PromptComposer extends StatelessWidget {
  const _PromptComposer({
    required this.controller,
    required this.isGenerating,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool isGenerating;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          border: Border(
            top: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('ai-prompt-field'),
                controller: controller,
                enabled: !isGenerating,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onSend(),
                decoration: InputDecoration(
                  hintText: 'Tanya asisten kampus...',
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              key: const Key('ai-send-button'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(48, 48),
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: isGenerating ? null : onSend,
              child: const Icon(Icons.send),
            ),
          ],
        ),
      ),
    );
  }
}
