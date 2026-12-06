import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../l10n/l10n.dart';
import 'dpapi_windows.dart';
import 'vpn.dart' show InstalledApp;
import 'shell_windows.dart';

/// Windows side of [Vpn]: the `lazeyka-svc` service (LocalSystem) runs the core,
/// this UI process talks to it over 127.0.0.1 with a token, and runs
/// `lazeyka-svc invoke` itself for pings and link parsing (no admin needed).
class WinVpn {
  WinVpn._();

  static const _api = 'http://127.0.0.1:47391';
  static const proxyHttpPort = 10809;
  static const proxySocksPort = 10808;

  static String get _exeDir => File(Platform.resolvedExecutable).parent.path;

  static String get _svc => '$_exeDir\\lazeyka-svc.exe';

  static String get serviceExe => _svc;

  static String get filesDir =>
      '${Platform.environment['LOCALAPPDATA']}\\Lazeyka';

  // ---- libXray in a child process ----

  /// Same contract as Android's `Core.invoke`: returns the raw response JSON.
  /// [timeout]: the child is killed and "" returned (a libXray ping batch can hang).
  static Future<String> invoke(
    String method,
    Map<String, dynamic> payload, {
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final process = await Process.start(_svc, ['invoke']);
    // stdin defaults to the ANSI code page on Windows: send UTF-8 explicitly.
    process.stdin.add(
      utf8.encode(
        jsonEncode({'apiVersion': 3, 'method': method, 'payload': payload}),
      ),
    );
    await process.stdin.close();
    try {
      final out = await process.stdout
          .transform(utf8.decoder)
          .join()
          .timeout(timeout);
      await process.exitCode.timeout(const Duration(seconds: 2));
      return out;
    } on TimeoutException {
      process.kill();
      return '';
    }
  }

  // ---- service API ----

  static String? _token;

  static Future<String> _readToken() async {
    return _token ??= (await File(
      '${Platform.environment['ProgramData']}\\Lazeyka\\token',
    ).readAsString()).trim();
  }

  static Future<String> _request(
    String method,
    String path, [
    String? body,
  ]) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
    try {
      final request = await client.openUrl(method, Uri.parse('$_api$path'));
      request.headers.set('X-Lazeyka-Token', await _readToken());
      if (body != null) {
        request.headers.contentType = ContentType.json;
        request.write(body);
      }
      final response = await request.close().timeout(
        const Duration(seconds: 5),
      );
      final text = await response.transform(utf8.decoder).join();
      if (response.statusCode >= 300) throw HttpException(text.trim());
      return text;
    } finally {
      client.close(force: true);
    }
  }

  /// `{state, since, error}`; a missing service shows up as an error state.
  static Future<Map<String, dynamic>> state() async {
    try {
      return (jsonDecode(await _request('GET', '/state')) as Map)
          .cast<String, dynamic>();
    } catch (_) {
      _token = null;
      return {'state': 'error', 'error': tr.serviceNotRunning};
    }
  }

  static Stream<Map<String, dynamic>> states() {
    late StreamController<Map<String, dynamic>> controller;
    Timer? timer;
    String? last;
    controller = StreamController.broadcast(
      onListen: () {
        timer = Timer.periodic(const Duration(seconds: 1), (_) async {
          final s = await state();
          final key = '${s['state']} ${s['since']} ${s['error']}';
          if (key == last) return;
          last = key;
          if (s['state'] == 'disconnected' || s['state'] == 'error') {
            await setSystemProxy(false);
          }
          controller.add(s);
        });
      },
      onCancel: () => timer?.cancel(),
    );
    return controller.stream;
  }

  /// Bytes through the core since it started (the service counts them).
  static Future<(int rx, int tx)> traffic() async {
    try {
      final t = jsonDecode(await _request('GET', '/traffic')) as Map;
      return ((t['rx'] as num? ?? 0).toInt(), (t['tx'] as num? ?? 0).toInt());
    } catch (_) {
      return (0, 0);
    }
  }

  static Future<void> connect(
    String session, {
    required bool systemProxy,
  }) async {
    await _request('POST', '/connect', session);
    if (systemProxy) await setSystemProxy(true);
  }

  static Future<void> disconnect() async {
    await setSystemProxy(false);
    await _request('POST', '/disconnect');
  }

  // ---- autostart (1.0-TZ WIN-2) ----

  static const _runKey = r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run';

  static Future<bool> autostart() async =>
      (await Process.run('reg', [
        'query',
        _runKey,
        '/v',
        'Lazeyka',
      ])).exitCode ==
      0;

  /// `--autostart`: the runner keeps the window in the tray (windows/runner/main.cpp).
  static Future<void> setAutostart(bool on) => on
      ? Process.run('reg', [
          'add',
          _runKey,
          '/v',
          'Lazeyka',
          '/t',
          'REG_SZ',
          '/d',
          '"${Platform.resolvedExecutable}" --autostart',
          '/f',
        ])
      : Process.run('reg', ['delete', _runKey, '/v', 'Lazeyka', '/f']);

  // ---- split tunneling (1.0-TZ WIN-3) ----

  /// Running programs (this user's): `package` is the process name Xray matches
  /// (no ".exe"), `label` the program's description.
  static Future<List<InstalledApp>> programs() async {
    const script = r'''
[Console]::OutputEncoding = [Text.Encoding]::UTF8
Get-Process | Where-Object { $_.Path } | Sort-Object ProcessName -Unique |
  ForEach-Object { "$($_.ProcessName)`t$($_.Description)" }
''';
    final result = await Process.run('powershell', [
      '-NoProfile',
      '-Command',
      script,
    ], stdoutEncoding: utf8);
    const own = {'lazeyka', 'lazeyka-svc'};
    return [
      for (final line in '${result.stdout}'.split('\n'))
        if (line.trim().split('\t') case [final name, ...final rest]
            when name.isNotEmpty && !own.contains(name.toLowerCase()))
          InstalledApp(
            name,
            rest.join(' ').trim().isEmpty ? name : rest.join(' ').trim(),
          ),
    ]..sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
  }

  // ---- system proxy mode (MVP-TZ E2) ----

  static bool _proxySet = false;

  static const _key =
      r'HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings';

  static Future<void> setSystemProxy(bool on) async {
    if (!on && !_proxySet) return;
    _proxySet = on;
    Future<void> reg(List<String> args) =>
        Process.run('reg', ['add', _key, ...args, '/f']);
    await reg(['/v', 'ProxyEnable', '/t', 'REG_DWORD', '/d', on ? '1' : '0']);
    if (on) {
      await reg([
        '/v',
        'ProxyServer',
        '/t',
        'REG_SZ',
        '/d',
        '127.0.0.1:$proxyHttpPort',
      ]);
      await reg([
        '/v',
        'ProxyOverride',
        '/t',
        'REG_SZ',
        '/d',
        '<local>;localhost;127.*;10.*;172.16.*;192.168.*',
      ]);
    }
    // Tell WinINet users (browsers) that the settings changed.
    await Process.run('powershell', ['-NoProfile', '-Command', _refreshProxy]);
  }

  /// INTERNET_OPTION_SETTINGS_CHANGED (39) + INTERNET_OPTION_REFRESH (37).
  static const _refreshProxy = r'''
$s = Add-Type -PassThru -Name W -Namespace L -MemberDefinition '[DllImport("wininet.dll")] public static extern bool InternetSetOption(IntPtr h, int o, IntPtr b, int l);'
$s::InternetSetOption(0, 39, 0, 0) | Out-Null
$s::InternetSetOption(0, 37, 0, 0) | Out-Null
''';

  /// Starts the installer with admin rights and quits: the installer replaces
  /// this exe and the service. Returns false when the UAC prompt was declined.
  static bool runInstaller(String path) {
    if (!Shell.runElevated(path)) return false;
    exit(0);
  }

  // ---- files ----

  static Map<String, String>? _prefs;

  /// Stored with DPAPI (they hold server keys).
  static const _secretPrefs = {'subs'};

  static File get _prefsFile => File('$filesDir\\prefs.json');

  static Future<Map<String, String>> _loadPrefs() async {
    if (_prefs != null) return _prefs!;
    try {
      _prefs = {
        for (final e in (jsonDecode(
          await _prefsFile.readAsString(),
        ) as Map).cast<String, String>().entries)
          // An unreadable secret (e.g. copied from another PC) is dropped alone.
          e.key: ?(_secretPrefs.contains(e.key)
              ? _tryDecrypt(e.value)
              : e.value),
      };
    } catch (_) {
      _prefs = {};
    }
    return _prefs!;
  }

  static String? _tryDecrypt(String v) {
    try {
      return Dpapi.decrypt(v);
    } catch (_) {
      return null;
    }
  }

  static Future<String?> getPref(String key) async => (await _loadPrefs())[key];

  static Future<void> setPref(String key, String value) async {
    final prefs = await _loadPrefs();
    prefs[key] = value;
    await _prefsFile.parent.create(recursive: true);
    final tmp = File('${_prefsFile.path}.tmp');
    await tmp.writeAsString(
      jsonEncode({
        for (final e in prefs.entries)
          e.key: _secretPrefs.contains(e.key)
              ? Dpapi.encrypt(e.value)
              : e.value,
      }),
      flush: true,
    );
    await tmp.rename(_prefsFile.path);
  }

  static Future<String> readCoreLog() async {
    final buffer = StringBuffer();
    for (final name in ['xray.log.1', 'xray.log']) {
      final f = File('$filesDir\\logs\\$name');
      if (await f.exists()) buffer.write(await f.readAsString());
    }
    final text = buffer.toString();
    return text.length > 256 * 1024
        ? text.substring(text.length - 256 * 1024)
        : text;
  }

  /// LOG-1: keep the core log under ~5 MB before each start (the service appends to it).
  static Future<void> rotateCoreLog() async {
    final f = File('$filesDir\\logs\\xray.log');
    if (await f.exists() && await f.length() > 5 << 20) {
      await f.rename('$filesDir\\logs\\xray.log.1');
    }
  }

  /// LOG-2 on Windows: saved to Documents and shown in Explorer.
  static Future<void> share(String text) async {
    final file = File(
      '${Platform.environment['USERPROFILE']}\\Documents\\lazeyka-logs.txt',
    );
    await file.writeAsString(text);
    await Process.run('explorer', ['/select,', file.path]);
  }
}
