import 'vpn.dart';

/// Platform-specific VPN & storage backend.
///
/// Each OS provides its own implementation (`AndroidVpnBackend`,
/// `WindowsVpnBackend`, `MacosVpnBackend`, `IosVpnBackend`), keeping [Vpn]
/// free of scattered `if (Platform.is...)` branches.
abstract class VpnBackend {
  Stream<VpnStatus> get states;

  /// Emits on physical default network changes (`wifi:<id>`, `cellular:<id>`, `none`).
  Stream<String> get networkChanges => const Stream.empty();

  Future<VpnStatus> currentState();

  /// Parses share links or a base64 subscription body into Xray outbounds.
  Future<List<Map<String, dynamic>>> parseLinks(String text);

  /// Real delay through each outbound (HTTP 204 probe), at most [Vpn.pingBatchSize].
  Future<List<PingResult>> ping(List<Map<String, dynamic>> outbounds);

  /// Streams ping results as they arrive. Desktop backends ping all outbounds
  /// concurrently and yield each result immediately; mobile falls back to batches.
  Stream<(int index, PingResult result)> pingStream(
    List<Map<String, dynamic>> outbounds,
  ) async* {
    for (var start = 0; start < outbounds.length; start += Vpn.pingBatchSize) {
      final chunk = outbounds.skip(start).take(Vpn.pingBatchSize).toList();
      try {
        final results = await ping(chunk);
        for (var k = 0; k < chunk.length; k++) {
          yield (
            start + k,
            k < results.length ? results[k] : const PingResult(null),
          );
        }
      } catch (_) {
        for (var k = 0; k < chunk.length; k++) {
          yield (start + k, const PingResult(null));
        }
      }
    }
  }

  Future<void> connect(String session, {required bool systemProxy});

  Future<void> disconnect();

  /// Stops both the active tunnel and any background helper process on app exit.
  Future<void> shutdown() => disconnect();

  /// Total bytes received / sent through the tunnel.
  Future<(int rx, int tx)> traffic() async => (0, 0);

  Future<List<InstalledApp>> apps() async => const [];

  Future<void> openUrl(String url);

  Future<void> openVpnSettings() async {}

  Future<String> readCoreLog() async => '';

  Future<void> share(String text);

  Future<String?> scanQr() async => null;

  Future<String?> takeDeeplink() async => null;

  void onDeeplink(void Function(String url) handler) {}

  Future<String> updateTarget();

  Future<bool> installUpdate(String path) async => false;

  Future<String> filesDir();

  Future<String?> getPref(String key);

  Future<void> setPref(String key, String value);

  Future<bool> detectTv() async => false;

  Future<bool> autostart() async => false;

  Future<void> setAutostart(bool on) async {}
}

VpnStatus parseVpnStatus(Map e) {
  final since = (e['since'] as num?)?.toInt() ?? 0;
  return VpnStatus(
    switch (e['state']) {
      'connecting' => VpnState.connecting,
      'connected' => VpnState.connected,
      'error' => VpnState.error,
      'blocked' => VpnState.blocked,
      _ => VpnState.disconnected,
    },
    error: e['error'] as String?,
    since: since > 0 ? DateTime.fromMillisecondsSinceEpoch(since) : null,
  );
}
