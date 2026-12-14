import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';

/// Enforces HTTPS-only endpoints and strict TLS certificate validation / pinning.
abstract final class PinnedDioFactory {
  /// Validates [baseUrl] uses HTTPS without embedded userinfo credentials.
  static Uri validateHttpsBaseUrl(String baseUrl) {
    final uri = Uri.tryParse(baseUrl.trim());
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw ArgumentError.value(
        baseUrl,
        'baseUrl',
        'Cleartext HTTP atau URL tidak valid ditolak; wajib HTTPS.',
      );
    }
    if (uri.userInfo.isNotEmpty) {
      throw ArgumentError.value(
        baseUrl,
        'baseUrl',
        'Kredensial tidak boleh ditanam di dalam URL.',
      );
    }
    return uri;
  }

  /// Builds a [Dio] client with strict TLS validation and optional CA pinning.
  ///
  /// When [pinnedCaBytes] is supplied, only certificates anchored to the pinned
  /// CA are trusted (`withTrustedRoots: false`). `badCertificateCallback` always
  /// returns `false` so untrusted certificates are never accepted.
  static Dio buildPinnedDio({
    required String baseUrl,
    List<int>? pinnedCaBytes,
  }) {
    final validUri = validateHttpsBaseUrl(baseUrl);
    final SecurityContext? context =
        pinnedCaBytes != null && pinnedCaBytes.isNotEmpty
        ? (SecurityContext(withTrustedRoots: false)
            ..setTrustedCertificatesBytes(pinnedCaBytes))
        : null;

    final dio = Dio(
      BaseOptions(
        baseUrl: validUri.toString(),
        connectTimeout: const Duration(seconds: 8),
        receiveTimeout: const Duration(seconds: 8),
        headers: const {'Accept': 'application/json'},
      ),
    );

    dio.httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () {
        final client = context != null
            ? HttpClient(context: context)
            : HttpClient();
        client.badCertificateCallback = (_, _, _) => false;
        return client;
      },
    );

    return dio;
  }
}
