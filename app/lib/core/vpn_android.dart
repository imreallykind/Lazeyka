import 'dart:convert';

import 'package:flutter/services.dart';

import '../l10n/l10n.dart';
import 'vpn.dart';
import 'vpn_backend.dart';

/// Android platform backend talking to `MainActivity` & `LazeykaVpnService`.
class AndroidVpnBackend extends VpnBackend {
  static const _methods = MethodChannel('lazeyka/vpn');
  static const _events = EventChannel('lazeyka/vpn/state');
  static const _network = EventChannel('lazeyka/network');
  static const _ping = EventChannel('lazeyka/ping');

  @override
  Stream<VpnStatus> get states =>
      _events.receiveBroadcastStream().map((e) => parseVpnStatus(e as Map));

  @override
  Stream<String> get networkChanges =>
      _network.receiveBroadcastStream().map((e) => '$e');

  @override
  Future<VpnStatus> currentState() async => parseVpnStatus(
    await _methods.invokeMapMethod<String, dynamic>('state') ?? const {},
  );

  @override
  Future<List<Map<String, dynamic>>> parseLinks(String text) async {
    final raw = await _methods.invokeMethod<String>('parseLinks', {
      'text': text,
    });
    final response = jsonDecode(raw!) as Map<String, dynamic>;
    if (response['success'] != true) {
      throw FormatException(tr.errNoServersInLink);
    }
    final data = response['data'];
    final outbounds = data is Map ? data['outbounds'] : data;
    return (outbounds as List).cast<Map<String, dynamic>>();
  }

  @override
  Future<List<PingResult>> ping(List<Map<String, dynamic>> outbounds) async {
    final raw = await _methods.invokeListMethod<Map>('ping', {
      'outbounds': [for (final o in outbounds) jsonEncode(o)],
    });
    return [
      for (final r in raw ?? const <Map>[])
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
    final stream = _ping.receiveBroadcastStream({
      'outbounds': [for (final o in outbounds) jsonEncode(o)],
    });
    await for (final event in stream) {
      if (event is! String || event.isEmpty) continue;
      try {
        final r = (jsonDecode(event) as Map).cast<String, dynamic>();
        final idx = (r['index'] as num).toInt();
        final res = r['success'] == true
            ? PingResult((r['delay'] as num).toInt())
            : PingResult(null, r['error'] as String?);
        yield (idx, res);
      } catch (_) {}
    }
  }

  @override
  Future<void> connect(String session, {required bool systemProxy}) =>
      _methods.invokeMethod('connect', {'session': session});

  @override
  Future<void> disconnect() => _methods.invokeMethod('disconnect');

  @override
  Future<(int rx, int tx)> traffic() async {
    final t =
        await _methods.invokeMapMethod<String, dynamic>('traffic') ?? const {};
    return ((t['rx'] as num? ?? 0).toInt(), (t['tx'] as num? ?? 0).toInt());
  }

  @override
  Future<List<InstalledApp>> apps() async {
    final raw = await _methods.invokeListMethod<Map>('apps') ?? const [];
    return [
      for (final a in raw)
        InstalledApp(a['package'] as String, a['label'] as String),
    ];
  }

  @override
  Future<void> openUrl(String url) =>
      _methods.invokeMethod('openUrl', {'url': url});

  @override
  Future<void> openVpnSettings() => _methods.invokeMethod('openVpnSettings');

  @override
  Future<String> readCoreLog() async =>
      await _methods.invokeMethod<String>('readLogs') ?? '';

  @override
  Future<void> share(String text) =>
      _methods.invokeMethod('share', {'text': text});

  @override
  Future<String?> scanQr() => _methods.invokeMethod<String>('scanQr');

  @override
  Future<String?> takeDeeplink() =>
      _methods.invokeMethod<String>('takeDeeplink');

  @override
  void onDeeplink(void Function(String url) handler) {
    _methods.setMethodCallHandler((call) async {
      if (call.method == 'deeplink' && call.arguments is String) {
        handler(call.arguments as String);
      }
    });
  }

  @override
  Future<String> updateTarget() async {
    final abi = await _methods.invokeMethod<String>('abi');
    return abi == 'arm64-v8a' ? 'android_arm64' : 'android_armv7';
  }

  @override
  Future<bool> installUpdate(String path) async =>
      await _methods.invokeMethod<bool>('installApk', {'path': path}) ?? false;

  @override
  Future<String> filesDir() async =>
      (await _methods.invokeMethod<String>('filesDir'))!;

  @override
  Future<String?> getPref(String key) =>
      _methods.invokeMethod<String>('getPref', {'key': key});

  @override
  Future<void> setPref(String key, String value) =>
      _methods.invokeMethod('setPref', {'key': key, 'value': value});

  @override
  Future<bool> detectTv() async =>
      await _methods.invokeMethod<bool>('isTv') ?? false;
}
