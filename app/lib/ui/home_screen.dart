import 'package:flutter/material.dart';

import '../app_state.dart';
import '../core/links.dart';
import '../core/models.dart';
import '../core/vpn.dart';
import '../core/whitelist.dart';
import '../l10n/l10n.dart';
import 'format.dart';
import 'routing_screen.dart';
import 'settings_screen.dart';
import 'source_sheet.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.app});

  final AppState app;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// Explicitly toggled subscription spoilers (when there are multiple subs).
  final Map<String, bool> _subExpanded = {};

  AppState get app => widget.app;

  bool _isSubExpanded(Subscription sub) {
    final manual = _subExpanded[sub.id];
    if (manual != null) return manual;
    final selKey = app.selection?.serverKey;
    if (selKey != null && selKey.startsWith('${sub.id}/')) return true;
    return app.subs.isNotEmpty && app.subs.first.id == sub.id;
  }

  Future<void> _refresh() async {
    final failed = await app.refreshAll();
    if (failed > 0 && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.t.subsRefreshFailed(failed))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: Text(context.t.appTitle),
          actions: [
            if (app.servers.isNotEmpty)
              IconButton(
                tooltip: context.t.refreshSubs,
                onPressed: app.refreshing ? null : _refresh,
                icon: app.refreshing
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh),
              ),
            if (app.servers.isNotEmpty)
              IconButton(
                tooltip: context.t.routing,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => RoutingScreen(app: app),
                  ),
                ),
                icon: const Icon(Icons.alt_route),
              ),
            IconButton(
              tooltip: context.t.settings,
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SettingsScreen(app: app),
                ),
              ),
              icon: const Icon(Icons.settings_outlined),
            ),
          ],
        ),
        body: !app.loaded
            ? const SizedBox.shrink()
            : app.servers.isEmpty
            ? _empty(context)
            : _main(context),
      ),
    );
  }

  Widget _empty(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            context.t.noServers,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(context.t.noServersHint, textAlign: TextAlign.center),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () => showSourceSheet(context, app.addSource),
            icon: const Icon(Icons.add),
            label: Text(context.t.addSubscription),
          ),
          if (botUrl.isNotEmpty) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () => Vpn.openUrl(botUrl),
              icon: const Icon(Icons.send_outlined),
              label: Text(context.t.getSubInBot),
            ),
          ],
        ],
      ),
    ),
  );

  Future<void> _pickMode(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: RadioGroup<String>(
        groupValue: app.currentMode.id,
        onChanged: (id) {
          if (id != null) app.setMode(id);
          Navigator.pop(context);
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final m in app.routingSource.modes)
              RadioListTile<String>(value: m.id, title: Text(m.name(app.ru))),
            ListTile(
              leading: const Icon(Icons.tune),
              title: Text(context.t.setupRouting),
              onTap: () {
                Navigator.pop(context);
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => RoutingScreen(app: app),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    ),
  );

  Widget _main(BuildContext context) {
    final theme = Theme.of(context);
    final plates = [for (final s in app.subs) formatSubInfo(s.info, context.t)]
        .whereType<String>()
        .toList();
    final multipleSubs = app.subs.length > 1;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        _NetIndicator(app: app),
        if (app.update != null &&
            (!app.updateDismissed || app.update!.required))
          UpdatePlate(app: app),
        for (final p in plates)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(p, textAlign: TextAlign.center),
            ),
          ),
        if (app.status.state == VpnState.blocked) _BlockedPlate(app: app),
        const SizedBox(height: 16),
        _ConnectButton(status: app.status, onPressed: app.toggle),
        const SizedBox(height: 12),
        StatusLine(app: app),
        const SizedBox(height: 16),
        Center(
          child: OutlinedButton.icon(
            onPressed: () => _pickMode(context),
            icon: const Icon(Icons.alt_route, size: 18),
            label: Text(app.currentMode.name(app.ru)),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                context.t.servers,
                style: theme.textTheme.titleMedium,
              ),
            ),
            TextButton(
              onPressed: app.pingingAll ? null : app.pingAll,
              child: app.pingingAll
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(context.t.checkAll),
            ),
          ],
        ),
        for (final sub in app.subs)
          if (multipleSubs)
            _SubscriptionSpoiler(
              key: ValueKey('sub:${sub.id}'),
              title: sub.displayTitle,
              count: app.servers
                  .where((s) => s.subscriptionId == sub.id)
                  .length,
              expanded: _isSubExpanded(sub),
              pinging: app.isPingingSubscription(sub.id),
              onPing: () => app.pingSubscription(sub.id),
              onChanged: (v) => setState(() => _subExpanded[sub.id] = v),
              children: [
                for (final server in app.orderedServers(
                  app.servers.where((s) => s.subscriptionId == sub.id).toList(),
                  subId: sub.id,
                ))
                  _InboundCard(
                    key: ValueKey(server.key),
                    app: app,
                    server: server,
                  ),
              ],
            )
          else
            for (final server in app.orderedServers(
              app.servers.where((s) => s.subscriptionId == sub.id).toList(),
              subId: sub.id,
            ))
              _InboundCard(
                key: ValueKey(server.key),
                app: app,
                server: server,
              ),
      ],
    );
  }
}

/// WL-1: 🟢 / 🔴 / ⚪ with a short explanation on tap.
class _NetIndicator extends StatelessWidget {
  const _NetIndicator({required this.app});

  final AppState app;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final (color, label, hint) = switch (app.netState) {
      NetState.open => (Colors.green.shade400, t.netOpen, t.netOpenHint),
      NetState.whitelist => (
        Colors.red.shade400,
        t.netWhitelist,
        t.netWhitelistHint,
      ),
      NetState.unknown => (Colors.grey, t.netUnknown, t.netUnknownHint),
      null => (Colors.grey, t.netChecking, t.netCheckingHint),
    };
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: () => showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(label),
            content: Text(hint),
            actions: [
              TextButton(
                onPressed: () {
                  app.probe();
                  Navigator.pop(context);
                },
                child: Text(t.checkAgain),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: Text(t.gotIt),
              ),
            ],
          ),
        ),
        icon: app.netChecking
            ? const SizedBox.square(
                dimension: 10,
                child: CircularProgressIndicator(strokeWidth: 1.5),
              )
            : Icon(Icons.circle, size: 10, color: color),
        label: Text(label, style: Theme.of(context).textTheme.bodySmall),
      ),
    );
  }
}

/// UPD-2: a newer build; without "Later" when this version is below `min_version`.
class UpdatePlate extends StatelessWidget {
  const UpdatePlate({super.key, required this.app});

  final AppState app;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final theme = Theme.of(context);
    final update = app.update!;
    final progress = app.updateProgress;
    final notes = update.notes(app.ru);
    return Card(
      color: update.required ? theme.colorScheme.errorContainer : null,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              update.required
                  ? t.appUpdateRequired
                  : t.appUpdateAvailable(update.version),
              style: theme.textTheme.titleSmall,
            ),
            if (notes.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(notes, style: theme.textTheme.bodySmall),
            ],
            if (app.updateError != null) ...[
              const SizedBox(height: 4),
              Text(
                app.updateError!,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ],
            const SizedBox(height: 8),
            if (progress != null) ...[
              LinearProgressIndicator(value: progress),
              const SizedBox(height: 4),
              Text(
                t.appUpdateDownloading((progress * 100).round()),
                style: theme.textTheme.bodySmall,
              ),
            ] else
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                children: [
                  if (!update.required)
                    TextButton(
                      onPressed: app.dismissUpdate,
                      child: Text(t.appUpdateLater),
                    ),
                  FilledButton(
                    onPressed: app.installUpdate,
                    child: Text(t.appUpdateInstall),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// KS-3: the kill switch is holding the tunnel.
class _BlockedPlate extends StatelessWidget {
  const _BlockedPlate({required this.app});

  final AppState app;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Text(
              context.t.blockedPlate,
              style: TextStyle(
                color: scheme.onErrorContainer,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              alignment: WrapAlignment.center,
              children: [
                FilledButton(
                  onPressed: app.connect,
                  child: Text(context.t.reconnect),
                ),
                OutlinedButton(
                  onPressed: app.disableKillSwitchAndDisconnect,
                  child: Text(context.t.disableProtection),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ConnectButton extends StatelessWidget {
  const _ConnectButton({required this.status, required this.onPressed});

  final VpnStatus status;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final on = status.isOn;
    return Center(
      child: SizedBox.square(
        dimension: 160,
        child: FilledButton(
          style: FilledButton.styleFrom(
            shape: const CircleBorder(),
            backgroundColor: on
                ? scheme.primary
                : scheme.surfaceContainerHighest,
            foregroundColor: on ? scheme.onPrimary : scheme.onSurface,
          ),
          onPressed: onPressed,
          child: Text(
            on ? context.t.disconnect : context.t.connect,
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

class StatusLine extends StatelessWidget {
  const StatusLine({super.key, required this.app, this.showTraffic = true});

  final AppState app;

  /// Off on TV (TV-TZ 1).
  final bool showTraffic;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = app.status;
    final t = context.t;
    final title = switch (s.state) {
      VpnState.disconnected => t.stateDisconnected,
      VpnState.connecting => t.stateConnecting,
      VpnState.connected =>
        s.since == null
            ? t.stateConnected
            : t.stateConnectedFor(
                formatDuration(DateTime.now().difference(s.since!)),
              ),
      VpnState.error => t.stateError(s.error ?? t.errorUnknown),
      VpnState.blocked => t.stateBlocked,
    };
    return Column(
      children: [
        Text(
          title,
          style: theme.textTheme.titleMedium?.copyWith(
            color: s.state == VpnState.error ? theme.colorScheme.error : null,
          ),
          textAlign: TextAlign.center,
        ),
        if (showTraffic && s.state == VpnState.connected)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '↓ ${formatSpeed(app.rxSpeed, t)}   ↑ ${formatSpeed(app.txSpeed, t)}',
              style: theme.textTheme.bodySmall,
            ),
          ),
        if (app.warning != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              app.warning!,
              style: TextStyle(color: theme.colorScheme.error),
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }
}

class _SubscriptionSpoiler extends StatelessWidget {
  const _SubscriptionSpoiler({
    super.key,
    required this.title,
    required this.count,
    required this.expanded,
    required this.pinging,
    required this.onPing,
    required this.onChanged,
    required this.children,
  });

  final String title;
  final int count;
  final bool expanded;
  final bool pinging;
  final VoidCallback onPing;
  final ValueChanged<bool> onChanged;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Theme(
      data: theme.copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        initiallyExpanded: expanded,
        onExpansionChanged: onChanged,
        tilePadding: const EdgeInsets.symmetric(horizontal: 4),
        childrenPadding: const EdgeInsets.only(bottom: 4),
        title: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$count',
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 4),
            pinging
                ? const Padding(
                    padding: EdgeInsets.all(8),
                    child: SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : IconButton(
                    tooltip: context.t.check,
                    visualDensity: VisualDensity.compact,
                    iconSize: 20,
                    onPressed: onPing,
                    icon: const Icon(Icons.speed),
                  ),
          ],
        ),
        children: children,
      ),
    );
  }
}

class _InboundCard extends StatelessWidget {
  const _InboundCard({
    super.key,
    required this.app,
    required this.server,
  });

  final AppState app;
  final Server server;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final t = context.t;
    final inbound = server.inbound;
    final selected = app.selection?.serverKey == server.key;
    final pinging = app.isPinging(server);
    final result = app.pingOf(server, inbound);
    final (pingText, pingColor) = result == null
        ? ('', null)
        : pingLabel(result, scheme, t);

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: selected
            ? BorderSide(color: scheme.primary, width: 2)
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => app.select(Selection(server.key, inbound.tag)),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 34,
                color: selected
                    ? scheme.primaryContainer
                    : scheme.surfaceContainerHighest,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: RotatedBox(
                  quarterTurns: 3,
                  child: Text(
                    inbound.protocolBadge,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: selected
                          ? scheme.onPrimaryContainer
                          : scheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        server.name,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              inbound.transport,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (pinging)
                            const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          else if (pingText.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: (pingColor ?? scheme.onSurfaceVariant)
                                    .withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                pingText,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: pingColor ?? scheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
