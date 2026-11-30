import 'dart:io';

/// App event log (LOG-1): logs/app.log next to the core's logs/xray.log, ~1 MB with one rotation.
class AppLog {
  AppLog._();

  static String? _dir;
  static const _maxBytes = 1 << 20;

  static void init(String logDir) {
    _dir = logDir;
    Directory(logDir).createSync(recursive: true);
  }

  static void add(String message) {
    final dir = _dir;
    if (dir == null) return;
    try {
      final file = File('$dir/app.log');
      if (file.existsSync() && file.lengthSync() > _maxBytes) {
        file.renameSync('$dir/app.log.1');
      }
      file.writeAsStringSync(
        '${DateTime.now().toIso8601String()} $message\n',
        mode: FileMode.append,
      );
    } catch (_) {}
  }

  static String read() {
    final dir = _dir;
    if (dir == null) return '';
    final buffer = StringBuffer();
    for (final name in ['app.log.1', 'app.log']) {
      final f = File('$dir/$name');
      if (f.existsSync()) buffer.write(f.readAsStringSync());
    }
    final text = buffer.toString();
    return text.length > 128 * 1024
        ? text.substring(text.length - 128 * 1024)
        : text;
  }
}

final _uuid = RegExp(
  r'[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}',
);
final _secretFields = RegExp(
  r'"(id|password|publicKey|shortId|privateKey|secretKey|preSharedKey|pass|auth)"\s*:\s*"[^"]*"',
);
final _subPath = RegExp(r'(/sub/|/json/)[A-Za-z0-9_-]+');

/// LOG-1: UUIDs, passwords, keys and subscription ids are masked before showing or sharing.
String maskSecrets(String text) => text
    .replaceAll(_uuid, '********-****-****-****-************')
    .replaceAllMapped(_secretFields, (m) => '"${m[1]}": "***"')
    .replaceAllMapped(_subPath, (m) => '${m[1]}***');
