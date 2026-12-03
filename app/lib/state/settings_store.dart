import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter/widgets.dart';

import '../core/app_log.dart';
import '../core/update.dart';
import '../core/vpn.dart';
import '../l10n/l10n.dart';

/// App preferences, theme, language, split tunneling, and self-updates.
class SettingsStore extends ChangeNotifier {
  static const _prefSettings = 'settings';
  static const _updateEvery = Duration(hours: 24);

  SettingsStore({
    required this.systemRu,
    required this.onLanguageChanged,
    required this.onReconnectNeeded,
  }) {
    _applyLanguage();
  }

  final bool systemRu;
  final VoidCallback onLanguageChanged;
  final VoidCallback onReconnectNeeded;

  /// '' follows the system, else 'ru' / 'en'.
  String language = '';

  bool get ru => language.isEmpty ? systemRu : language == 'ru';

  Locale get locale => Locale(ru ? 'ru' : 'en');

  bool killSwitch = false;

  /// Desktop (Windows / macOS): system proxy instead of TUN.
  /// Defaults to true on macOS (zero-password start) and false on Windows (TUN service).
  bool systemProxy = Vpn.isMacOS;

  bool autostart = false;
  SplitMode splitMode = SplitMode.off;
  Set<String> splitApps = {};
  ThemeMode themeMode = ThemeMode.system;

  // ---- updates ----
  AppUpdate? update;
  bool updateDismissed = false;
  double? updateProgress;
  String? updateError;
  String? updateNotice;
  DateTime? _updateCheckedAt;

  Future<void> load() async {
    final s = await Vpn.getPref(_prefSettings);
    if (s != null) {
      final j = (jsonDecode(s) as Map).cast<String, dynamic>();
      killSwitch = j['killSwitch'] as bool? ?? false;
      systemProxy = j['systemProxy'] as bool? ?? Vpn.isMacOS;
      splitMode = SplitMode.values.asNameMap()[j['split']] ?? SplitMode.off;
      splitApps = {for (final a in j['splitApps'] as List? ?? const []) '$a'};
      themeMode = ThemeMode.values.asNameMap()[j['theme']] ?? ThemeMode.system;
      language = j['lang'] as String? ?? '';
      _applyLanguage();
    }
    if (Vpn.isDesktop) {
      autostart = await Vpn.autostart();
    }
  }

  void _applyLanguage() => tr = lookupL(locale);

  Future<void> _save({bool reconnect = false}) async {
    await Vpn.setPref(
      _prefSettings,
      jsonEncode({
        'killSwitch': killSwitch,
        'systemProxy': systemProxy,
        'split': splitMode.name,
        'splitApps': splitApps.toList(),
        'theme': themeMode.name,
        'lang': language,
      }),
    );
    notifyListeners();
    if (reconnect) onReconnectNeeded();
  }

  Future<void> setSystemProxy(bool on) {
    systemProxy = on;
    return _save(reconnect: true);
  }

  Future<void> setAutostart(bool on) async {
    await Vpn.setAutostart(on);
    autostart = await Vpn.autostart();
    notifyListeners();
  }

  Future<void> setKillSwitch(bool on) {
    killSwitch = on;
    return _save(reconnect: true);
  }

  Future<void> setSplitMode(SplitMode mode) {
    splitMode = mode;
    return _save(reconnect: true);
  }

  Future<void> toggleSplitApp(String package, {bool reconnect = true}) {
    if (!splitApps.remove(package)) splitApps.add(package);
    return _save(reconnect: reconnect && splitMode != SplitMode.off);
  }

  Future<void> setTheme(ThemeMode mode) {
    themeMode = mode;
    return _save();
  }

  Future<void> setLanguage(String lang) {
    language = lang;
    _applyLanguage();
    onLanguageChanged();
    return _save();
  }

  Future<void> disableKillSwitchAndDisconnect() async {
    killSwitch = false;
    await _save();
    await Vpn.disconnect();
  }

  Future<void> checkUpdateIfDue() async {
    final last = _updateCheckedAt;
    if (last != null && DateTime.now().difference(last) < _updateEvery) return;
    await checkUpdate().catchError((_) => false);
  }

  Future<bool> checkUpdate() async {
    _updateCheckedAt = DateTime.now();
    try {
      update = await Updater.check();
    } catch (e) {
      AppLog.add('update check failed: $e');
      rethrow;
    }
    updateDismissed = false;
    notifyListeners();
    return update != null;
  }

  void dismissUpdate() {
    updateDismissed = true;
    notifyListeners();
  }

  Future<void> installUpdate() async {
    final u = update;
    if (u == null || updateProgress != null) return;
    updateError = null;
    updateNotice = null;
    updateProgress = 0;
    notifyListeners();
    try {
      final file = await Updater.download(u, (p) {
        if ((p * 100).floor() == (updateProgress! * 100).floor()) return;
        updateProgress = p;
        notifyListeners();
      });
      updateProgress = null;
      notifyListeners();
      if (!await Vpn.installUpdate(file.path)) {
        updateError = Vpn.isDesktop
            ? tr.appUpdateCancelled
            : Vpn.isTv
            ? tr.appUpdateAllowInstallTv
            : tr.appUpdateAllowInstall;
      } else if (Vpn.isMacOS) {
        updateNotice = tr.appUpdateMacOpened;
      }
    } on UpdateHashMismatch {
      updateError = tr.appUpdateBadFile;
    } catch (e) {
      AppLog.add('update failed: $e');
      updateError = tr.appUpdateFailed;
    }
    updateProgress = null;
    notifyListeners();
  }
}
