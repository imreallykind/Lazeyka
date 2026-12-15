import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../core/amneziawg.dart';
import '../core/app_log.dart';
import '../core/models.dart';
import '../core/subscription.dart' show describeError;
import '../core/vpn.dart';
import '../core/whitelist.dart';
import '../core/xray_config.dart';
import '../l10n/l10n.dart';
import 'routing_store.dart';
import 'settings_store.dart';
import 'subscriptions_store.dart';

/// Manages VPN connection lifecycle, pings, endpoint resolution, speed counters, and whitelist probing.
class ConnectionController extends ChangeNotifier {
  static const _probeEvery = Duration(minutes: 5);
  static const _pingFresh = Duration(seconds: 30);

  ConnectionController({
    required this.subs,
    required this.routing,
    required this.settings,
  });

  final SubscriptionsStore subs;
  final RoutingStore routing;
  final SettingsStore settings;

  String _logDir = '';
  VpnStatus status = const VpnStatus(VpnState.disconnected);
  String? activeInboundTag;
  String? warning;
  int rxSpeed = 0, txSpeed = 0;

  NetState? netState;
  bool netChecking = false;

  /// Subscriptions whose inbounds are live-sorted by ping.
  final Set<String> _sortedSubs = {};
  final Set<String> _pingingSubs = {};
  bool pingingAll = false;

  bool get sortByPing => _sortedSubs.isNotEmpty;

  bool isPingingSubscription(String subId) => _pingingSubs.contains(subId);

  StreamSubscription<VpnStatus>? _statusSub;
  StreamSubscription<String>? _netSub;
  Timer? _probeTimer;
  Timer? _trafficTimer;
  Timer? _reconnect;
  (int, int)? _lastTraffic;

  final Map<String, PingResult> _pings = {};
  final Set<String> _pinging = {};
  final Map<String, Future<void>> _pingTasks = {};
  final Map<String, DateTime> _pingedAt = {};
  final Map<String, String> _endpointIps = {};

  Future<void> init(String logDir) async {
    _logDir = logDir;
    _statusSub = Vpn.states.listen(_onStatus);
    _onStatus(await Vpn.currentState());
    _netSub = Vpn.networkChanges.listen((_) => unawaited(probe()));
    startProbing();
  }

  void onResumed() {
    Vpn.currentState().then(_onStatus);
    startProbing();
  }

  void onPaused() {
    _stopTraffic();
    _probeTimer?.cancel();
    _probeTimer = null;
  }

  @override
  void dispose() {
    _statusSub?.cancel();
    _netSub?.cancel();
    _probeTimer?.cancel();
    _trafficTimer?.cancel();
    _reconnect?.cancel();
    super.dispose();
  }

  void scheduleReconnect({Duration delay = const Duration(milliseconds: 800)}) {
    _reconnect?.cancel();
    if (status.isOn) {
      _reconnect = Timer(delay, () => connect());
    }
  }

  void flushReconnect() {
    if (_reconnect?.isActive == true) {
      _reconnect?.cancel();
      if (status.isOn) unawaited(connect());
    }
  }

  // ---- whitelist probing ----

  void startProbing() {
    if (Vpn.isTv) return;
    unawaited(probe());
    _probeTimer?.cancel();
    _probeTimer = Timer.periodic(_probeEvery, (_) => unawaited(probe()));
  }

  Future<void> probe() async {
    if (netChecking) return;
    netChecking = true;
    notifyListeners();
    final previous = netState;
    netState = await probeNetwork(_probeEndpoints());
    if (netState != previous) AppLog.add('network: ${netState!.name}');
    netChecking = false;
    notifyListeners();
  }

  List<(String, int)> _probeEndpoints() {
    final endpoints = <(String, int)>{};
    for (final s in subs.servers) {
      for (final inbound in s.inbounds) {
        final cfg = inbound.outbound['settings'];
        if (inbound.outbound['protocol'] == 'hysteria' || cfg is! Map) {
          continue;
        }
        final address = cfg['address'], port = cfg['port'];
        if (address is String && port is num) {
          endpoints.add((address, port.toInt()));
        }
      }
    }
    return endpoints.toList();
  }

  // ---- pings ----

  PingResult? pingOf(Server server, Inbound inbound) =>
      _pings['${server.key}|${inbound.tag}'];

  bool isPinging(Server server) => _pinging.contains(server.key);

  int? bestDelay(Server server) {
    int? best;
    for (final i in server.inbounds) {
      final d = pingOf(server, i)?.delayMs;
      if (d != null && (best == null || d < best)) best = d;
    }
    return best;
  }

  Future<void> pingServer(Server server) =>
      _pingTasks[server.key] ??= _pingServer(server).whenComplete(() {
        _pingTasks.remove(server.key);
      });

  Future<void> _pingServer(Server server) async {
    _pinging.add(server.key);
    for (final i in server.inbounds) {
      _pings.remove('${server.key}|${i.tag}');
    }
    notifyListeners();
    try {
      for (
        var start = 0;
        start < server.inbounds.length;
        start += Vpn.pingBatchSize
      ) {
        final chunk = server.inbounds
            .skip(start)
            .take(Vpn.pingBatchSize)
            .toList();
        await _resolveEndpoints(chunk);
        final results = await Vpn.ping([
          for (final i in chunk) withEndpointIps(i.outbound, _endpointIps),
        ]);
        for (var k = 0; k < chunk.length && k < results.length; k++) {
          _pings['${server.key}|${chunk[k].tag}'] = results[k];
        }
        notifyListeners();
      }
      _pingedAt[server.key] = DateTime.now();
    } catch (_) {
      for (final i in server.inbounds) {
        _pings['${server.key}|${i.tag}'] = const PingResult(null);
      }
    } finally {
      _pinging.remove(server.key);
      notifyListeners();
    }
  }

  /// Orders [list] live by ping when sorted:
  /// 1) Alive inbounds sorted ascending by delay (fastest on top)
  /// 2) Not yet checked / currently pinging (original order)
  /// 3) Failed / no response (original order at the bottom)
  List<Server> orderedServers(List<Server> list, {String? subId}) {
    final shouldSort = subId != null ? _sortedSubs.contains(subId) : sortByPing;
    if (!shouldSort) return list;
    final indexed = list.indexed.toList();
    indexed.sort((a, b) {
      final ra = pingOf(a.$2, a.$2.inbound);
      final rb = pingOf(b.$2, b.$2.inbound);
      final ga = ra == null ? 1 : (ra.delayMs != null ? 0 : 2);
      final gb = rb == null ? 1 : (rb.delayMs != null ? 0 : 2);
      if (ga != gb) return ga.compareTo(gb);
      if (ga == 0) {
        final cmp = ra!.delayMs!.compareTo(rb!.delayMs!);
        if (cmp != 0) return cmp;
      }
      return a.$1.compareTo(b.$1);
    });
    return [for (final e in indexed) e.$2];
  }

  /// Pings every inbound across all subscriptions in batches, sorting live after each batch.
  Future<void> pingAll() async {
    if (pingingAll) return;
    final list = List<Server>.from(subs.servers);
    if (list.isEmpty) return;

    pingingAll = true;
    for (final s in subs.subs) {
      _sortedSubs.add(s.id);
      _pingingSubs.add(s.id);
    }
    try {
      await _pingList(list);
    } finally {
      for (final s in subs.subs) {
        _pingingSubs.remove(s.id);
      }
      pingingAll = false;
      notifyListeners();
    }
  }

  /// Pings and live-sorts only the inbounds of a single subscription [subId].
  Future<void> pingSubscription(String subId) async {
    if (pingingAll || _pingingSubs.contains(subId)) return;
    final list = subs.servers.where((s) => s.subscriptionId == subId).toList();
    if (list.isEmpty) return;

    _sortedSubs.add(subId);
    _pingingSubs.add(subId);
    try {
      await _pingList(list);
    } finally {
      _pingingSubs.remove(subId);
      notifyListeners();
    }
  }

  Future<void> _pingList(List<Server> list) async {
    for (final s in list) {
      _pinging.add(s.key);
      for (final i in s.inbounds) {
        _pings.remove('${s.key}|${i.tag}');
      }
    }
    notifyListeners();

    try {
      final inbounds = [for (final s in list) s.inbound];
      await _resolveEndpoints(inbounds);
      final outbounds = [
        for (final i in inbounds) withEndpointIps(i.outbound, _endpointIps),
      ];
      await for (final (idx, res) in Vpn.pingStream(outbounds)) {
        if (idx < 0 || idx >= list.length) continue;
        final s = list[idx];
        _pings['${s.key}|${s.inbound.tag}'] = res;
        _pingedAt[s.key] = DateTime.now();
        _pinging.remove(s.key);
        // Live re-sort immediately as each individual inbound replies.
        notifyListeners();
      }
    } catch (_) {
      for (final s in list) {
        if (_pinging.contains(s.key)) {
          _pings['${s.key}|${s.inbound.tag}'] = const PingResult(null);
        }
      }
    } finally {
      for (final s in list) {
        if (_pinging.remove(s.key) &&
            !_pings.containsKey('${s.key}|${s.inbound.tag}')) {
          _pings['${s.key}|${s.inbound.tag}'] = const PingResult(null);
        }
      }
      notifyListeners();
    }
  }

  // ---- connection ----

  Future<void> toggle() => status.isOn ? Vpn.disconnect() : connect();

  Future<void> connect() async {
    final sel = subs.selection;
    final server = sel == null ? null : subs.serverByKey(sel.serverKey);
    if (server == null || server.inbounds.isEmpty) return;
    warning = null;

    Inbound? inbound;
    if (sel!.inboundTag != null) {
      inbound = server.inbounds
          .where((i) => i.tag == sel.inboundTag)
          .firstOrNull;
    }
    if (inbound == null) {
      final pinged = _pingedAt[server.key];
      if (bestDelay(server) == null ||
          pinged == null ||
          DateTime.now().difference(pinged) > _pingFresh) {
        await pingServer(server);
      }
      inbound = server.inbounds.first;
      int? best;
      for (final i in server.inbounds) {
        final d = pingOf(server, i)?.delayMs;
        if (d != null && (best == null || d < best)) {
          best = d;
          inbound = i;
        }
      }
    }
    activeInboundTag = inbound!.tag;
    AppLog.add(
      'pings: ${[for (final i in server.inbounds) '${i.name}=${pingOf(server, i)?.delayMs}'].join(', ')}',
    );
    notifyListeners();
    AppLog.add(
      'connect: ${server.name} / ${inbound.name} (${inbound.transport}), mode ${routing.currentMode.id}',
    );
    await _resolveEndpoints([inbound, ..._autoAlternatives(inbound)]);
    final effectiveSplit = settings.splitApps.isEmpty
        ? SplitMode.off
        : settings.splitMode;
    try {
      await Vpn.connect(
        _config(inbound),
        killSwitch: settings.killSwitch,
        split: effectiveSplit,
        splitApps: settings.splitApps.toList(),
        systemProxy: Vpn.isDesktop && settings.systemProxy,
        notify: {
          'label': server.displayLabel,
          'on': tr.stateConnected,
          'open': tr.netOpen,
          'whitelist': tr.netWhitelistNotif,
          'probe': !Vpn.isTv,
          'servers': [
            for (final (h, p) in _probeEndpoints().take(3)) [h, p],
          ],
        },
      );
    } catch (e) {
      AppLog.add('connect failed: $e');
      _onStatus(VpnStatus(VpnState.error, error: describeError(e)));
    }
  }

  String? currentConfigPreview() {
    final sel = subs.selection;
    final server = sel == null ? null : subs.serverByKey(sel.serverKey);
    final inbound =
        server?.inbounds.where((i) => i.tag == activeInboundTag).firstOrNull ??
        server?.inbounds.firstOrNull;
    if (inbound == null) return null;
    final config = _config(inbound);
    return maskSecrets(const JsonEncoder.withIndent('  ').convert(config));
  }

  InboundKind get _inboundKind {
    if (Vpn.isDesktop && settings.systemProxy) return InboundKind.systemProxy;
    if (Vpn.isWindows) return InboundKind.windowsTun;
    if (Vpn.isMacOS) return InboundKind.macosTun;
    return InboundKind.androidTun;
  }

  Map<String, dynamic> _config(Inbound inbound) {
    final useProcessSplit =
        Vpn.isWindows || (Vpn.isMacOS && !settings.systemProxy);
    return buildXrayConfig(
      withEndpointIps(inbound.outbound, _endpointIps),
      routing: routing.buildCurrentRouting(),
      geoDir: routing.geo.dir,
      logDir: _logDir,
      inbound: _inboundKind,
      serverHosts: _serverHosts(),
      bypassProcesses:
          useProcessSplit &&
              settings.splitMode == SplitMode.exclude &&
              settings.splitApps.isNotEmpty
          ? settings.splitApps.toList()
          : const [],
      onlyProcesses:
          useProcessSplit &&
              settings.splitMode == SplitMode.include &&
              settings.splitApps.isNotEmpty
          ? settings.splitApps.toList()
          : const [],
      alternatives: [
        for (final i in _autoAlternatives(inbound))
          withEndpointIps(i.outbound, _endpointIps),
      ],
    );
  }

  Future<void> _resolveEndpoints(List<Inbound> inbounds) async {
    final hosts = {
      for (final i in inbounds)
        if (wireguardHost(i.outbound) case final String h
            when InternetAddress.tryParse(h) == null)
          h,
    };
    for (final host in hosts) {
      try {
        final found = await InternetAddress.lookup(
          host,
          type: InternetAddressType.IPv4,
        ).timeout(const Duration(seconds: 5));
        if (found.isNotEmpty) _endpointIps[host] = found.first.address;
      } catch (e) {
        AppLog.add('resolve $host: $e');
      }
    }
  }

  List<Inbound> _autoAlternatives(Inbound chosen) {
    final sel = subs.selection;
    if (sel == null || sel.inboundTag != null) return const [];
    final server = subs.serverByKey(sel.serverKey);
    return [...?server?.inbounds.where((i) => i.tag != chosen.tag)];
  }

  List<String> _serverHosts() => {
    for (final s in subs.servers)
      for (final i in s.inbounds)
        if ((i.outbound['settings'] as Map?)?['address'] case final String a)
          a
        else if (wireguardHost(i.outbound) case final String h)
          h,
  }.toList();

  void _onStatus(VpnStatus s) {
    if (s.state != status.state) {
      AppLog.add(
        'vpn: ${s.state.name}${s.error == null ? '' : ' (${s.error})'}',
      );
    }
    final becameConnected =
        s.state == VpnState.connected && status.state != VpnState.connected;
    status = s;
    if (s.state == VpnState.connected) {
      _startTraffic();
      if (becameConnected) unawaited(_checkActive());
    } else {
      _stopTraffic();
      if (!s.isOn) warning = null;
    }
    notifyListeners();
  }

  Future<void> _checkActive() async {
    final sel = subs.selection;
    final server = sel == null ? null : subs.serverByKey(sel.serverKey);
    final inbound = server?.inbounds
        .where((i) => i.tag == activeInboundTag)
        .firstOrNull;
    if (server == null || inbound == null) return;
    final r = await Vpn.ping([withEndpointIps(inbound.outbound, _endpointIps)]);
    if (r.isNotEmpty) _pings['${server.key}|${inbound.tag}'] = r.first;
    final dead = r.isNotEmpty && r.first.delayMs == null;
    warning = dead && sel?.inboundTag != null ? tr.serverNotResponding : null;
    notifyListeners();
  }

  void _startTraffic() {
    if (_trafficTimer != null) return;
    _lastTraffic = null;
    _trafficTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      final now = await Vpn.traffic();
      final last = _lastTraffic;
      _lastTraffic = now;
      if (last == null) return;
      rxSpeed = (now.$1 - last.$1).clamp(0, 1 << 40);
      txSpeed = (now.$2 - last.$2).clamp(0, 1 << 40);
      notifyListeners();
    });
  }

  void _stopTraffic() {
    _trafficTimer?.cancel();
    _trafficTimer = null;
    rxSpeed = txSpeed = 0;
  }
}
