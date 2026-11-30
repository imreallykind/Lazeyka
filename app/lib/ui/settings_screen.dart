import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../core/update.dart';
import '../core/vpn.dart';
import '../l10n/l10n.dart';
import 'routing_screen.dart';
import 'subscriptions_screen.dart';

/// MVP-TZ 4.7. Main items first; logs and the raw config under "Расширенные".
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.app});

  final AppState app;

  void _open(BuildContext context, Widget screen) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => screen));

  Future<void> _checkUpdate(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final t = context.t;
    String text;
    try {
      final found = await app.checkUpdate();
      text = found
          ? t.appUpdateAvailable(app.update!.version)
          : t.appUpdateLatest;
    } catch (_) {
      text = t.appUpdateCheckFailed;
    }
    messenger.showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Scaffold(
      appBar: AppBar(title: Text(t.settings)),
      body: ListenableBuilder(
        listenable: app,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            ListTile(
              leading: const Icon(Icons.link),
              title: Text(t.subscriptions),
              subtitle: Text('${app.subs.length}'),
              onTap: () => _open(context, SubscriptionsScreen(app: app)),
            ),
            ListTile(
              leading: const Icon(Icons.alt_route),
              title: Text(t.routing),
              subtitle: Text(app.currentMode.name(app.ru)),
              onTap: () => _open(context, RoutingScreen(app: app)),
            ),
            if (Vpn.isDesktop)
              ListTile(
                leading: const Icon(Icons.lan_outlined),
                title: Text(t.connectionMethod),
                subtitle: Text(app.systemProxy ? t.systemProxyHint : t.tunHint),
                trailing: SegmentedButton<bool>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                  ),
                  segments: [
                    const ButtonSegment(value: false, label: Text('TUN')),
                    ButtonSegment(value: true, label: Text(t.proxy)),
                  ],
                  selected: {app.systemProxy},
                  onSelectionChanged: (s) => app.setSystemProxy(s.first),
                ),
              ),
            if (Vpn.isDesktop)
              SwitchListTile(
                secondary: const Icon(Icons.power_settings_new),
                value: app.autostart,
                onChanged: app.setAutostart,
                title: Text(t.autostart),
                subtitle: Text(t.autostartHint),
              ),
            if (Vpn.isAndroid || Vpn.isWindows)
              ListTile(
                leading: const Icon(Icons.apps),
                title: Text(t.splitTunneling),
                subtitle: Text(switch (app.splitMode) {
                  SplitMode.off => t.splitOffShort,
                  SplitMode.exclude => t.splitExcludeCount(app.splitApps.length),
                  SplitMode.include => t.splitIncludeCount(app.splitApps.length),
                }),
                onTap: () => _open(context, SplitScreen(app: app)),
              ),
            const Divider(),
            SwitchListTile(
              secondary: const Icon(Icons.shield_outlined),
              value: app.killSwitch && !(Vpn.isDesktop && app.systemProxy),
              // Nothing to hold in system proxy mode: programs may ignore the proxy anyway.
              onChanged: Vpn.isDesktop && app.systemProxy
                  ? null
                  : app.setKillSwitch,
              title: const Text('Kill switch'),
              subtitle: Text(
                Vpn.isDesktop && app.systemProxy
                    ? t.killSwitchHintProxy
                    : t.killSwitchHint,
              ),
            ),
            if (app.killSwitch && Vpn.isAndroid)
              ListTile(
                contentPadding: const EdgeInsets.only(left: 72, right: 16),
                title: Text(t.fullProtection),
                subtitle: Text(t.fullProtectionHint),
                trailing: const Icon(Icons.open_in_new),
                onTap: Vpn.openVpnSettings,
              ),
            ListTile(
              leading: const Icon(Icons.dark_mode_outlined),
              title: Text(t.theme),
              // Below the title: three segments don't fit next to it on a phone.
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SegmentedButton<ThemeMode>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                  ),
                  segments: [
                    ButtonSegment(value: ThemeMode.system, label: Text(t.auto)),
                    ButtonSegment(
                      value: ThemeMode.light,
                      label: Text(t.themeLight),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      label: Text(t.themeDark),
                    ),
                  ],
                  selected: {app.themeMode},
                  onSelectionChanged: (s) => app.setTheme(s.first),
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.translate),
              title: Text(t.language),
              // Below the title: three segments don't fit next to it on a phone.
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SegmentedButton<String>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                  ),
                  segments: [
                    ButtonSegment(value: '', label: Text(t.auto)),
                    const ButtonSegment(value: 'ru', label: Text('RU')),
                    const ButtonSegment(value: 'en', label: Text('EN')),
                  ],
                  selected: {app.language},
                  onSelectionChanged: (s) => app.setLanguage(s.first),
                ),
              ),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.bug_report_outlined),
              title: Text(t.sendLogs),
              subtitle: Text(t.sendLogsHint),
              onTap: () async => Vpn.share(await app.collectLogs()),
            ),
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: Text(t.version),
              subtitle: Text(t.appUpdateCheck),
              trailing: const Text(appVersion),
              onTap: () => _checkUpdate(context),
            ),
            ExpansionTile(
              leading: const Icon(Icons.tune),
              title: Text(t.advanced),
              children: [
                ListTile(
                  title: Text(t.logs),
                  onTap: () => _open(
                    context,
                    _TextScreen(title: t.logs, load: app.collectLogs),
                  ),
                ),
                ListTile(
                  title: Text(t.xrayConfig),
                  subtitle: Text(t.viewOnly),
                  onTap: () => _open(
                    context,
                    _TextScreen(
                      title: t.xrayConfigTitle,
                      load: () async =>
                          app.currentConfigPreview() ?? t.noServerSelected,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Per-app split tunneling (Android).
class SplitScreen extends StatefulWidget {
  const SplitScreen({super.key, required this.app});

  final AppState app;

  @override
  State<SplitScreen> createState() => _SplitScreenState();
}

class _SplitScreenState extends State<SplitScreen> {
  List<InstalledApp>? _apps;
  String _query = '';

  @override
  void initState() {
    super.initState();
    Vpn.apps().then((a) => mounted ? setState(() => _apps = a) : null);
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    final t = context.t;
    return Scaffold(
      appBar: AppBar(title: Text(t.splitTunneling)),
      body: ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final loaded = _apps ?? const <InstalledApp>[];
          final apps =
              [
                    ...loaded,
                    // Chosen earlier but not running now (Windows lists running programs).
                    for (final p in app.splitApps)
                      if (_apps != null && !loaded.any((a) => a.package == p))
                        InstalledApp(p, p),
                  ]
                  .where(
                    (a) =>
                        _query.isEmpty ||
                        a.label.toLowerCase().contains(_query),
                  )
                  .toList()
                // Checked apps first.
                ..sort((a, b) {
                  final ca = app.splitApps.contains(a.package),
                      cb = app.splitApps.contains(b.package);
                  return ca == cb ? 0 : (ca ? -1 : 1);
                });
          return Column(
            children: [
              RadioGroup<SplitMode>(
                groupValue: app.splitMode,
                onChanged: (m) {
                  if (m != null) app.setSplitMode(m);
                },
                child: Column(
                  children: [
                    RadioListTile(
                      value: SplitMode.off,
                      title: Text(t.splitOff),
                      subtitle: Text(t.splitOffHint),
                    ),
                    RadioListTile(
                      value: SplitMode.exclude,
                      title: Text(t.splitExclude),
                    ),
                    RadioListTile(
                      value: SplitMode.include,
                      title: Text(t.splitInclude),
                    ),
                  ],
                ),
              ),
              if (app.splitMode != SplitMode.off) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: TextField(
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: t.searchApp,
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (q) => setState(() => _query = q.toLowerCase()),
                  ),
                ),
                Expanded(
                  child: _apps == null
                      ? const Center(child: CircularProgressIndicator())
                      : ListView.builder(
                          itemCount: apps.length,
                          itemBuilder: (context, i) => CheckboxListTile(
                            value: app.splitApps.contains(apps[i].package),
                            onChanged: (_) =>
                                app.toggleSplitApp(apps[i].package),
                            title: Text(apps[i].label),
                            subtitle: Text(
                              apps[i].package,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _TextScreen extends StatelessWidget {
  const _TextScreen({required this.title, required this.load});

  final String title;
  final Future<String> Function() load;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: load(),
      builder: (context, snap) {
        final text = snap.data ?? '';
        return Scaffold(
          appBar: AppBar(
            title: Text(title),
            actions: [
              IconButton(
                tooltip: context.t.copy,
                onPressed: () => Clipboard.setData(ClipboardData(text: text)),
                icon: const Icon(Icons.copy),
              ),
              IconButton(
                tooltip: context.t.share,
                onPressed: () => Vpn.share(text),
                icon: const Icon(Icons.share),
              ),
            ],
          ),
          body: snap.connectionState != ConnectionState.done
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(12),
                  child: SelectableText(
                    text.isEmpty ? context.t.emptyText : text,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                    ),
                  ),
                ),
        );
      },
    );
  }
}
