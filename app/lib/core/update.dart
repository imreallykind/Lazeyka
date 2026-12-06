import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'vpn.dart';

/// Keep in sync with pubspec.yaml `version`.
const appVersion = '2.2.1';

/// A newer build from the version manifest (MVP-TZ UPD-1).
class AppUpdate {
  const AppUpdate({
    required this.version,
    required this.minVersion,
    required this.notesRu,
    required this.notesEn,
    required this.url,
    required this.sha256,
  });

  final String version, minVersion, notesRu, notesEn;
  final Uri url;
  final String sha256;

  /// UPD-2: the running version is below `min_version`, "Later" is not offered.
  bool get required => compareVersions(appVersion, minVersion) < 0;

  String notes(bool ru) => ru ? notesRu : notesEn;
}

class UpdateHashMismatch implements Exception {}

/// "1.2.10" vs "1.2.9" by numeric parts; missing parts count as 0.
int compareVersions(String a, String b) {
  List<int> parts(String v) => [
    for (final p in v.split('+').first.split('.')) int.tryParse(p) ?? 0,
  ];
  final x = parts(a), y = parts(b);
  for (var i = 0; i < x.length || i < y.length; i++) {
    final d = (i < x.length ? x[i] : 0) - (i < y.length ? y[i] : 0);
    if (d != 0) return d.sign;
  }
  return 0;
}

/// Manifest:
/// `{"version", "min_version", "notes_ru", "notes_en",
///   "android_arm64" | "android_armv7" | "windows": {"url", "sha256"}}`;
/// `url` may be relative to the manifest.
class Updater {
  Updater._();

  static final manifestUrl = Uri.parse(
    const String.fromEnvironment(
      'UPDATE_MANIFEST_URL',
      defaultValue:
          'https://github.com/imreallykind/Lazeyka/releases/latest/download/version.json',
    ),
  );

  /// The newer build for this device, or null when up to date.
  static Future<AppUpdate?> check() async {
    final target = await Vpn.updateTarget();
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.getUrl(manifestUrl);
      request.headers.set(
        HttpHeaders.userAgentHeader,
        'Lazeyka/$appVersion (${Platform.operatingSystem})',
      );
      final response = await request.close().timeout(
        const Duration(seconds: 15),
      );
      if (response.statusCode != 200) {
        throw HttpException('manifest: ${response.statusCode}');
      }
      final j = jsonDecode(
        await response.transform(utf8.decoder).join(),
      ) as Map<String, dynamic>;
      return parseManifest(j, target);
    } finally {
      client.close(force: true);
    }
  }

  static AppUpdate? parseManifest(Map<String, dynamic> j, String target) {
    final version = '${j['version'] ?? ''}';
    final build = j[target];
    if (version.isEmpty || build is! Map) return null;
    if (compareVersions(version, appVersion) <= 0) return null;
    return AppUpdate(
      version: version,
      minVersion: '${j['min_version'] ?? '0'}',
      notesRu: '${j['notes_ru'] ?? ''}',
      notesEn: '${j['notes_en'] ?? j['notes_ru'] ?? ''}',
      url: manifestUrl.resolve('${build['url']}'),
      sha256: '${build['sha256']}'.toLowerCase(),
    );
  }

  /// UPD-3: downloads into the app's files dir and checks sha256.
  /// Throws [UpdateHashMismatch] for a damaged file.
  static Future<File> download(
    AppUpdate update,
    void Function(double progress) onProgress,
  ) async {
    final dir = Directory('${await Vpn.filesDir()}/update');
    if (await dir.exists()) await dir.delete(recursive: true);
    await dir.create(recursive: true);
    final file = File(
      '${dir.path}/${Vpn.isWindows ? 'Lazeyka-Setup.exe' : Platform.isMacOS ? 'Lazeyka.dmg' : 'lazeyka.apk'}',
    );
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final response = await (await client.getUrl(update.url)).close();
      if (response.statusCode != 200) {
        throw HttpException('download: ${response.statusCode}');
      }
      final total = response.contentLength;
      var received = 0;
      final sink = file.openWrite();
      await for (final chunk in response) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) onProgress(received / total);
      }
      await sink.close();
    } finally {
      client.close(force: true);
    }
    final digest = await sha256.bind(file.openRead()).first;
    if ('$digest' != update.sha256) {
      await file.delete();
      throw UpdateHashMismatch();
    }
    return file;
  }
}
