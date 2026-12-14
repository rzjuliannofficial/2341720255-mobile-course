import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../domain/repositories/ai_assistant_repository.dart';

/// Secure vault backed by Android Keystore / iOS Keychain via [FlutterSecureStorage].
class SecureApiKeyVault implements ApiKeyVault {
  const SecureApiKeyVault({this._storage = const FlutterSecureStorage()});

  static const apiKeyStorageKey = 'ai_api_key';

  final FlutterSecureStorage _storage;

  @override
  Future<String?> readApiKey() async {
    try {
      final value = await _storage.read(key: apiKeyStorageKey);
      if (value == null || value.trim().isEmpty) return null;
      return value.trim();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveApiKey(String apiKey) async {
    final trimmed = apiKey.trim();
    if (trimmed.isEmpty) {
      await clearApiKey();
      return;
    }
    await _storage.write(key: apiKeyStorageKey, value: trimmed);
  }

  @override
  Future<void> clearApiKey() async {
    await _storage.delete(key: apiKeyStorageKey);
  }
}
