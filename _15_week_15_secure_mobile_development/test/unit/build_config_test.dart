import 'package:_15_week_15_secure_mobile_development/core/config/app_build_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SemVer', () {
    test('parses valid major.minor.patch+build and computes next versions', () {
      final v = SemVer.parse('1.1.0+13');

      expect(v.major, 1);
      expect(v.minor, 1);
      expect(v.patch, 0);
      expect(v.buildNumber, 13);
      expect(v.versionName, '1.1.0');
      expect(v.fullVersion, '1.1.0+13');
      expect(v.gitTag, 'v1.1.0');
      expect(
        v.nextPatch(),
        const SemVer(major: 1, minor: 1, patch: 1, buildNumber: 14),
      );
      expect(
        v.nextMinor(),
        const SemVer(major: 1, minor: 2, patch: 0, buildNumber: 14),
      );
    });

    test(
      'throws FormatException for malformed version or non-positive build',
      () {
        expect(() => SemVer.parse('1.1.0'), throwsFormatException);
        expect(() => SemVer.parse('1.1+13'), throwsFormatException);
        expect(() => SemVer.parse('1.1.0+0'), throwsFormatException);
        expect(() => SemVer.parse('-1.0.0+1'), throwsFormatException);
      },
    );
  });

  group('AppBuildConfig', () {
    test('loads safe default environment metadata', () {
      final config = AppBuildConfig.fromEnvironment();

      expect(config.environment, 'development');
      expect(config.version.fullVersion, '1.3.0+15');
      expect(config.hasSafePublicConfig, isTrue);
    });

    test('rejects cleartext HTTP or embedded credentials in public config', () {
      const insecureHttp = AppBuildConfig(
        environment: 'staging',
        version: SemVer(major: 1, minor: 1, patch: 0, buildNumber: 13),
        gitSha: 'abc1234',
        apiBaseUrl: 'http://api.example.ac.id',
      );
      const leakedCreds = AppBuildConfig(
        environment: 'staging',
        version: SemVer(major: 1, minor: 1, patch: 0, buildNumber: 13),
        gitSha: 'abc1234',
        apiBaseUrl: 'https://user:secret@api.example.ac.id',
      );

      expect(insecureHttp.hasSafePublicConfig, isFalse);
      expect(leakedCreds.hasSafePublicConfig, isFalse);
    });
  });
}
