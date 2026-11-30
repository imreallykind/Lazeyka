import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';

import '../l10n/l10n.dart';
import 'vpn.dart';
import 'vpn_backend.dart';

/// iOS backend over libXray FFI (Network Extension pending).
class IosVpnBackend extends VpnBackend {
  @override
  Stream<VpnStatus> get states => const Stream.empty();

  @override
  Future<VpnStatus> currentState() async => parseVpnStatus(AppleVpn.state());

  @override
  Future<List<Map<String, dynamic>>> parseLinks(String text) async {
    final raw = await AppleVpn.invoke('convertShareLinksToXrayJson', {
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
    final raw = await AppleVpn.invoke('pingBatch', {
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
  Future<void> connect(String session, {required bool systemProxy}) =>
      AppleVpn.connect(session);

  @override
  Future<void> disconnect() async {}

  @override
  Future<void> openUrl(String url) async {}

  @override
  Future<void> share(String text) => Clipboard.setData(ClipboardData(text: text));

  @override
  Future<String> updateTarget() async => 'ios';

  @override
  Future<String> filesDir() async => AppleVpn.filesDir;

  @override
  Future<String?> getPref(String key) => AppleVpn.getPref(key);

  @override
  Future<void> setPref(String key, String value) => AppleVpn.setPref(key, value);
}

/// iOS libXray FFI wrapper (`CGoInvoke`).
class AppleVpn {
  /// The app's sandbox container on macOS, the app's home on iOS.
  static String get filesDir =>
      '${Platform.environment['HOME']}/Library/Application Support/Lazeyka';

  /// Returns the raw response JSON; "" when the call took longer than
  /// [timeout] (a libXray ping batch can hang).
  static Future<String> invoke(
    String method,
    Map<String, dynamic> payload, {
    Duration timeout = const Duration(seconds: 15),
  }) {
    final request = jsonEncode({
      'apiVersion': 3,
      'method': method,
      'payload': payload,
    });
    // CGoInvoke blocks until libXray answers, so it runs off the UI isolate.
    return Isolate.run(() => _invokeSync(request))
        .timeout(timeout, onTimeout: () => '');
  }

  static String _invokeSync(String request) {
    final lib = DynamicLibrary.process();
    final invoke = lib.lookupFunction<
        Pointer<Utf8> Function(Pointer<Utf8>),
        Pointer<Utf8> Function(Pointer<Utf8>)>('CGoInvoke');
    final free = lib.lookupFunction<Void Function(Pointer<Utf8>),
        void Function(Pointer<Utf8>)>('CGoFree');
    final req = request.toNativeUtf8();
    try {
      final res = invoke(req);
      try {
        return res.toDartString();
      } finally {
        free(res);
      }
    } finally {
      malloc.free(req);
    }
  }

  static Map<String, dynamic> state() => const {'state': 'disconnected'};

  static Future<void> connect(String session) =>
      throw UnsupportedError('VPN on Apple is not implemented yet');

  // ---- files ----

  static Map<String, String>? _prefs;

  // TODO(2.0): keep 'subs' (server keys) in the Keychain; for now it lives in
  // the app's sandbox container like the other settings.
  static File get _prefsFile => File('$filesDir/prefs.json');

  static Future<Map<String, String>> _loadPrefs() async {
    if (_prefs != null) return _prefs!;
    try {
      _prefs = (jsonDecode(await _prefsFile.readAsString()) as Map)
          .cast<String, String>();
    } catch (_) {
      _prefs = {};
    }
    return _prefs!;
  }

  static Future<String?> getPref(String key) async => (await _loadPrefs())[key];

  static Future<void> setPref(String key, String value) async {
    final prefs = await _loadPrefs();
    prefs[key] = value;
    await _prefsFile.parent.create(recursive: true);
    final tmp = File('${_prefsFile.path}.tmp');
    await tmp.writeAsString(jsonEncode(prefs), flush: true);
    await tmp.rename(_prefsFile.path);
  }
}
