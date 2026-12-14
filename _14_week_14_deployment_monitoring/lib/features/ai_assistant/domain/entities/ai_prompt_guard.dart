/// Pure Dart privacy redaction and prompt construction guard.
/// Strips sensitive PII (NIK, phone numbers, email, bearer tokens) before API calls.
abstract final class AiPromptGuard {
  static final _nikPattern = RegExp(r'\b\d{16}\b');
  static final _phonePattern = RegExp(r'(?:\+62|62|0)8\d{7,11}\b');
  static final _emailPattern = RegExp(
    r'\b[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}\b',
  );
  static final _bearerPattern = RegExp(r'\bAIza[0-9A-Za-z\-_]{20,}\b');

  /// Standard system prompt keeping replies concise and safe in Indonesian.
  static const systemPrompt =
      'Kamu asisten akademik kampus Polinema yang ramah. '
      'Jawab singkat dalam Bahasa Indonesia (maksimal 3 kalimat), '
      'gunakan hanya konteks catatan/pengumuman terlampir, dan jangan pernah '
      'meminta atau mengulang data pribadi sensitif.';

  /// Redacts known PII patterns and reports which categories were masked.
  static ({String sanitizedText, List<String> redactedTypes}) sanitizePrompt(
    String rawInput,
  ) {
    var result = rawInput.trim();
    final redacted = <String>[];

    if (_nikPattern.hasMatch(result)) {
      result = result.replaceAll(_nikPattern, '[NIK_DISAMARKAN]');
      redacted.add('NIK');
    }
    if (_phonePattern.hasMatch(result)) {
      result = result.replaceAll(_phonePattern, '[TELEPON_DISAMARKAN]');
      redacted.add('Telepon');
    }
    if (_emailPattern.hasMatch(result)) {
      result = result.replaceAll(_emailPattern, '[EMAIL_DISAMARKAN]');
      redacted.add('Email');
    }
    if (_bearerPattern.hasMatch(result)) {
      result = result.replaceAll(_bearerPattern, '[KEY_DISAMARKAN]');
      redacted.add('API Key');
    }

    return (
      sanitizedText: result,
      redactedTypes: List<String>.unmodifiable(redacted),
    );
  }
}
