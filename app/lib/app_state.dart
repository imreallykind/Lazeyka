import 'dart:async';

import 'package:flutter/material.dart'
    show GlobalKey, ScaffoldMessengerState, SnackBar, Text, ThemeMode;
import 'package:flutter/widgets.dart';

import 'core/app_log.dart';
import 'core/geo.dart';
import 'core/models.dart';
import 'core/routing.dart';
import 'core/subscription.dart' show describeError;
import 'core/update.dart';
import 'core/vpn.dart';
import 'core/whitelist.dart';
import 'core/win_shell.dart';
import 'l10n/l10n.dart';
import 'state/connection_controller.dart';
import 'state/routing_store.dart';
import 'state/settings_store.dart';
import 'state/subscriptions_store.dart';

/// Top-level coordinator composing the four domain stores:
/// [subscriptions], [routingStore], [settings], and [connection].
class AppState extends ChangeNotifier with WidgetsBindingObserver {
  AppState({required this.systemRu}) {
    settings = SettingsStore(
      systemRu: systemRu,
      onLanguageChanged: () => subscriptions.regroup(),
      onReconnectNeeded: () => connection.scheduleReconnect(),
    );
    subscriptions = SubscriptionsStore(isRu: () => settings.ru);
    routingStore = RoutingStore(
      selectedSubscription: () => subscriptions.selectedSubscription,
      isRu: () => settings.ru,
      onRoutingChanged: () => connection.scheduleReconnect(),
    );
    connection = ConnectionController(
      subs: subscriptions,
      routing: routingStore,
      settings: settings,
    );

    settings.addListener(notifyListeners);
    subscriptions.addListener(notifyListeners);
    routingStore.addListener(notifyListeners);
    connection.addListener(notifyListeners);
  }

  final bool systemRu;
  final messengerKey = GlobalKey<ScaffoldMessengerState>();

  late final SettingsStore settings;
  late final SubscriptionsStore subscriptions;
  late final RoutingStore routingStore;
  late final ConnectionController connection;

  bool loaded = false;

  void showNotice(String text) {
    final messenger = messengerKey.currentState;
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _handleDeeplink(String url) async {
    if (Vpn.isDesktop) unawaited(WinShell.show().catchError((_) {}));
    try {
      await addSource(url);
      showNotice(tr.subAdded);
    } catch (e) {
      showNotice(tr.addFailed(describeError(e)));
    }
  }

  // ---- lifecycle ----

  Future<void> init() async {
    WidgetsBinding.instance.addObserver(this);
    Vpn.onDeeplink((url) => unawaited(_handleDeeplink(url)));

    final files = await Vpn.filesDir();
    final logDir = '$files/logs';
    AppLog.init(logDir);

    await settings.load();
    await subscriptions.load();
    await routingStore.load(filesDir: files, systemRu: systemRu);
    await connection.init(logDir);

    loaded = true;
    notifyListeners();

    final link = await Vpn.takeDeeplink();
    if (link != null) unawaited(_handleDeeplink(link));
    unawaited(subscriptions.refreshDue());
    subscriptions.startDueTimer();
    unawaited(routingStore.updateGeoIfDue());
    unawaited(settings.checkUpdateIfDue());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    settings.removeListener(notifyListeners);
    subscriptions.removeListener(notifyListeners);
    routingStore.removeListener(notifyListeners);
    connection.removeListener(notifyListeners);
    connection.dispose();
    subscriptions.dispose();
    routingStore.dispose();
    settings.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(subscriptions.refreshDue());
      subscriptions.startDueTimer();
      if (loaded) {
        unawaited(routingStore.updateGeoIfDue());
        unawaited(settings.checkUpdateIfDue());
        connection.onResumed();
      }
    } else if (state == AppLifecycleState.paused) {
      connection.onPaused();
      subscriptions.stopDueTimer();
    }
  }

  // ---- settings facade ----

  String get language => settings.language;
  bool get ru => settings.ru;
  Locale get locale => settings.locale;
  bool get killSwitch => settings.killSwitch;
  bool get systemProxy => settings.systemProxy;
  bool get autostart => settings.autostart;
  SplitMode get splitMode => settings.splitMode;
  Set<String> get splitApps => settings.splitApps;
  ThemeMode get themeMode => settings.themeMode;

  Future<void> setSystemProxy(bool on) => settings.setSystemProxy(on);
  Future<void> setAutostart(bool on) => settings.setAutostart(on);
  Future<void> setKillSwitch(bool on) => settings.setKillSwitch(on);
  Future<void> setSplitMode(SplitMode mode) => settings.setSplitMode(mode);
  Future<void> toggleSplitApp(String package, {bool immediate = true}) async {
    await settings.toggleSplitApp(package, reconnect: false);
    if (settings.splitMode != SplitMode.off) {
      connection.scheduleReconnect(
        delay: immediate
            ? const Duration(milliseconds: 800)
            : const Duration(milliseconds: 2200),
      );
    }
  }

  void flushReconnect() => connection.flushReconnect();

  Future<void> setTheme(ThemeMode mode) => settings.setTheme(mode);
  Future<void> setLanguage(String lang) => settings.setLanguage(lang);
  Future<void> disableKillSwitchAndDisconnect() =>
      settings.disableKillSwitchAndDisconnect();

  // ---- updates facade ----

  AppUpdate? get update => settings.update;
  bool get updateDismissed => settings.updateDismissed;
  double? get updateProgress => settings.updateProgress;
  String? get updateError => settings.updateError;
  String? get updateNotice => settings.updateNotice;

  Future<bool> checkUpdate() => settings.checkUpdate();
  void dismissUpdate() => settings.dismissUpdate();
  Future<void> installUpdate() => settings.installUpdate();

  // ---- subscriptions facade ----

  List<Subscription> get subs => subscriptions.subs;
  List<Server> get servers => subscriptions.servers;
  Selection? get selection => subscriptions.selection;
  bool get refreshing => subscriptions.refreshing;

  Future<void> addSource(String source) async {
    await subscriptions.addSource(source);
  }

  Future<void> removeSubscription(String id) =>
      subscriptions.removeSubscription(id);
  Future<String?> refreshOne(String id) => subscriptions.refreshOne(id);
  Future<void> renameSubscription(String id, String title) =>
      subscriptions.renameSubscription(id, title);
  Future<int> refreshAll() => subscriptions.refreshAll();
  Future<int> refreshDue() => subscriptions.refreshDue();
  Server? serverByKey(String key) => subscriptions.serverByKey(key);
  Subscription? subscriptionOf(Server server) =>
      subscriptions.subscriptionOf(server);

  Future<void> select(Selection value) async {
    await subscriptions.select(value);
    if (connection.status.isOn) await connection.connect();
  }

  // ---- routing & geo facade ----

  Geo get geo => routingStore.geo;
  RoutingSettings get routing => routingStore.settings;
  DateTime? get geoUpdatedAt => routingStore.geoUpdatedAt;
  bool get geoUpdating => routingStore.geoUpdating;
  RoutingSource get routingSource => routingStore.source;
  RoutingMode get currentMode => routingStore.currentMode;

  ServiceState serviceState(Service s) => routingStore.serviceState(s);
  BuiltRouting buildCurrentRouting() => routingStore.buildCurrentRouting();
  Future<void> setMode(String id) => routingStore.setMode(id);
  Future<void> setCountry(bool on) => routingStore.setCountry(on);
  Future<void> setAds(bool on) => routingStore.setAds(on);
  Future<void> setBypassBittorrent(bool on) =>
      routingStore.setBypassBittorrent(on);
  Future<void> setBlockQuic(bool on) => routingStore.setBlockQuic(on);
  Future<void> setDirectLan(bool on) => routingStore.setDirectLan(on);
  Future<void> setService(Service s, ServiceState state) =>
      routingStore.setService(s, state);
  Future<void> addSite(String input, {required bool proxy}) =>
      routingStore.addSite(input, proxy: proxy);
  Future<void> removeSite(String entry) => routingStore.removeSite(entry);
  Future<void> resetRouting() => routingStore.resetRouting();
  Future<(String, String)> explain(String input) => routingStore.explain(input);
  Future<bool> updateGeo() => routingStore.updateGeo();

  // ---- connection & diagnostics facade ----

  VpnStatus get status => connection.status;
  String? get activeInboundTag => connection.activeInboundTag;
  String? get warning => connection.warning;
  int get rxSpeed => connection.rxSpeed;
  int get txSpeed => connection.txSpeed;
  NetState? get netState => connection.netState;
  bool get netChecking => connection.netChecking;
  bool get sortByPing => connection.sortByPing;
  bool get pingingAll => connection.pingingAll;

  Future<void> probe() => connection.probe();
  PingResult? pingOf(Server server, Inbound inbound) =>
      connection.pingOf(server, inbound);
  bool isPinging(Server server) => connection.isPinging(server);
  bool isPingingSubscription(String subId) =>
      connection.isPingingSubscription(subId);
  int? bestDelay(Server server) => connection.bestDelay(server);
  List<Server> orderedServers(List<Server> list, {String? subId}) =>
      connection.orderedServers(list, subId: subId);
  Future<void> pingServer(Server server) => connection.pingServer(server);
  Future<void> pingSubscription(String subId) =>
      connection.pingSubscription(subId);
  Future<void> pingAll() => connection.pingAll();
  Future<void> toggle() => connection.toggle();
  Future<void> connect() => connection.connect();
  String? currentConfigPreview() => connection.currentConfigPreview();

  /// Masked app + core logs for "Отправить логи" (LOG-2).
  Future<String> collectLogs() async {
    final core = await Vpn.readCoreLog();
    return maskSecrets('== Лазейка ==\n${AppLog.read()}\n== Xray ==\n$core');
  }
}
