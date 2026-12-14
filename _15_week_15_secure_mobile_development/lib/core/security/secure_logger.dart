import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

import '../monitoring/telemetry_sanitizer.dart';

/// Data classification tiers aligned with UU No. 27 Tahun 2022 (PDP) & OWASP M6.
enum DataClassification { publik, internal, konfidensial, terbatas }

/// Release-safe structured logger that suppresses verbose logs in release builds,
/// blocks [DataClassification.terbatas] payloads, and redacts PII/tokens.
class SecureLogger {
  SecureLogger({bool? isDebugMode}) : _isDebugMode = isDebugMode ?? kDebugMode;

  final bool _isDebugMode;
  final List<String> _recentEntries = [];

  List<String> get recentEntries => List<String>.unmodifiable(_recentEntries);

  /// Records a sanitized debug event. Returns `false` if suppressed by policy.
  bool log(
    String message, {
    DataClassification classification = DataClassification.internal,
    String name = 'app.security',
  }) {
    if (!_isDebugMode) {
      return false;
    }
    if (classification == DataClassification.terbatas) {
      return false;
    }
    final sanitized = TelemetrySanitizer.redact(message);
    final entry = '[${classification.name.toUpperCase()}] $sanitized';
    _recentEntries.insert(0, entry);
    developer.log(entry, name: name);
    return true;
  }
}
