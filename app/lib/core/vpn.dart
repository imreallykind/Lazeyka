import 'dart:convert';
import 'dart:io';

import 'vpn_android.dart';
import 'vpn_apple.dart';
import 'vpn_backend.dart';
import 'vpn_macos.dart';
import 'vpn_windows_backend.dart';

export 'vpn_backend.dart' show VpnBackend;

/// [blocked]: kill switch holds the tunnel with no core, all traffic is dropped (KS-3).
enum VpnState { disconnected, connecting, connected, error, blocked }

class VpnStatus {
  const VpnStatus(this.state, {this.error, this.since});

  final VpnState state;
  final String? error;

  /// When [state] was entered (used for the connection timer).
  final DateTime? since;

  bool get isOn =>
      state == VpnState.connected ||
      state == VpnState.connecting ||
      state == VpnState.blocked;
}

/// Per-app split tunneling.
enum SplitMode { off, exclude, include }

class InstalledApp {
  const InstalledApp(this.package, this.label);

  final String package;
  final String label;
}

class PingResult {
  const PingResult(this.delayMs, [this.error]);

  /// null = no answer.
  final int? delayMs;
  final String? error;
}

/// Unified platform facade delegating to a [VpnBackend] implementation.
class Vpn {
  static final bool isWindows = Platform.isWindows;
  static final bool isMacOS = Platform.isMacOS;
  static final bool isIOS = Platform.isIOS;
  static final bool isApple = isMacOS || isIOS;
  static final bool isAndroid = Platform.isAndroid;
  static final bool isDesktop = isWindows || isMacOS;

  /// TV-1: Android TV / Google TV / other TV boxes; set once in `main()`.
  static bool isTv = false;

  /// Max outbounds per [ping] call (libXray pingBatch limit).
  static const pingBatchSize = 5;

  /// Windows: command line of this start (the installer registers
  /// `lazeyka.exe "%1"` for lazeyka:// links).
  static List<String> launchArgs = const [];

  static VpnBackend? _backend;

  static VpnBackend get backend => _backend ??= _createDefaultBackend();

  /// Allows tests to inject a mock [VpnBackend].
  static set backend(VpnBackend value) => _backend = value;

  static VpnBackend _createDefaultBackend() {
    if (Platform.isWindows) return WindowsVpnBackend();
    if (Platform.isMacOS) return MacosVpnBackend();
    if (Platform.isIOS) return IosVpnBackend();
    return AndroidVpnBackend();
  }

  static Future<bool> detectTv() => backend.detectTv();

  static Stream<VpnStatus> get states => backend.states;

  static Stream<String> get networkChanges => backend.networkChanges;

  static Future<VpnStatus> currentState() => backend.currentState();

  static Future<List<Map<String, dynamic>>> parseLinks(String text) =>
      backend.parseLinks(text);

  static Future<List<PingResult>> ping(List<Map<String, dynamic>> outbounds) =>
      backend.ping(outbounds);

  static Stream<(int index, PingResult result)> pingStream(
    List<Map<String, dynamic>> outbounds,
  ) => backend.pingStream(outbounds);

  static Future<void> connect(
    Map<String, dynamic> xrayConfig, {
    required bool killSwitch,
    required SplitMode split,
    required List<String> splitApps,
    bool systemProxy = false,
    Map<String, dynamic>? notify,
  }) {
    final session = jsonEncode({
      'config': jsonEncode(xrayConfig),
      'killSwitch': killSwitch && !systemProxy,
      'split': {'mode': split.name, 'apps': splitApps},
      'notify': ?notify,
    });
    return backend.connect(session, systemProxy: systemProxy);
  }

  static Future<void> disconnect() => backend.disconnect();

  static Future<void> shutdown() => backend.shutdown();

  static Future<(int rx, int tx)> traffic() => backend.traffic();

  static Future<List<InstalledApp>> apps() => backend.apps();

  static Future<void> openUrl(String url) => backend.openUrl(url);

  static Future<void> openVpnSettings() => backend.openVpnSettings();

  static Future<String> readCoreLog() => backend.readCoreLog();

  static Future<void> share(String text) => backend.share(text);

  static Future<String?> scanQr() => backend.scanQr();

  static Future<String?> takeDeeplink() => backend.takeDeeplink();

  static void onDeeplink(void Function(String url) handler) =>
      backend.onDeeplink(handler);

  /// `lazeyka://add?url=<subscription or share link>` → the link.
  static String? deeplinkUrl(String link) {
    final uri = Uri.tryParse(link.trim());
    if (uri == null || uri.scheme != 'lazeyka' || uri.host != 'add') {
      return null;
    }
    final url = uri.queryParameters['url']?.trim();
    return url == null || url.isEmpty ? null : url;
  }

  static Future<String> updateTarget() => backend.updateTarget();

  static Future<bool> installUpdate(String path) => backend.installUpdate(path);

  static Future<String> filesDir() => backend.filesDir();

  static Future<String?> getPref(String key) => backend.getPref(key);

  static Future<void> setPref(String key, String value) =>
      backend.setPref(key, value);

  static Future<bool> autostart() => backend.autostart();

  static Future<void> setAutostart(bool on) => backend.setAutostart(on);
}
