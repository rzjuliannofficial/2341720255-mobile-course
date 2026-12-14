import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Parsed Semantic Versioning value (`major.minor.patch+buildNumber`).
class SemVer {
  const SemVer({
    required this.major,
    required this.minor,
    required this.patch,
    required this.buildNumber,
  });

  final int major;
  final int minor;
  final int patch;
  final int buildNumber;

  /// Parses strings like `1.1.0+13` into a validated [SemVer].
  factory SemVer.parse(String raw) {
    final trimmed = raw.trim();
    final parts = trimmed.split('+');
    if (parts.length != 2) {
      throw FormatException(
        'Format versi harus major.minor.patch+build, ditemukan: "$raw"',
      );
    }
    final versionParts = parts[0].split('.');
    if (versionParts.length != 3) {
      throw FormatException(
        'Versi semantik harus memiliki 3 segmen (major.minor.patch): "$raw"',
      );
    }
    final major = int.tryParse(versionParts[0]);
    final minor = int.tryParse(versionParts[1]);
    final patch = int.tryParse(versionParts[2]);
    final buildNumber = int.tryParse(parts[1]);

    if (major == null ||
        minor == null ||
        patch == null ||
        buildNumber == null ||
        major < 0 ||
        minor < 0 ||
        patch < 0 ||
        buildNumber <= 0) {
      throw FormatException('Komponen versi tidak valid: "$raw"');
    }

    return SemVer(
      major: major,
      minor: minor,
      patch: patch,
      buildNumber: buildNumber,
    );
  }

  /// Semantic version without build metadata, e.g. `1.1.0`.
  String get versionName => '$major.$minor.$patch';

  /// Full pubspec version string, e.g. `1.1.0+13`.
  String get fullVersion => '$versionName+$buildNumber';

  /// Git tag convention tied to a verified commit, e.g. `v1.1.0`.
  String get gitTag => 'v$versionName';

  /// Returns next patch candidate with incremented monotonic build number.
  SemVer nextPatch() => SemVer(
    major: major,
    minor: minor,
    patch: patch + 1,
    buildNumber: buildNumber + 1,
  );

  /// Returns next minor release with incremented monotonic build number.
  SemVer nextMinor() => SemVer(
    major: major,
    minor: minor + 1,
    patch: 0,
    buildNumber: buildNumber + 1,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SemVer &&
          major == other.major &&
          minor == other.minor &&
          patch == other.patch &&
          buildNumber == other.buildNumber;

  @override
  int get hashCode => Object.hash(major, minor, patch, buildNumber);
}

/// Public compile-time build configuration injected via `--dart-define`.
///
/// Values compiled via `--dart-define` can be extracted from client binaries
/// and MUST only hold public environment configuration, never secrets.
class AppBuildConfig {
  const AppBuildConfig({
    required this.environment,
    required this.version,
    required this.gitSha,
    required this.apiBaseUrl,
  });

  final String environment;
  final SemVer version;
  final String gitSha;
  final String apiBaseUrl;

  /// Reads compile-time `--dart-define` values with safe local defaults.
  factory AppBuildConfig.fromEnvironment() {
    const env = String.fromEnvironment('APP_ENV', defaultValue: 'development');
    const rawVersion = String.fromEnvironment(
      'APP_VERSION',
      defaultValue: '1.3.0+15',
    );
    const sha = String.fromEnvironment('GIT_SHA', defaultValue: 'local-dev');
    const baseUrl = String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: 'https://jsonplaceholder.typicode.com',
    );

    return AppBuildConfig(
      environment: env,
      version: SemVer.parse(rawVersion),
      gitSha: sha,
      apiBaseUrl: baseUrl,
    );
  }

  /// Validates that [apiBaseUrl] uses HTTPS and contains no embedded credentials.
  bool get hasSafePublicConfig {
    final uri = Uri.tryParse(apiBaseUrl);
    if (uri == null || uri.scheme != 'https') {
      return false;
    }
    return uri.userInfo.isEmpty && !apiBaseUrl.contains('AIza');
  }
}

/// Provides compile-time build metadata across the app and tests.
final appBuildConfigProvider = Provider<AppBuildConfig>(
  (ref) => AppBuildConfig.fromEnvironment(),
);
