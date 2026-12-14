import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../../core/failures.dart';
import '../../domain/entities/ai_prompt_guard.dart';

/// Remote gateway calling Google Gemini `generateContent` via `package:http`.
abstract interface class AiRemoteGateway {
  Future<String> generateReply({
    required String apiKey,
    required String prompt,
    required String contextSummary,
  });
}

/// HTTP implementation of [AiRemoteGateway] with timeout and status mapping.
class GeminiRemoteSource implements AiRemoteGateway {
  GeminiRemoteSource({
    required this._client,
    this.timeout = const Duration(seconds: 12),
    this.endpoint = 'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent',
  });

  final http.Client _client;
  final Duration timeout;
  final String endpoint;

  @override
  Future<String> generateReply({
    required String apiKey,
    required String prompt,
    required String contextSummary,
  }) async {
    final fullUserContent = contextSummary.trim().isEmpty
        ? prompt
        : 'Konteks ringkas:\n$contextSummary\n\nPertanyaan: $prompt';

    final uri = Uri.parse('$endpoint?key=$apiKey');
    try {
      final response = await _client
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'systemInstruction': {
                'parts': [
                  {'text': AiPromptGuard.systemPrompt},
                ],
              },
              'contents': [
                {
                  'parts': [
                    {'text': fullUserContent},
                  ],
                },
              ],
            }),
          )
          .timeout(timeout);

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as Map<String, Object?>;
        final candidates = decoded['candidates'] as List<Object?>?;
        final first = candidates?.firstOrNull as Map<String, Object?>?;
        final content = first?['content'] as Map<String, Object?>?;
        final parts = content?['parts'] as List<Object?>?;
        final text = (parts?.firstOrNull as Map<String, Object?>?)?['text'];
        if (text is String && text.trim().isNotEmpty) {
          return text.trim();
        }
        throw const ServerFailure('Respons AI kosong atau tidak dapat dibaca.');
      }

      if (response.statusCode == 401 || response.statusCode == 403) {
        throw const ServerFailure(
          'API key AI tidak valid atau belum memiliki izin.',
        );
      }
      if (response.statusCode == 429) {
        throw const ServerFailure(
          'Batas permintaan Gemini API terlampaui (429). Coba sebentar lagi.',
        );
      }
      throw ServerFailure(
        'Layanan AI mengembalikan status ${response.statusCode}.',
      );
    } on Failure {
      rethrow;
    } on TimeoutException {
      throw const NetworkFailure(
        'Koneksi ke layanan AI habis waktu (timeout).',
      );
    } catch (e) {
      throw NetworkFailure('Tidak dapat menghubungi layanan AI: $e');
    }
  }
}
