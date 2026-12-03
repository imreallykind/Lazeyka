import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../app_state.dart';
import '../core/models.dart';
import '../core/tv_import.dart';
import '../core/update.dart';
import '../core/vpn.dart';
import '../l10n/l10n.dart';
import 'format.dart';
import 'home_screen.dart' show StatusLine, UpdatePlate;
import 'source_sheet.dart';

/// TV-TZ TV-2: the button, the server and its ping, driven by the remote only
/// (arrows, OK, Back). Landscape: the button on the left, servers on the right.
class TvHomeScreen extends StatelessWidget {
  const TvHomeScreen({super.key, required this.app});

  final AppState app;

  void _openSettings(BuildContext context) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => TvSettingsScreen(app: app)));

  Future<void> _refresh(BuildContext context) async {
    final failed = await app.refreshAll();
    if (failed > 0 && context.mounted) {
      app.showNotice(context.t.subsRefreshFailed(failed));
    }
  }

  void _cycleMode() {
    final modes = app.routingSource.modes;
    if (modes.isEmpty) return;
    final idx = modes.indexWhere((m) => m.id == app.currentMode.id);
    final next = modes[(idx + 1) % modes.length];
    app.setMode(next.id);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => Scaffold(
        body: SafeArea(
          minimum: const EdgeInsets.fromLTRB(48, 24, 48, 24),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      t.appTitle,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                  if (app.servers.isNotEmpty) ...[
                    _FocusFrame(
                      circle: true,
                      child: IconButton(
                        tooltip: t.refreshSubs,
                        onPressed: app.refreshing
                            ? null
                            : () => _refresh(context),
                        icon: app.refreshing
                            ? const SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.refresh),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  _FocusFrame(
                    circle: true,
                    child: IconButton(
                      tooltip: t.settings,
                      onPressed: () => _openSettings(context),
                      icon: const Icon(Icons.settings_outlined),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                child: !app.loaded
                    ? const SizedBox.shrink()
                    : app.servers.isEmpty
                    ? _empty(context)
                    : _main(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // TV-3: without servers the QR import is the whole screen; servers appear on success.
  Widget _empty(BuildContext context) => TvImportView(app: app);

  Widget _main(BuildContext context) {
    final t = context.t;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = app.status;
    final connecting = status.state == VpnState.connecting;
    final connected = status.state == VpnState.connected;
    final (bg, fg, label) = switch (true) {
      _ when connected => (scheme.primary, scheme.onPrimary, t.disconnect),
      _ when connecting => (
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
        t.cancelConnect,
      ),
      _ => (scheme.surfaceContainerHighest, scheme.onSurface, t.connect),
    };
    // 200 on a 960×540 TV; smaller when the screen is lower (TV test mode on a phone).
    final button = (MediaQuery.sizeOf(context).height * 0.4).clamp(
      120.0,
      200.0,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 4,
          child: SingleChildScrollView(
            child: Column(
              children: [
                if (app.update != null &&
                    (!app.updateDismissed || app.update!.required))
                  UpdatePlate(app: app),
                const SizedBox(height: 16),
                _FocusFrame(
                  circle: true,
                  child: SizedBox.square(
                    dimension: button,
                    child: FilledButton(
                      autofocus: true,
                      style: FilledButton.styleFrom(
                        shape: const CircleBorder(),
                        backgroundColor: bg,
                        foregroundColor: fg,
                        textStyle: theme.textTheme.titleLarge,
                      ),
                      onPressed: app.toggle,
                      // One line: shrink the label rather than break the word.
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(label, maxLines: 1),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                StatusLine(app: app, showTraffic: false),
                const SizedBox(height: 12),
                _FocusFrame(
                  child: OutlinedButton.icon(
                    onPressed: _cycleMode,
                    icon: const Icon(Icons.alt_route, size: 18),
                    label: Text(app.currentMode.name(app.ru)),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 32),
        Expanded(
          flex: 5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(t.servers, style: theme.textTheme.titleLarge),
                  ),
                  _FocusFrame(
                    child: TextButton(
                      onPressed: app.pingingAll ? null : app.pingAll,
                      child: Text(t.checkAll),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView(
                  children: [
                    for (final server in app.orderedServers(app.servers))
                      _ServerTile(
                        key: ValueKey(server.key),
                        app: app,
                        server: server,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// OK on an inbound: select it and connect.
class _ServerTile extends StatelessWidget {
  const _ServerTile({super.key, required this.app, required this.server});

  final AppState app;
  final Server server;

  Future<void> _choose() async {
    await app.select(Selection(server.key, server.inbound.tag));
    if (!app.status.isOn) await app.connect();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final inbound = server.inbound;
    final selected = app.selection?.serverKey == server.key;
    final result = app.pingOf(server, inbound);
    final (pingText, pingColor) = app.isPinging(server)
        ? ('…', null)
        : result == null
        ? ('', null)
        : pingLabel(result, scheme, t);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: _FocusFrame(
        child: Material(
          color: selected
              ? scheme.primaryContainer
              : scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: _choose,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      inbound.protocolBadge,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          server.name,
                          style: theme.textTheme.titleMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          inbound.transport,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    pingText,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: pingColor,
                    ),
                  ),
                  if (selected) ...[
                    const SizedBox(width: 12),
                    Icon(Icons.check, color: scheme.primary),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// TV-TZ TV-3: QR with the TV's import page; the phone sends a link there.
class TvImportView extends StatefulWidget {
  const TvImportView({super.key, required this.app, this.onDone});

  final AppState app;

  /// Called after a link was added (e.g. to close the screen).
  final VoidCallback? onDone;

  @override
  State<TvImportView> createState() => _TvImportViewState();
}

class _TvImportViewState extends State<TvImportView> {
  TvImportServer? _server;
  bool _starting = true;
  bool _noNetwork = false;
  bool _added = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _server?.close();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _starting = true;
      _noNetwork = false;
    });
    final server = await TvImportServer.start((link) async {
      await widget.app.addSource(link);
      _added = true;
    });
    if (!mounted) {
      await server?.close();
      return;
    }
    setState(() {
      _server = server;
      _starting = false;
      _noNetwork = server == null;
    });
    await server?.done;
    if (!mounted || server == null) return;
    // Expired, too many wrong keys, or done: no live code any more.
    setState(() => _server = null);
    if (_added) widget.onDone?.call();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final theme = Theme.of(context);
    final server = _server;
    final Widget code;
    if (_starting) {
      code = const SizedBox.square(
        dimension: 280,
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (server == null) {
      code = SizedBox(
        width: 280,
        child: Text(
          _added
              ? t.tvPageDone
              : _noNetwork
              ? t.tvImportNoNetwork
              : t.tvImportExpired,
          style: theme.textTheme.titleMedium,
          textAlign: TextAlign.center,
        ),
      );
    } else {
      code = Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(12),
            child: QrImageView(data: '${server.url}', size: 256),
          ),
          const SizedBox(height: 8),
          Text(
            '${server.url.host}:${server.url.port}',
            style: theme.textTheme.bodyMedium,
          ),
        ],
      );
    }
    final canRestart = !_starting && server == null && !_added;
    return Center(
      child: SingleChildScrollView(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            code,
            const SizedBox(width: 48),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(t.tvImportTitle, style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 16),
                  for (final (i, step) in [
                    t.tvImportStep1,
                    t.tvImportStep2,
                    t.tvImportStep3,
                  ].indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        '${i + 1}. $step',
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text(t.tvImportNote, style: theme.textTheme.bodySmall),
                  const SizedBox(height: 24),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      if (canRestart)
                        _FocusFrame(
                          child: FilledButton(
                            autofocus: true,
                            onPressed: _start,
                            child: Text(t.tvImportRestart),
                          ),
                        ),
                      _FocusFrame(
                        child: FilledButton.tonal(
                          autofocus: !canRestart,
                          onPressed: () async {
                            final added = await showSourceSheet(
                              context,
                              widget.app.addSource,
                            );
                            if (added) widget.onDone?.call();
                          },
                          child: Text(t.tvImportManual),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// TV-TZ TV-5: subscriptions, routing mode, language, version.
class TvSettingsScreen extends StatelessWidget {
  const TvSettingsScreen({super.key, required this.app});

  final AppState app;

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

  void _cycleMode() {
    final modes = app.routingSource.modes;
    if (modes.isEmpty) return;
    final idx = modes.indexWhere((m) => m.id == app.currentMode.id);
    final next = modes[(idx + 1) % modes.length];
    app.setMode(next.id);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Scaffold(
      appBar: AppBar(title: Text(t.settings)),
      body: ListenableBuilder(
        listenable: app,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 8),
          children: [
            _FocusFrame(
              child: ListTile(
                autofocus: true,
                leading: const Icon(Icons.link),
                title: Text(t.subscriptions),
                subtitle: Text('${app.subs.length}'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => TvSubscriptionsScreen(app: app),
                  ),
                ),
              ),
            ),
            // OK cycles through available routing modes.
            _FocusFrame(
              child: ListTile(
                leading: const Icon(Icons.alt_route),
                title: Text(t.routing),
                trailing: Text(
                  app.currentMode.name(app.ru),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                onTap: _cycleMode,
              ),
            ),
            // OK cycles Auto → RU → EN: segmented buttons don't show focus well from a remote.
            _FocusFrame(
              child: ListTile(
                leading: const Icon(Icons.translate),
                title: Text(t.language),
                trailing: Text(switch (app.language) {
                  'ru' => 'RU',
                  'en' => 'EN',
                  _ => t.auto,
                }, style: Theme.of(context).textTheme.titleMedium),
                onTap: () => app.setLanguage(switch (app.language) {
                  '' => 'ru',
                  'ru' => 'en',
                  _ => '',
                }),
              ),
            ),
            _FocusFrame(
              child: ListTile(
                leading: const Icon(Icons.info_outline),
                title: Text(t.version),
                subtitle: Text(t.appUpdateCheck),
                trailing: const Text(appVersion),
                onTap: () => _checkUpdate(context),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Text(
                t.tvSettingsHint,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// TV-5: add (QR import), refresh, delete — every item with a visible focus frame.
class TvSubscriptionsScreen extends StatelessWidget {
  const TvSubscriptionsScreen({super.key, required this.app});

  final AppState app;

  void _add(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) => Scaffold(
        appBar: AppBar(title: Text(context.t.addSubscription)),
        body: TvImportView(app: app, onDone: () => Navigator.pop(context)),
      ),
    ),
  );

  Future<bool> _confirmDelete(BuildContext context, Subscription sub) async {
    final t = context.t;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.deleteSubTitle),
        content: Text(t.deleteSubBody(sub.displayTitle)),
        actions: [
          _FocusFrame(
            child: FilledButton.tonal(
              autofocus: true,
              onPressed: () => Navigator.pop(context, false),
              child: Text(t.cancel),
            ),
          ),
          _FocusFrame(
            child: FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(t.delete),
            ),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _actions(BuildContext context, Subscription sub) async {
    final t = context.t;
    final action = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(sub.displayTitle),
        actions: [
          _FocusFrame(
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(t.cancel),
            ),
          ),
          _FocusFrame(
            child: TextButton(
              onPressed: () => Navigator.pop(context, 'delete'),
              child: Text(t.delete),
            ),
          ),
          if (!sub.isLink)
            _FocusFrame(
              child: FilledButton(
                autofocus: true,
                onPressed: () => Navigator.pop(context, 'refresh'),
                child: Text(t.update),
              ),
            ),
        ],
      ),
    );
    if (action == 'refresh') {
      final err = await app.refreshOne(sub.id);
      if (context.mounted) {
        app.showNotice(err == null ? t.subUpdated : t.updateFailed(err));
      }
    }
    if (action == 'delete' && context.mounted) {
      if (await _confirmDelete(context, sub)) {
        await app.removeSubscription(sub.id);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Scaffold(
      appBar: AppBar(title: Text(t.subscriptions)),
      body: ListenableBuilder(
        listenable: app,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 8),
          children: [
            _FocusFrame(
              child: ListTile(
                autofocus: true,
                leading: const Icon(Icons.qr_code_2),
                title: Text(t.addSubscription),
                onTap: () => _add(context),
              ),
            ),
            for (final sub in app.subs)
              _FocusFrame(
                child: ListTile(
                  leading: const Icon(Icons.link),
                  title: Text(sub.displayTitle),
                  subtitle: Text(
                    sub.lastError != null
                        ? t.updateFailed(sub.lastError!)
                        : [
                            t.serversCount(
                              Server.group(sub, ru: app.ru).length,
                            ),
                            ?formatSubInfo(sub.info, t),
                            if (sub.updatedAt != null)
                              t.updatedAt(formatTime(sub.updatedAt!)),
                          ].join(' · '),
                  ),
                  onTap: () => _actions(context, sub),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A clear frame around whatever holds the remote's focus: the default
/// Material focus overlay is too faint across a room.
class _FocusFrame extends StatefulWidget {
  const _FocusFrame({required this.child, this.circle = false});

  final Widget child;
  final bool circle;

  @override
  State<_FocusFrame> createState() => _FocusFrameState();
}

class _FocusFrameState extends State<_FocusFrame> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (f) => setState(() => _focused = f),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: widget.circle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: widget.circle ? null : BorderRadius.circular(15),
          border: Border.all(
            color: _focused ? color : Colors.transparent,
            width: 3,
          ),
        ),
        child: widget.child,
      ),
    );
  }
}
