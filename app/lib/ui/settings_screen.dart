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
    app.showNotice(text);
  }

  Future<void> _shareLogs(BuildContext context) async {
    final t = context.t;
    await Vpn.share(await app.collectLogs());
    if (Vpn.isDesktop && context.mounted) {
      app.showNotice(t.logsSaved);
    }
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
                subtitle: Text(
                  app.systemProxy
                      ? t.systemProxyHint
                      : (Vpn.isMacOS ? t.tunHintMac : t.tunHint),
                ),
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
                title: Text(Vpn.isMacOS ? t.autostartMac : t.autostart),
                subtitle: Text(
                  Vpn.isMacOS ? t.autostartHintMac : t.autostartHint,
                ),
              ),
            if (Vpn.isAndroid || Vpn.isDesktop)
              ListTile(
                leading: const Icon(Icons.apps),
                enabled: !(Vpn.isMacOS && app.systemProxy),
                title: Text(t.splitTunneling),
                subtitle: Text(
                  Vpn.isMacOS && app.systemProxy
                      ? t.splitHintProxy
                      : app.splitMode == SplitMode.off || app.splitApps.isEmpty
                      ? t.splitOffShort
                      : switch (app.splitMode) {
                          SplitMode.off => t.splitOffShort,
                          SplitMode.exclude => t.splitExcludeCount(
                            app.splitApps.length,
                          ),
                          SplitMode.include => t.splitIncludeCount(
                            app.splitApps.length,
                          ),
                        },
                ),
                onTap: Vpn.isMacOS && app.systemProxy
                    ? null
                    : () => _open(context, SplitScreen(app: app)),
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
              onTap: () => _shareLogs(context),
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
                    _TextScreen(app: app, title: t.logs, load: app.collectLogs),
                  ),
                ),
                ListTile(
                  title: Text(t.xrayConfig),
                  subtitle: Text(t.viewOnly),
                  onTap: () => _open(
                    context,
                    _TextScreen(
                      app: app,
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

/// Per-app split tunneling (Android, Windows & macOS TUN).
class SplitScreen extends StatefulWidget {
  const SplitScreen({super.key, required this.app});

  final AppState app;

  @override
  State<SplitScreen> createState() => _SplitScreenState();
}

class _SplitScreenState extends State<SplitScreen> {
  List<InstalledApp>? _apps;
  bool _loading = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    widget.app.flushReconnect();
    super.dispose();
  }

  Future<void> _reload() async {
    setState(() => _loading = true);
    final list = await Vpn.apps();
    if (mounted) {
      setState(() {
        _apps = list;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    final t = context.t;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(t.splitTunneling),
        actions: [
          if (Vpn.isDesktop)
            IconButton(
              tooltip: t.update,
              onPressed: _loading ? null : _reload,
              icon: _loading
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh),
            ),
        ],
      ),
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
                        a.label.toLowerCase().contains(_query) ||
                        a.package.toLowerCase().contains(_query),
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
                if (Vpn.isDesktop)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 16,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            Vpn.isMacOS ? t.splitMacHint : t.splitWindowsHint,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (app.splitApps.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        t.splitSelectAtLeastOne,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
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
                            onChanged: (_) => app.toggleSplitApp(
                              apps[i].package,
                              immediate: false,
                            ),
                            title: Text(apps[i].label),
                            subtitle: Text(
                              apps[i].package,
                              style: theme.textTheme.bodySmall,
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
  const _TextScreen({
    required this.app,
    required this.title,
    required this.load,
  });

  final AppState app;
  final String title;
  final Future<String> Function() load;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return FutureBuilder<String>(
      future: load(),
      builder: (context, snap) {
        final text = snap.data ?? '';
        return Scaffold(
          appBar: AppBar(
            title: Text(title),
            actions: [
              IconButton(
                tooltip: t.copy,
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: text));
                  if (context.mounted) app.showNotice(t.copied);
                },
                icon: const Icon(Icons.copy),
              ),
              IconButton(
                tooltip: t.share,
                onPressed: () async {
                  await Vpn.share(text);
                  if (Vpn.isDesktop && context.mounted) {
                    app.showNotice(t.logsSaved);
                  }
                },
                icon: const Icon(Icons.share),
              ),
            ],
          ),
          body: snap.connectionState != ConnectionState.done
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(12),
                  child: SelectableText(
                    text.isEmpty ? t.emptyText : text,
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
