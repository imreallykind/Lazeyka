import 'dart:convert';

import '../app_state.dart';
import '../core/models.dart';
import '../core/vpn.dart';
import '../core/win_shell.dart';
import '../l10n/l10n.dart';

/// Desktop tray / menu bar controller (Windows system tray & macOS menu bar):
/// follows the VPN state, connects/disconnects, switches servers, opens the window and quits cleanly.
class WinTray {
  WinTray(this.app);

  static const _maxTrayServers = 8;

  final AppState app;
  String? _shown;

  void start() {
    WinShell.onTrayMenu(_onMenu);
    app.addListener(_update);
    _update();
  }

  List<Server> _quickServers(Server? selected) {
    final ordered = app.orderedServers(app.servers);
    if (ordered.length <= _maxTrayServers) return ordered;
    final top = ordered.take(_maxTrayServers).toList();
    if (selected != null && !top.any((s) => s.key == selected.key)) {
      top[top.length - 1] = selected;
    }
    return top;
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
        ? app.servers.firstOrNull
        : (app.serverByKey(app.selection!.serverKey) ?? app.servers.firstOrNull);
    final server = selected == null ? '' : selected.displayLabel;
    final line = server.isEmpty ? status : '$status · $server';
    final quick = _quickServers(selected);
    final items = [
      TrayItem('status', line, enabled: false),
      TrayItem(
        'toggle',
        app.status.isOn ? t.disconnect : t.connect,
        enabled: app.servers.isNotEmpty,
      ),
      if (quick.length > 1) ...[
        const TrayItem.separator(),
        for (final s in quick)
          TrayItem(
            'select:${s.key}',
            '${s.key == selected?.key ? '✓ ' : '   '}${s.displayLabel} (${s.inbound.protocolBadge})',
          ),
      ],
      const TrayItem.separator(),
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
    if (id.startsWith('select:')) {
      final key = id.substring(7);
      final s = app.serverByKey(key);
      if (s != null) {
        await app.select(Selection(s.key, s.inbound.tag));
        if (!app.status.isOn) await app.connect();
      }
      return;
    }
    switch (id) {
      case 'toggle':
        await app.toggle();
      case 'open':
        await WinShell.show();
      case 'quit':
        // Shut down the VPN / daemon so it never stays active after quitting.
        await Vpn.shutdown();
        await WinShell.quit();
    }
  }
}
