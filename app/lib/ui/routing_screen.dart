import 'package:flutter/material.dart';

import '../app_state.dart';
import '../core/routing.dart';
import '../l10n/l10n.dart';
import 'format.dart';

/// "Маршрутизация" (MVP-TZ RT-3): mode, country rules, ads, services, my sites, explain.
class RoutingScreen extends StatelessWidget {
  const RoutingScreen({super.key, required this.app});

  final AppState app;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t.routing)),
      body: ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final theme = Theme.of(context);
          final source = app.routingSource;
          final mode = app.currentMode;
          final t = context.t;
          Widget header(String text) => Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
            child: Text(
              text,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          );
          return ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              header(t.mode),
              RadioGroup<String>(
                groupValue: mode.id,
                onChanged: (id) {
                  if (id != null) app.setMode(id);
                },
                child: Column(
                  children: [
                    for (final m in source.modes)
                      RadioListTile<String>(
                        value: m.id,
                        title: Text(m.name(app.ru)),
                        subtitle: Text(
                          m.id == 'subscription'
                              ? t.modeFromSubscription
                              : _modeHint(m, t),
                        ),
                      ),
                  ],
                ),
              ),
              // RT-3a: everything finer than the mode is folded, so it doesn't look as important.
              const SizedBox(height: 8),
              const Divider(height: 1),
              ExpansionTile(
                leading: const Icon(Icons.tune),
                title: Text(t.fineTuning),
                subtitle: Text(t.fineTuningHint),
                children: _details(context, header),
              ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _details(BuildContext context, Widget Function(String) header) {
    final t = context.t;
    return [
      header(t.rules),
      SwitchListTile(
        value: app.routing.bypassBittorrent,
        onChanged: app.setBypassBittorrent,
        title: Text(t.bypassBittorrent),
        subtitle: const Text('protocol:bittorrent → direct'),
      ),
      SwitchListTile(
        value: app.routing.blockQuic,
        onChanged: app.setBlockQuic,
        title: Text(t.blockQuic),
        subtitle: const Text('udp:443 → block'),
      ),
      SwitchListTile(
        value: app.routing.directLanIp,
        onChanged: app.setDirectLanIp,
        title: Text(t.directLanIp),
        subtitle: const Text('geoip:private → direct'),
      ),
      SwitchListTile(
        value: app.routing.directLanDomains,
        onChanged: app.setDirectLanDomains,
        title: Text(t.directLanDomains),
        subtitle: const Text('geosite:private → direct'),
      ),
      SwitchListTile(
        value: app.routing.bypassRuDomains,
        onChanged: app.setBypassRuDomains,
        title: Text(t.bypassRuDomains),
        subtitle: const Text('geosite:category-ru → direct'),
      ),
      SwitchListTile(
        value: app.routing.bypassRuIp,
        onChanged: app.setBypassRuIp,
        title: Text(t.bypassRuIp),
        subtitle: const Text('geoip:ru → direct'),
      ),
      SwitchListTile(
        value: app.routing.country,
        onChanged: app.setCountry,
        title: Text(t.countryRules),
        subtitle: Text(t.countryRulesHint),
      ),
      SwitchListTile(
        value: app.routing.ads,
        onChanged: app.setAds,
        title: Text(t.blockAds),
      ),
      header(t.services),
      for (final s in services)
        if (s.sites.any((e) => app.geo.siteCategories.contains(e.substring(8))))
          _ServiceTile(app: app, service: s),
      header(t.mySites),
      _SitesSection(app: app, proxy: true),
      _SitesSection(app: app, proxy: false),
      header(t.checkHeader),
      _ExplainBox(app: app),
      header(t.geoHeader),
      ListTile(
        title: Text(t.geoLists),
        subtitle: Text(
          app.geoUpdatedAt == null
              ? t.geoBuiltin
              : t.geoUpdatedAt(formatTime(app.geoUpdatedAt!)),
        ),
        trailing: app.geoUpdating
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : TextButton(
                onPressed: () async {
                  final ok = await app.updateGeo();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(ok ? t.geoUpdated : t.geoUpdateFailed),
                    ),
                  );
                },
                child: Text(t.update),
              ),
      ),
      const SizedBox(height: 8),
      Center(
        child: TextButton(
          onPressed: () => _confirmReset(context),
          child: Text(t.resetRouting),
        ),
      ),
    ];
  }

  String _modeHint(RoutingMode m, L t) => switch (m.id) {
    'blocked' => t.modeHintBlocked,
    'non-ru' => t.modeHintNonRu,
    'all' => t.modeHintAll,
    _ =>
      m.profile.globalProxy ? t.modeHintProxyDefault : t.modeHintDirectDefault,
  };

  Future<void> _confirmReset(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.t.resetRoutingTitle),
        content: Text(context.t.resetRoutingBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.t.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.t.reset),
          ),
        ],
      ),
    );
    if (ok == true) await app.resetRouting();
  }
}

class _ServiceTile extends StatelessWidget {
  const _ServiceTile({required this.app, required this.service});

  final AppState app;
  final Service service;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(service.name),
      trailing: SegmentedButton<ServiceState>(
        showSelectedIcon: false,
        style: const ButtonStyle(visualDensity: VisualDensity.compact),
        segments: [
          ButtonSegment(value: ServiceState.auto, label: Text(context.t.auto)),
          const ButtonSegment(value: ServiceState.proxy, label: Text('VPN')),
          ButtonSegment(
            value: ServiceState.direct,
            label: Text(context.t.directShort),
          ),
        ],
        selected: {app.serviceState(service)},
        onSelectionChanged: (s) => app.setService(service, s.first),
      ),
    );
  }
}

class _SitesSection extends StatelessWidget {
  const _SitesSection({required this.app, required this.proxy});

  final AppState app;
  final bool proxy;

  Future<void> _add(BuildContext context) async {
    final controller = TextEditingController();
    String? error;
    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(proxy ? context.t.alwaysVpn : context.t.alwaysDirect),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: InputDecoration(
              hintText: context.t.siteHint,
              errorText: error,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(context.t.cancel),
            ),
            FilledButton(
              onPressed: () async {
                try {
                  await app.addSite(controller.text, proxy: proxy);
                  if (context.mounted) Navigator.pop(context);
                } on FormatException catch (e) {
                  setState(() => error = e.message);
                }
              },
              child: Text(context.t.add),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = proxy ? app.routing.proxySites : app.routing.directSites;
    return Column(
      children: [
        ListTile(
          title: Text(proxy ? context.t.alwaysVpn : context.t.alwaysDirect),
          subtitle: list.isEmpty ? Text(context.t.emptyList) : null,
          trailing: IconButton(
            tooltip: context.t.add,
            onPressed: () => _add(context),
            icon: const Icon(Icons.add),
          ),
        ),
        for (final entry in list)
          Dismissible(
            key: ValueKey('${proxy ? 'p' : 'd'}:$entry'),
            direction: DismissDirection.endToStart,
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 24),
              color: Theme.of(context).colorScheme.errorContainer,
              child: const Icon(Icons.delete_outline),
            ),
            onDismissed: (_) => app.removeSite(entry),
            child: ListTile(
              dense: true,
              contentPadding: const EdgeInsets.only(left: 32, right: 16),
              title: Text(entry),
            ),
          ),
      ],
    );
  }
}

/// "Куда пойдёт сайт" (RT-9).
class _ExplainBox extends StatefulWidget {
  const _ExplainBox({required this.app});

  final AppState app;

  @override
  State<_ExplainBox> createState() => _ExplainBoxState();
}

class _ExplainBoxState extends State<_ExplainBox> {
  final _controller = TextEditingController();
  String? _result;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    setState(() => _busy = true);
    try {
      final (out, rule) = await widget.app.explain(_controller.text);
      if (!mounted) return;
      final t = context.t;
      final where = switch (out) {
        'proxy' => t.goesVpn,
        'block' => t.goesBlocked,
        _ => t.goesDirect,
      };
      setState(() => _result = t.explainResult(where, rule));
    } on FormatException catch (e) {
      setState(() => _result = e.message);
    } finally {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _controller,
            decoration: InputDecoration(
              hintText: context.t.explainHint,
              border: const OutlineInputBorder(),
              suffixIcon: _busy
                  ? const Padding(
                      padding: EdgeInsets.all(14),
                      child: SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : IconButton(
                      onPressed: _check,
                      icon: const Icon(Icons.search),
                    ),
            ),
            onSubmitted: (_) => _check(),
          ),
          if (_result != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_result!),
            ),
        ],
      ),
    );
  }
}
