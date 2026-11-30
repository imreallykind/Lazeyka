import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/geo.dart';
import '../core/models.dart';
import '../core/routing.dart';
import '../core/vpn.dart';
import '../l10n/l10n.dart';

/// Routing modes, V2Box-style quick toggles, per-service rules, custom sites, and geo databases.
class RoutingStore extends ChangeNotifier {
  static const _prefRouting = 'routing';
  static const _prefGeoBundle = 'geo_bundle';
  static const _prefGeoUpdated = 'geo_updated';

  /// Date of the geo files shipped in assets/geo; bump when replacing them.
  static const _geoBundleVersion = '2026-11-04';
  static const _geoUpdateEvery = Duration(hours: 24);

  RoutingStore({
    required this.selectedSubscription,
    required this.isRu,
    required this.onRoutingChanged,
  });

  final Subscription? Function() selectedSubscription;
  final bool Function() isRu;
  final VoidCallback onRoutingChanged;

  late Geo geo;
  RoutingSettings settings = RoutingSettings();
  DateTime? geoUpdatedAt;
  bool geoUpdating = false;

  Future<void> load({required String filesDir, required bool systemRu}) async {
    final r = await Vpn.getPref(_prefRouting);
    settings = r == null
        ? RoutingSettings(country: systemRu)
        : RoutingSettings.fromJson(
            (jsonDecode(r) as Map).cast<String, dynamic>(),
          );

    geo = Geo('$filesDir/geo');
    await geo.install(
      bundleVersion: _geoBundleVersion,
      installedVersion: await Vpn.getPref(_prefGeoBundle),
    );
    await Vpn.setPref(_prefGeoBundle, _geoBundleVersion);
    final updated = int.tryParse(await Vpn.getPref(_prefGeoUpdated) ?? '');
    geoUpdatedAt = updated == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(updated);
  }

  RoutingSource get source => RoutingSource.of(selectedSubscription());

  RoutingMode get currentMode {
    final src = source;
    return src.modes.where((m) => m.id == settings.modeId).firstOrNull ??
        src.modes.firstWhere((m) => m.id == src.defaultId);
  }

  ServiceState serviceState(Service s) =>
      settings.services[s.id] ??
      source.serviceDefaults[s.id] ??
      ServiceState.auto;

  BuiltRouting buildCurrentRouting() => buildRouting(
    profile: currentMode.profile,
    modeName: currentMode.name(isRu()),
    user: settings,
    serviceDefaults: source.serviceDefaults,
    geo: geo,
  );

  Future<void> setMode(String id) => _change(() => settings.modeId = id);

  Future<void> setCountry(bool on) => _change(() => settings.country = on);

  Future<void> setAds(bool on) => _change(() => settings.ads = on);

  Future<void> setBypassBittorrent(bool on) =>
      _change(() => settings.bypassBittorrent = on);

  Future<void> setBlockQuic(bool on) => _change(() => settings.blockQuic = on);

  Future<void> setDirectLanIp(bool on) =>
      _change(() => settings.directLanIp = on);

  Future<void> setDirectLanDomains(bool on) =>
      _change(() => settings.directLanDomains = on);

  Future<void> setBypassRuDomains(bool on) =>
      _change(() => settings.bypassRuDomains = on);

  Future<void> setBypassRuIp(bool on) =>
      _change(() => settings.bypassRuIp = on);

  Future<void> setService(Service s, ServiceState state) => _change(() {
    if (state == (source.serviceDefaults[s.id] ?? ServiceState.auto)) {
      settings.services.remove(s.id);
    } else {
      settings.services[s.id] = state;
    }
  });

  /// Adds a site to "Always via VPN" ([proxy]) or "Always direct". Throws [FormatException].
  Future<void> addSite(String input, {required bool proxy}) {
    final entry = normalizeSite(input);
    final target = proxy ? settings.proxySites : settings.directSites;
    final other = proxy ? settings.directSites : settings.proxySites;
    if (target.contains(entry)) {
      throw FormatException(tr.siteAlreadyListed);
    }
    return _change(() {
      other.remove(entry);
      target.add(entry);
    });
  }

  Future<void> removeSite(String entry) => _change(() {
    settings.proxySites.remove(entry);
    settings.directSites.remove(entry);
  });

  Future<void> resetRouting() => _change(() {
    settings.services.clear();
    settings.proxySites.clear();
    settings.directSites.clear();
    settings.modeId = null;
  });

  Future<(String, String)> explain(String input) =>
      explainRoute(buildCurrentRouting(), geo, normalizeSite(input));

  Future<void> _change(void Function() change) async {
    change();
    await Vpn.setPref(_prefRouting, jsonEncode(settings.toJson()));
    notifyListeners();
    onRoutingChanged();
  }

  Future<void> updateGeoIfDue() async {
    if (geoUpdatedAt != null &&
        DateTime.now().difference(geoUpdatedAt!) < _geoUpdateEvery) {
      return;
    }
    await updateGeo();
  }

  Future<bool> updateGeo() async {
    if (geoUpdating) return false;
    geoUpdating = true;
    notifyListeners();
    final profile = currentMode.profile;
    final ok = await geo.update(
      siteUrl: profile.geositeUrl,
      ipUrl: profile.geoipUrl,
    );
    if (ok) {
      geoUpdatedAt = DateTime.now();
      await Vpn.setPref(
        _prefGeoUpdated,
        '${geoUpdatedAt!.millisecondsSinceEpoch}',
      );
    }
    geoUpdating = false;
    notifyListeners();
    return ok;
  }
}
