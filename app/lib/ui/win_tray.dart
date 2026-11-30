import 'dart:convert';

import '../app_state.dart';
import '../core/vpn.dart';
import '../core/win_shell.dart';
import '../l10n/l10n.dart';

/// 1.0-TZ WIN-1: the tray icon follows the VPN state; its menu connects,
/// disconnects, opens the window and quits.
class WinTray {
  WinTray(this.app);

  final AppState app;
  String? _shown;

  void start() {
    WinShell.onTrayMenu(_onMenu);
    app.addListener(_update);
    _update();
  }

  void _update() {
    final t = tr;
    final state = app.status.state;
    final icon = switch (state) {
      VpnState.connected => 'on',
      VpnState.connecting || VpnState.blocked => 'connecting',
      _ => 'off',
    };
    final status = switch (state) {
      VpnState.connected => t.stateConnected,
      VpnState.connecting => t.stateConnecting,
      VpnState.blocked => t.stateBlocked,
      _ => t.stateDisconnected,
    };
    final selected = app.selection == null
        ? null
        : app.serverByKey(app.selection!.serverKey);
    final server = selected == null ? '' : '${selected.flag} ${selected.name}';
    final line = server.isEmpty ? status : '$status · $server';
    final items = [
      TrayItem('status', line, enabled: false),
      TrayItem(
        'toggle',
        app.status.isOn ? t.disconnect : t.connect,
        enabled: app.servers.isNotEmpty,
      ),
      TrayItem('open', t.trayOpen),
      const TrayItem.separator(),
      TrayItem('quit', t.trayQuit),
    ];
    final tooltip = '${t.appTitle} — $line';
    // Only send real changes: AppState notifies on every ping and speed tick.
    final key = jsonEncode([
      icon,
      tooltip,
      [for (final i in items) '${i.id}|${i.label}|${i.enabled}'],
    ]);
    if (key == _shown) return;
    _shown = key;
    WinShell.setTray(icon: icon, tooltip: tooltip, items: items);
  }

  Future<void> _onMenu(String id) async {
    switch (id) {
      case 'toggle':
        await app.toggle();
      case 'open':
        await WinShell.show();
      case 'quit':
        // The VPN would stay on with no window to turn it off.
        if (app.status.isOn) await Vpn.disconnect();
        await WinShell.quit();
    }
  }
}
