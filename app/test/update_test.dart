import 'package:flutter_test/flutter_test.dart';
import 'package:lazeyka/core/update.dart';

void main() {
  test('compareVersions is numeric per part', () {
    expect(compareVersions('0.10.0', '0.9.9'), 1);
    expect(compareVersions('0.4', '0.4.0'), 0);
    expect(compareVersions('0.4.0+5', '0.4.0'), 0);
    expect(compareVersions('0.3.9', '0.4.0'), -1);
  });

  group('parseManifest', () {
    Map<String, dynamic> manifest(String version, {String min = '0.1.0'}) => {
      'version': version,
      'min_version': min,
      'notes_ru': 'Исправления',
      'android_arm64': {'url': 'lazeyka-arm64.apk', 'sha256': 'ABC'},
    };

    test('newer build for this target, url relative to the manifest', () {
      final u = Updater.parseManifest(manifest('9.0.0'), 'android_arm64')!;
      expect(
        u.url.toString(),
        Updater.manifestUrl.resolve('lazeyka-arm64.apk').toString(),
      );
      expect(u.sha256, 'abc');
      expect(u.required, isFalse);
      expect(u.notes(false), 'Исправления');
    });

    test('min_version above the running one makes it required', () {
      expect(
        Updater.parseManifest(
          manifest('9.0.0', min: '9.0.0'),
          'android_arm64',
        )!.required,
        isTrue,
      );
    });

    test('same version or no build for the target: nothing', () {
      expect(
        Updater.parseManifest(manifest(appVersion), 'android_arm64'),
        isNull,
      );
      expect(Updater.parseManifest(manifest('9.0.0'), 'windows'), isNull);
    });
  });
}
