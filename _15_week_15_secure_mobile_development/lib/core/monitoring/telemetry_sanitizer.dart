/// Sanitizes telemetry text and analytics parameters before recording or
/// sharing logs for crash triage (including AI-assisted log analysis).
abstract final class TelemetrySanitizer {
  static final RegExp _emailPattern = RegExp(
    r'[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}',
  );
  static final RegExp _bearerPattern = RegExp(
    r'Bearer\s+[A-Za-z0-9\-._~+/]+=*',
    caseSensitive: false,
  );
  static final RegExp _jwtPattern = RegExp(
    r'eyJ[A-Za-z0-9_-]+\.eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+',
  );
  static final RegExp _apiKeyPattern = RegExp(r'AIza[0-9A-Za-z\-_]{20,}');
  static final RegExp _nikPattern = RegExp(r'\b\d{16}\b');
  static final RegExp _phonePattern = RegExp(r'(?:\+62|62|08)\d{8,12}');
  static final RegExp _urlCredPattern = RegExp(r'https?://[^/\s:@]+:[^/\s@]+@');

  static const Set<String> _blockedKeys = {
    'email',
    'password',
    'token',
    'access_token',
    'refresh_token',
    'authorization',
    'api_key',
    'secret',
    'nik',
    'phone',
    'user_id',
  };

  /// Redacts credentials, tokens, emails, phone numbers, and NIKs from [raw].
  static String redact(String raw) {
    return raw
        .replaceAll(_urlCredPattern, 'https://[REDACTED_CRED]@')
        .replaceAll(_bearerPattern, 'Bearer [REDACTED_TOKEN]')
        .replaceAll(_jwtPattern, '[REDACTED_JWT]')
        .replaceAll(_apiKeyPattern, '[REDACTED_API_KEY]')
        .replaceAll(_emailPattern, '[REDACTED_EMAIL]')
        .replaceAll(_nikPattern, '[REDACTED_NIK]')
        .replaceAll(_phonePattern, '[REDACTED_PHONE]');
  }

  /// Drops sensitive parameter keys and redacts any string parameter values.
  static Map<String, Object> sanitizeParams(Map<String, Object> params) {
    final cleaned = <String, Object>{};
    for (final entry in params.entries) {
      final normalizedKey = entry.key.trim().toLowerCase();
      if (_blockedKeys.contains(normalizedKey)) {
        continue;
      }
      final value = entry.value;
      cleaned[entry.key] = value is String ? redact(value) : value;
    }
    return Map<String, Object>.unmodifiable(cleaned);
  }
}
