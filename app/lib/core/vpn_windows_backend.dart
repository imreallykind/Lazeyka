import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../l10n/l10n.dart';
import 'vpn.dart';
import 'vpn_backend.dart';
import 'vpn_windows.dart';
import 'win_shell.dart';

/// Windows platform backend delegating to `WinVpn` (`lazeyka-svc`).
class WindowsVpnBackend extends VpnBackend {
  @override
  Stream<VpnStatus> get states => WinVpn.states().map(parseVpnStatus);

  @override
  Future<VpnStatus> currentState() async => parseVpnStatus(await WinVpn.state());

  @override
  Future<List<Map<String, dynamic>>> parseLinks(String text) async {
    final raw = await WinVpn.invoke('convertShareLinksToXrayJson', {
      'text': text,
    });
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
    final raw = await WinVpn.invoke('pingBatch', {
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
    final proc = await Process.start(WinVpn.serviceExe, ['ping-stream']);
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
    await WinVpn.rotateCoreLog();
    return WinVpn.connect(session, systemProxy: systemProxy);
  }

  @override
  Future<void> disconnect() => WinVpn.disconnect();

  @override
  Future<(int rx, int tx)> traffic() => WinVpn.traffic();

  @override
  Future<List<InstalledApp>> apps() => WinVpn.programs();

  @override
  Future<void> openUrl(String url) => Process.run('explorer', [url]);

  @override
  Future<String> readCoreLog() => WinVpn.readCoreLog();

  @override
  Future<void> share(String text) => WinVpn.share(text);

  @override
  Future<String?> takeDeeplink() async {
    final link = Vpn.launchArgs.isEmpty
        ? null
        : Vpn.deeplinkUrl(Vpn.launchArgs.first);
    Vpn.launchArgs = const [];
    return link;
  }

  @override
  void onDeeplink(void Function(String url) handler) {
    WinShell.onDeeplink((link) {
      final url = Vpn.deeplinkUrl(link);
      if (url != null) handler(url);
    });
  }

  @override
  Future<String> updateTarget() async => 'windows';

  @override
  Future<bool> installUpdate(String path) async => WinVpn.runInstaller(path);

  @override
  Future<String> filesDir() async => WinVpn.filesDir;

  @override
  Future<String?> getPref(String key) => WinVpn.getPref(key);

  @override
  Future<void> setPref(String key, String value) => WinVpn.setPref(key, value);

  @override
  Future<bool> autostart() => WinVpn.autostart();

  @override
  Future<void> setAutostart(bool on) => WinVpn.setAutostart(on);
}
