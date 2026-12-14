/// Defensive input and object-level authorization checks (OWASP M3 & M4).
abstract final class InputSecurityGuard {
  static final RegExp _controlChars = RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]');

  /// Sanitizes user text and rejects null bytes, control chars, or oversize data.
  static String validateTextInput(
    String raw, {
    required int maxLength,
    String fieldName = 'input',
  }) {
    if (_controlChars.hasMatch(raw)) {
      throw ArgumentError('$fieldName mengandung karakter kontrol tidak sah.');
    }
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('$fieldName tidak boleh kosong.');
    }
    if (trimmed.length > maxLength) {
      throw ArgumentError(
        '$fieldName melebihi batas $maxLength karakter (${trimmed.length}).',
      );
    }
    return trimmed;
  }

  /// Client-side ownership mirror (server remains the authoritative enforcer)
  /// to guard against IDOR when rendering or mutating user-scoped records.
  static void assertOwnerAccess({
    required String? currentUserId,
    required String resourceOwnerId,
  }) {
    if (currentUserId == null ||
        currentUserId.trim().isEmpty ||
        currentUserId != resourceOwnerId) {
      throw StateError(
        'Akses ditolak (403): objek bukan milik pengguna yang terautentikasi.',
      );
    }
  }
}
