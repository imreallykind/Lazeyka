import 'package:flutter/services.dart';

/// The Windows runner's "lazeyka/win" channel (windows/runner/flutter_window.cpp):
/// deeplinks from later app starts, the tray icon and its menu, window control.
class WinShell {
  WinShell._();

  static const _channel = MethodChannel('lazeyka/win');

  static void Function(String link)? _onDeeplink;
  static void Function(String id)? _onTrayMenu;

  static bool _listening = false;

  static void _listen() {
    if (_listening) return;
    _listening = true;
    _channel.setMethodCallHandler((call) async {
      final arg = call.arguments;
      if (arg is! String) return;
      switch (call.method) {
        case 'deeplink':
          _onDeeplink?.call(arg);
        case 'trayMenu':
          _onTrayMenu?.call(arg);
      }
    });
  }

  static void onDeeplink(void Function(String link) handler) {
    _onDeeplink = handler;
    _listen();
  }

  static void onTrayMenu(void Function(String id) handler) {
    _onTrayMenu = handler;
    _listen();
  }

  /// [icon]: `on`, `off` or `connecting` (assets/tray/*.ico). While the tray is
  /// set, the window's ✕ hides to the tray.
  static Future<void> setTray({
    required String icon,
    required String tooltip,
    required List<TrayItem> items,
  }) => _channel.invokeMethod('tray', {
    'icon': icon,
    'tooltip': tooltip,
    'items': [for (final i in items) i._toMap()],
  });

  static Future<void> show() => _channel.invokeMethod('show');

  /// Really closes the app (the ✕ only hides it while the tray is on).
  static Future<void> quit() => _channel.invokeMethod('quit');

  static Future<String?> takeDeeplink() =>
      _channel.invokeMethod<String>('takeDeeplink');
}

class TrayItem {
  const TrayItem(this.id, this.label, {this.enabled = true})
    : separator = false;

  const TrayItem.separator()
    : id = '',
      label = '',
      enabled = false,
      separator = true;

  final String id, label;
  final bool enabled, separator;

  Map<String, Object> _toMap() => {
    'id': id,
    'label': label,
    'enabled': enabled,
    'separator': separator,
  };
}
