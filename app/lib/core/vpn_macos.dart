import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';

import '../l10n/l10n.dart';
import 'vpn.dart';
import 'vpn_backend.dart';
import 'win_shell.dart';

/// macOS platform backend powered by the bundled `lazeyka-core` Go binary.
///
/// - System Proxy mode runs as the current user (no admin password needed).
/// - TUN mode elevates `lazeyka-core` once via macOS authorization prompt.
/// - Subscriptions (`subs`) are stored in the macOS Keychain.
/// - No Xcode NetworkExtension or paid Apple Developer account required.
class MacosVpnBackend extends VpnBackend {
  static const _apiHost = '127.0.0.1';
  static const _apiPort = 47392;
  static const _keychainService = 'com.lazeyka.app';
  static const _launchAgentId = 'com.lazeyka.app';

  final _stateController = StreamController<VpnStatus>.broadcast();
  Timer? _pollTimer;
  VpnStatus _lastStatus = const VpnStatus(VpnState.disconnected);
  Process? _proxyProcess;
  bool _runningAsTun = false;
  Map<String, String>? _prefs;

  static String get _home => Platform.environment['HOME'] ?? '/tmp';

  static String get appSupportDir => '$_home/Library/Application Support/Lazeyka';

  static String get _tokenPath => '$appSupportDir/token';

  static File get _prefsFile => File('$appSupportDir/prefs.json');

  static File get _launchAgentFile =>
      File('$_home/Library/LaunchAgents/$_launchAgentId.plist');

  /// Locates `lazeyka-core` next to the app executable inside
  /// `Lazeyka.app/Contents/MacOS/` (or dev build output).
  static String get _coreBinary {
    final exeDir = File(Platform.resolvedExecutable).parent.path;
    final bundled = '$exeDir/lazeyka-core';
    if (File(bundled).existsSync()) return bundled;
    // Fallback for local development.
    final dev = '${Directory.current.path}/../build/macos-core/lazeyka-core';
    if (File(dev).existsSync()) return dev;
    return bundled;
  }

  @override
  Stream<VpnStatus> get states {
    _ensurePolling();
    return _stateController.stream;
  }

  void _ensurePolling() {
    if (_pollTimer != null) return;
    _pollTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      final s = await currentState();
      if (s.state != _lastStatus.state || s.error != _lastStatus.error) {
        _lastStatus = s;
        _stateController.add(s);
      }
    });
  }

  Future<String> _ensureToken() async {
    final file = File(_tokenPath);
    if (await file.exists()) {
      final existing = (await file.readAsString()).trim();
      if (existing.isNotEmpty) return existing;
    }
    await Directory(appSupportDir).create(recursive: true);
    final rng = Random.secure();
    final bytes = List<int>.generate(24, (_) => rng.nextInt(256));
    final token = base64UrlEncode(bytes);
    await file.writeAsString(token, flush: true);
    await Process.run('chmod', ['600', _tokenPath]);
    return token;
  }

  Future<String> _invokeCore(
    String method,
    Map<String, dynamic> payload, {
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final request = jsonEncode({
      'apiVersion': 3,
      'method': method,
      'payload': payload,
    });
    final proc = await Process.start(_coreBinary, ['invoke']);
    proc.stdin.write(request);
    await proc.stdin.close();
    final stdoutFuture = proc.stdout.transform(utf8.decoder).join();
    await proc.stderr.drain<void>();
    final code = await proc.exitCode.timeout(
      timeout,
      onTimeout: () {
        proc.kill();
        return -1;
      },
    );
    if (code != 0) return '';
    return await stdoutFuture;
  }

  Future<Map<String, dynamic>?> _api(
    String method,
    String path, {
    String? body,
  }) async {
    final tokenFile = File(_tokenPath);
    if (!await tokenFile.exists()) return null;
    final token = (await tokenFile.readAsString()).trim();
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 2);
    try {
      final req = await client
          .open(method, _apiHost, _apiPort, path)
          .timeout(const Duration(seconds: 3));
      req.headers.set('X-Lazeyka-Token', token);
      if (body != null) {
        req.headers.contentType = ContentType.json;
        req.write(body);
      }
      final res = await req.close().timeout(const Duration(seconds: 5));
      final text = await res.transform(utf8.decoder).join();
      if (res.statusCode != 200) return null;
      return text.isEmpty
          ? const <String, dynamic>{}
          : (jsonDecode(text) as Map).cast<String, dynamic>();
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<bool> _waitForApi() async {
    for (var i = 0; i < 30; i++) {
      if (await _api('GET', '/state') != null) return true;
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
    return false;
  }

  Future<void> _stopRunningCore() async {
    await _api('POST', '/shutdown');
    _proxyProcess?.kill();
    _proxyProcess = null;
    await Future<void>.delayed(const Duration(milliseconds: 150));
  }

  Future<void> _ensureDaemon({required bool tun}) async {
    if (await _api('GET', '/state') != null) {
      if (_runningAsTun == tun) return;
      await _stopRunningCore();
    }
    await _ensureToken();
    final bin = _coreBinary;
    if (!File(bin).existsSync()) {
      throw FormatException(tr.errMacCoreMissing);
    }
    if (!tun) {
      _proxyProcess = await Process.start(bin, [
        'serve',
        '--mode',
        'proxy',
        '--token-file',
        _tokenPath,
        '--listen',
        '$_apiHost:$_apiPort',
      ]);
      _proxyProcess!.stdout.drain<void>();
      _proxyProcess!.stderr.drain<void>();
      _runningAsTun = false;
    } else {
      // Elevate once for TUN (utun + routes) using native macOS prompt.
      final cmd =
          "'${bin.replaceAll("'", "'\\''")}' serve --mode tun --token-file '${_tokenPath.replaceAll("'", "'\\''")}' --listen $_apiHost:$_apiPort >/dev/null 2>&1 &";
      final res = await Process.run('osascript', [
        '-e',
        'do shell script "${cmd.replaceAll('"', '\\"')}" with administrator privileges',
      ]);
      if (res.exitCode != 0) {
        throw FormatException(tr.errMacAdminCancelled);
      }
      _runningAsTun = true;
    }
    if (!await _waitForApi()) {
      throw FormatException(tr.errMacCoreStart);
    }
  }

  @override
  Future<VpnStatus> currentState() async {
    final res = await _api('GET', '/state');
    if (res == null) return const VpnStatus(VpnState.disconnected);
    return parseVpnStatus(res);
  }

  @override
  Future<List<Map<String, dynamic>>> parseLinks(String text) async {
    final raw = await _invokeCore('convertShareLinksToXrayJson', {
      'text': text,
    });
    if (raw.isEmpty) throw FormatException(tr.errNoServersInLink);
    final response = jsonDecode(raw) as Map<String, dynamic>;
    if (response['success'] != true) {
      throw FormatException(tr.errNoServersInLink);
    }
    final data = response['data'];
    final outbounds = data is Map ? data['outbounds'] : data;
    return (outbounds as List).cast<Map<String, dynamic>>();
  }

  @override
  Future<List<PingResult>> ping(List<Map<String, dynamic>> outbounds) async {
    final raw = await _invokeCore('pingBatch', {
      'configs': [
        for (final o in outbounds)
          {
            'xrayJson': jsonEncode({
              'outbounds': [o],
            }),
          },
      ],
      'timeout': 5,
      'url': 'http://www.gstatic.com/generate_204',
    });
    if (raw.isEmpty) {
      return [for (final _ in outbounds) const PingResult(null)];
    }
    final response = jsonDecode(raw) as Map<String, dynamic>;
    if (response['success'] != true) throw StateError('${response['error']}');
    final results =
        ((response['data'] as Map?)?['results'] as List? ?? const []).cast<Map>();
    return [
      for (final r in results)
        r['success'] == true
            ? PingResult((r['delay'] as num).toInt())
            : PingResult(null, r['error'] as String?),
    ];
  }

  @override
  Stream<(int index, PingResult result)> pingStream(
    List<Map<String, dynamic>> outbounds,
  ) async* {
    if (outbounds.isEmpty) return;
    final payload = jsonEncode({
      'configs': [
        for (final o in outbounds)
          {
            'xrayJson': jsonEncode({
              'outbounds': [o],
            }),
          },
      ],
      'timeout': 4,
      'url': 'http://www.gstatic.com/generate_204',
      'concurrency': 20,
    });
    final proc = await Process.start(_coreBinary, ['ping-stream']);
    proc.stdin.add(utf8.encode(payload));
    await proc.stdin.close();
    unawaited(proc.stderr.drain<void>());
    try {
      await for (final line
          in proc.stdout
              .transform(utf8.decoder)
              .transform(const LineSplitter())) {
        if (line.trim().isEmpty) continue;
        try {
          final r = (jsonDecode(line) as Map).cast<String, dynamic>();
          final idx = (r['index'] as num).toInt();
          final res = r['success'] == true
              ? PingResult((r['delay'] as num).toInt())
              : PingResult(null, r['error'] as String?);
          yield (idx, res);
        } catch (_) {}
      }
      await proc.exitCode;
    } finally {
      proc.kill();
    }
  }

  @override
  Future<void> connect(String session, {required bool systemProxy}) async {
    _ensurePolling();
    await _rotateCoreLog();
    await _ensureDaemon(tun: !systemProxy);
    final res = await _api('POST', '/connect', body: session);
    if (res == null) {
      throw FormatException(tr.errMacCoreStart);
    }
    final s = await currentState();
    _lastStatus = s;
    _stateController.add(s);
  }

  @override
  Future<void> disconnect() async {
    await _api('POST', '/disconnect');
    _lastStatus = const VpnStatus(VpnState.disconnected);
    _stateController.add(_lastStatus);
  }

  @override
  Future<void> shutdown() async {
    await disconnect();
    await _stopRunningCore();
  }

  @override
  Future<(int rx, int tx)> traffic() async {
    final res = await _api('GET', '/traffic');
    if (res == null) return (0, 0);
    return (
      (res['rx'] as num? ?? 0).toInt(),
      (res['tx'] as num? ?? 0).toInt(),
    );
  }

  /// Installed and running macOS `.app` bundles for TUN split tunneling.
  ///
  /// Uses resolved bundle directory paths with a trailing `/` so Xray-core's
  /// `ProcessNameMatcher` matches both the main executable and every nested
  /// helper process inside `<App>.app/Contents/...` via prefix matching.
  @override
  Future<List<InstalledApp>> apps() async {
    final byPath = <String, String>{};
    const own = {'lazeyka'};

    void addBundle(String rawPath) {
      var path = rawPath;
      while (path.endsWith('/') && path.length > 1) {
        path = path.substring(0, path.length - 1);
      }
      if (!path.endsWith('.app')) return;
      final base = path.split('/').last;
      final label = base.substring(0, base.length - 4);
      if (label.isEmpty || own.contains(label.toLowerCase())) return;
      var resolved = path;
      try {
        resolved = FileSystemEntity.isLinkSync(path)
            ? Link(path).resolveSymbolicLinksSync()
            : Directory(path).resolveSymbolicLinksSync();
      } catch (_) {}
      while (resolved.endsWith('/') && resolved.length > 1) {
        resolved = resolved.substring(0, resolved.length - 1);
      }
      byPath.putIfAbsent('$resolved/', () => label);
    }

    void scanDir(String dirPath, {int depth = 0}) {
      final dir = Directory(dirPath);
      if (!dir.existsSync()) return;
      try {
        for (final entity in dir.listSync(followLinks: false)) {
          final name = entity.path.split('/').last;
          if (name.startsWith('.')) continue;
          if (name.endsWith('.app')) {
            addBundle(entity.path);
          } else if (depth == 0 && entity is Directory) {
            scanDir(entity.path, depth: 1);
          }
        }
      } catch (_) {}
    }

    scanDir('/Applications');
    scanDir('/System/Applications');
    scanDir('$_home/Applications');

    // Pick up running `.app` bundles launched from outside standard folders.
    try {
      final res = await Process.run('ps', ['-axo', 'comm=']);
      if (res.exitCode == 0) {
        for (final raw in '${res.stdout}'.split('\n')) {
          final line = raw.trim();
          if (line.isEmpty || line.startsWith('/System/Library/')) continue;
          final idx = line.indexOf('.app/');
          if (idx > 0) {
            addBundle(line.substring(0, idx + 4));
          }
        }
      }
    } catch (_) {}

    return [
      for (final e in byPath.entries) InstalledApp(e.key, e.value),
    ]..sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
  }

  @override
  Future<void> openUrl(String url) => Process.run('open', [url]);

  @override
  Future<String> readCoreLog() async {
    final log = File('$appSupportDir/logs/xray.log');
    if (!await log.exists()) return '';
    try {
      return await log.readAsString();
    } catch (_) {
      return '';
    }
  }

  Future<void> _rotateCoreLog() async {
    final dir = Directory('$appSupportDir/logs');
    await dir.create(recursive: true);
    final log = File('${dir.path}/xray.log');
    if (await log.exists()) {
      try {
        await log.rename('${dir.path}/xray.prev.log');
      } catch (_) {}
    }
  }

  @override
  Future<void> share(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    final downloads = Directory('$_home/Downloads');
    final dir = await downloads.exists() ? downloads : Directory(appSupportDir);
    await dir.create(recursive: true);
    final file = File('${dir.path}/lazeyka-logs.txt');
    await file.writeAsString(text, flush: true);
    await Process.run('open', ['-R', file.path]);
  }

  @override
  Future<String?> takeDeeplink() async {
    final fromArgs = Vpn.launchArgs
        .map(Vpn.deeplinkUrl)
        .whereType<String>()
        .firstOrNull;
    Vpn.launchArgs = const [];
    if (fromArgs != null) return fromArgs;
    final fromShell = await WinShell.takeDeeplink().catchError((_) => null);
    return fromShell == null ? null : Vpn.deeplinkUrl(fromShell);
  }

  @override
  void onDeeplink(void Function(String url) handler) {
    WinShell.onDeeplink((link) {
      final url = Vpn.deeplinkUrl(link);
      if (url != null) handler(url);
    });
  }

  @override
  Future<String> updateTarget() async {
    final arch = (await Process.run('uname', ['-m'])).stdout.toString().trim();
    return arch == 'x86_64' ? 'macos_amd64' : 'macos_arm64';
  }

  @override
  Future<bool> installUpdate(String path) async {
    final res = await Process.run('open', [path]);
    return res.exitCode == 0;
  }

  @override
  Future<String> filesDir() async => appSupportDir;

  // ---- macOS Keychain for secrets ('subs') & JSON prefs ----

  Future<Map<String, String>> _loadPrefs() async {
    if (_prefs != null) return _prefs!;
    try {
      _prefs = (jsonDecode(await _prefsFile.readAsString()) as Map)
          .cast<String, String>();
    } catch (_) {
      _prefs = {};
    }
    return _prefs!;
  }

  Future<String?> _keychainGet(String account) async {
    final res = await Process.run('security', [
      'find-generic-password',
      '-s',
      _keychainService,
      '-a',
      account,
      '-w',
    ]);
    if (res.exitCode != 0) return null;
    final b64 = res.stdout.toString().trim();
    if (b64.isEmpty) return null;
    try {
      return utf8.decode(base64Decode(b64));
    } catch (_) {
      return null;
    }
  }

  Future<bool> _keychainSet(String account, String value) async {
    final b64 = base64Encode(utf8.encode(value));
    final res = await Process.run('security', [
      'add-generic-password',
      '-U',
      '-s',
      _keychainService,
      '-a',
      account,
      '-w',
      b64,
    ]);
    return res.exitCode == 0;
  }

  @override
  Future<String?> getPref(String key) async {
    if (key == 'subs') {
      final secret = await _keychainGet(key);
      if (secret != null) return secret;
    }
    return (await _loadPrefs())[key];
  }

  @override
  Future<void> setPref(String key, String value) async {
    if (key == 'subs') {
      if (await _keychainSet(key, value)) {
        final prefs = await _loadPrefs();
        if (prefs.remove(key) != null) await _flushPrefs(prefs);
        return;
      }
    }
    final prefs = await _loadPrefs();
    prefs[key] = value;
    await _flushPrefs(prefs);
  }

  Future<void> _flushPrefs(Map<String, String> prefs) async {
    await _prefsFile.parent.create(recursive: true);
    final tmp = File('${_prefsFile.path}.tmp');
    await tmp.writeAsString(jsonEncode(prefs), flush: true);
    await tmp.rename(_prefsFile.path);
  }

  // ---- Autostart via macOS LaunchAgent ----

  @override
  Future<bool> autostart() async => _launchAgentFile.exists();

  @override
  Future<void> setAutostart(bool on) async {
    if (!on) {
      if (await _launchAgentFile.exists()) await _launchAgentFile.delete();
      return;
    }
    await _launchAgentFile.parent.create(recursive: true);
    final exe = Platform.resolvedExecutable;
    final plist = '''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>$_launchAgentId</string>
  <key>ProgramArguments</key>
  <array>
    <string>$exe</string>
    <string>--autostart</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
</dict>
</plist>
''';
    await _launchAgentFile.writeAsString(plist, flush: true);
  }
}
