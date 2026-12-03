import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/app_log.dart';
import '../core/models.dart';
import '../core/subscription.dart';
import '../core/vpn.dart';

/// Subscriptions, grouped servers, and current server/inbound selection.
class SubscriptionsStore extends ChangeNotifier {
  static const _prefSubs = 'subs';
  static const _prefSelection = 'selection';
  static const _dueEvery = Duration(minutes: 15);

  SubscriptionsStore({required this.isRu});

  final bool Function() isRu;

  List<Subscription> subs = [];
  List<Server> servers = [];
  Selection? selection;
  bool refreshing = false;

  Timer? _dueTimer;

  Future<void> load() async {
    final raw = await Vpn.getPref(_prefSubs);
    if (raw != null) {
      subs = [
        for (final j in jsonDecode(raw) as List)
          Subscription.fromJson((j as Map).cast<String, dynamic>()),
      ];
      // Re-save once so subscriptions from older versions get encrypted.
      unawaited(saveSubs());
    } else {
      await _migrateM0();
    }
    final sel = await Vpn.getPref(_prefSelection);
    selection = sel == null
        ? null
        : Selection.fromJson((jsonDecode(sel) as Map).cast<String, dynamic>());
    regroup();
  }

  void startDueTimer() {
    _dueTimer?.cancel();
    _dueTimer = Timer.periodic(_dueEvery, (_) => unawaited(refreshDue()));
  }

  void stopDueTimer() {
    _dueTimer?.cancel();
    _dueTimer = null;
  }

  @override
  void dispose() {
    stopDueTimer();
    super.dispose();
  }

  Future<void> _migrateM0() async {
    final source = await Vpn.getPref('source');
    if (source == null || source.isEmpty) return;
    final sub = Subscription(id: _newId(), source: source);
    subs = [sub];
    try {
      await refreshSubscription(sub);
    } catch (_) {}
    await saveSubs();
  }

  /// Adds a subscription URL or share link. Throws with a human message on failure.
  Future<bool> addSource(String source) async {
    source = source.trim();
    final existing = subs.where((s) => s.source == source).firstOrNull;
    final sub = existing ?? Subscription(id: _newId(), source: source);
    await refreshSubscription(sub);
    if (existing == null) subs = [...subs, sub];
    regroup();
    var selectedNew = false;
    if (selection == null && servers.isNotEmpty) {
      selection = Selection(servers.first.key);
      await saveSelection();
      selectedNew = true;
    }
    await saveSubs();
    notifyListeners();
    return selectedNew;
  }

  Future<void> removeSubscription(String id) async {
    subs = subs.where((s) => s.id != id).toList();
    regroup();
    if (selection != null && serverByKey(selection!.serverKey) == null) {
      selection = servers.isEmpty ? null : Selection(servers.first.key);
      await saveSelection();
    }
    await saveSubs();
    notifyListeners();
  }

  Future<int> refreshAll() => _refresh(subs);

  Future<int> refreshDue() => _refresh(subs.where((s) => s.isDue).toList());

  /// Refreshes one subscription [id]; returns `null` on success or the human error string.
  Future<String?> refreshOne(String id) async {
    final sub = subs.where((s) => s.id == id).firstOrNull;
    if (sub == null || sub.isLink) return null;
    final failed = await _refresh([sub]);
    return failed > 0 ? sub.lastError : null;
  }

  Future<void> renameSubscription(String id, String title) async {
    final sub = subs.where((s) => s.id == id).firstOrNull;
    if (sub == null) return;
    final trimmed = title.trim();
    sub.customTitle = trimmed.isEmpty ? null : trimmed;
    regroup();
    await saveSubs();
    notifyListeners();
  }

  Future<int> _refresh(List<Subscription> list) async {
    if (list.isEmpty || refreshing) return 0;
    refreshing = true;
    notifyListeners();
    var failed = 0;
    for (final sub in list) {
      try {
        await refreshSubscription(sub);
      } catch (_) {
        failed++;
        AppLog.add('subscription ${sub.displayTitle}: ${sub.lastError}');
      }
    }
    regroup();
    await saveSubs();
    refreshing = false;
    notifyListeners();
    return failed;
  }

  void regroup() {
    final ru = isRu();
    servers = [for (final s in subs) ...Server.group(s, ru: ru)];
  }

  Server? serverByKey(String key) =>
      servers.where((s) => s.key == key).firstOrNull;

  Subscription? subscriptionOf(Server server) =>
      subs.where((s) => s.id == server.subscriptionId).firstOrNull;

  Subscription? get selectedSubscription {
    final server = selection == null ? null : serverByKey(selection!.serverKey);
    return server == null ? subs.firstOrNull : subscriptionOf(server);
  }

  Future<void> select(Selection value) async {
    selection = value;
    await saveSelection();
    notifyListeners();
  }

  Future<void> saveSubs() =>
      Vpn.setPref(_prefSubs, jsonEncode([for (final s in subs) s.toJson()]));

  Future<void> saveSelection() =>
      Vpn.setPref(_prefSelection, jsonEncode(selection?.toJson()));

  static String _newId() =>
      DateTime.now().microsecondsSinceEpoch.toRadixString(36);
}
