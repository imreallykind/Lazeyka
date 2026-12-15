import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../l10n/l10n.dart';
import 'geo.dart';
import 'models.dart';

/// Happ routing profile (header `Routing: happ://routing/onadd/<base64 JSON>`), MVP-TZ RT-2.
class RoutingProfile {
  const RoutingProfile({
    required this.name,
    this.globalProxy = false,
    this.directSites = const [],
    this.directIp = const [],
    this.proxySites = const [],
    this.proxyIp = const [],
    this.blockSites = const [],
    this.blockIp = const [],
    this.routeOrder = 'block-proxy-direct',
    this.remoteDnsType = 'DoH',
    this.remoteDnsIp = '1.1.1.1',
    this.remoteDnsDomain = '',
    this.domesticDnsType = 'DoU',
    this.domesticDnsIp = '77.88.8.8',
    this.domainStrategy = 'AsIs',
    this.geoipUrl,
    this.geositeUrl,
  });

  final String name;
  final bool globalProxy;
  final List<String> directSites,
      directIp,
      proxySites,
      proxyIp,
      blockSites,
      blockIp;
  final String routeOrder;
  final String remoteDnsType, remoteDnsIp, remoteDnsDomain;
  final String domesticDnsType, domesticDnsIp;
  final String domainStrategy;
  final String? geoipUrl, geositeUrl;

  static RoutingProfile fromJson(Map<String, dynamic> j) {
    List<String> list(String k) => [
      for (final v in j[k] as List? ?? const []) '$v',
    ];
    bool flag(String k) => j[k] == true || j[k] == 'true';
    String str(String k, String fallback) =>
        (j[k] as String?)?.isNotEmpty == true ? j[k] as String : fallback;
    return RoutingProfile(
      name: str('Name', tr.modeFromSubscription),
      globalProxy: flag('GlobalProxy'),
      directSites: list('DirectSites'),
      directIp: list('DirectIp'),
      proxySites: list('ProxySites'),
      proxyIp: list('ProxyIp'),
      blockSites: list('BlockSites'),
      blockIp: list('BlockIp'),
      routeOrder: str('RouteOrder', 'block-proxy-direct'),
      remoteDnsType: str('RemoteDNSType', 'DoH'),
      remoteDnsIp: str('RemoteDNSIP', '1.1.1.1'),
      remoteDnsDomain: str('RemoteDNSDomain', ''),
      domesticDnsType: str('DomesticDNSType', 'DoU'),
      domesticDnsIp: str('DomesticDNSIP', '77.88.8.8'),
      domainStrategy: str('DomainStrategy', 'AsIs'),
      geoipUrl: j['Geoipurl'] as String?,
      geositeUrl: j['Geositeurl'] as String?,
    );
  }

  /// `happ://routing/onadd/<b64>`, `happ://routing/add/<b64>`, bare base64 or JSON.
  static RoutingProfile? parseHeader(String? header) {
    if (header == null || header.trim().isEmpty) return null;
    var s = header.trim();
    final slash = s.lastIndexOf('/');
    if (s.startsWith('happ://') && slash >= 0) s = s.substring(slash + 1);
    try {
      final text = s.startsWith('{')
          ? s
          : utf8.decode(base64.decode(base64.normalize(s)));
      return fromJson(jsonDecode(text) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }
}

class RoutingMode {
  const RoutingMode(this.id, this.nameRu, this.nameEn, this.profile);

  final String id;
  final String nameRu, nameEn;
  final RoutingProfile profile;

  String name(bool ru) => ru ? nameRu : nameEn;
}

/// Modes and service defaults offered by one subscription (RT-1).
class RoutingSource {
  const RoutingSource(
    this.modes,
    this.defaultId,
    this.serviceDefaults,
    this.fromSubscription,
  );

  final List<RoutingMode> modes;
  final String defaultId;
  final Map<String, ServiceState> serviceDefaults;
  final bool fromSubscription;

  /// `Lazeyka-Routing` (ours) wins over `Routing` (Happ); without both, the built-in modes.
  static RoutingSource of(Subscription? sub) {
    final own = _parseLazeyka(sub?.lazeykaRouting);
    if (own != null) return own;
    final happ = RoutingProfile.parseHeader(sub?.routing);
    if (happ != null) {
      // Happ sends a single profile; keep the built-in modes next to it so the user still has a choice.
      return RoutingSource(
        [
          RoutingMode('subscription', happ.name, happ.name, happ),
          ...builtinModes,
        ],
        'subscription',
        const {},
        true,
      );
    }
    return RoutingSource(builtinModes, 'blocked', const {}, false);
  }

  @visibleForTesting
  static RoutingSource parseForTest(String? lazeyka, String? happ) =>
      _parseLazeyka(lazeyka) ??
      RoutingSource(builtinModes, 'blocked', const {}, false);

  static RoutingSource? _parseLazeyka(String? header) {
    if (header == null || header.trim().isEmpty) return null;
    try {
      final s = header.trim();
      final text = s.startsWith('{')
          ? s
          : utf8.decode(base64.decode(base64.normalize(s)));
      final j = jsonDecode(text) as Map<String, dynamic>;
      final modes = <RoutingMode>[];
      for (final m in j['modes'] as List? ?? const []) {
        final mode = (m as Map).cast<String, dynamic>();
        final name = mode['name'];
        final ru = name is Map
            ? '${name['ru'] ?? name['en'] ?? mode['id']}'
            : '${name ?? mode['id']}';
        final en = name is Map
            ? '${name['en'] ?? name['ru'] ?? mode['id']}'
            : ru;
        modes.add(
          RoutingMode(
            '${mode['id']}',
            ru,
            en,
            RoutingProfile.fromJson((mode['profile'] as Map).cast()),
          ),
        );
      }
      if (modes.isEmpty) return null;
      final services = <String, ServiceState>{};
      (j['services'] as Map? ?? const {}).forEach((k, v) {
        final state = ServiceState.parse('$v');
        if (state != null) services['$k'] = state;
      });
      final def = '${j['default'] ?? modes.first.id}';
      return RoutingSource(
        modes,
        modes.any((m) => m.id == def) ? def : modes.first.id,
        services,
        true,
      );
    } catch (_) {
      return null;
    }
  }
}

const _blockedOnlyProxySites = [
  'geosite:ru-blocked',
  // Services that block Russia themselves.
  'geosite:openai',
  'geosite:anthropic',
  'geosite:google-gemini',
];

const builtinModes = [
  RoutingMode(
    'blocked',
    'Только заблокированное',
    'Blocked only',
    RoutingProfile(
      name: 'Только заблокированное',
      proxySites: _blockedOnlyProxySites,
      // Telegram apps connect by bare IP, without a domain to sniff.
      proxyIp: [
        'geoip:ru-blocked',
        'geoip:ru-blocked-community',
        'geoip:telegram',
      ],
      directIp: ['geoip:private'],
    ),
  ),
  RoutingMode(
    'non-ru',
    'Всё, кроме российского',
    'All except Russia',
    RoutingProfile(
      name: 'Всё, кроме российского',
      globalProxy: true,
      directSites: ['geosite:category-ru', 'geosite:ru-available-only-inside'],
      directIp: ['geoip:private', 'geoip:ru'],
      routeOrder: 'block-direct-proxy',
    ),
  ),
  RoutingMode(
    'all',
    'Всё через VPN',
    'Everything via VPN',
    RoutingProfile(
      name: 'Всё через VPN',
      globalProxy: true,
      directIp: ['geoip:private'],
      routeOrder: 'block-direct-proxy',
    ),
  ),
  RoutingMode(
    'whitelist',
    'Только выбранное',
    'Selected only',
    RoutingProfile(
      name: 'Только выбранное',
      globalProxy: false,
      proxySites: [],
      proxyIp: [],
      directIp: ['geoip:private'],
      routeOrder: 'block-proxy-direct',
    ),
  ),
];

// ---- services (RT-4) ----

enum ServiceState {
  auto,
  proxy,
  direct;

  static ServiceState? parse(String s) => switch (s) {
    'proxy' || 'vpn' => ServiceState.proxy,
    'direct' => ServiceState.direct,
    'auto' => ServiceState.auto,
    _ => null,
  };
}

class Service {
  const Service(this.id, this._name, this.sites, [this.ips = const []]);

  final String id;
  final String _name;
  final List<String> sites, ips;

  String get name => switch (id) {
    'gosuslugi' => tr.serviceGosuslugi,
    'banks' => tr.serviceBanks,
    'yandex' => tr.serviceYandex,
    _ => _name,
  };
}

const services = [
  Service('youtube', 'YouTube', ['geosite:youtube']),
  Service('google', 'Google', ['geosite:google']),
  Service('telegram', 'Telegram', ['geosite:telegram'], ['geoip:telegram']),
  Service('discord', 'Discord', ['geosite:discord']),
  Service('instagram', 'Instagram', ['geosite:instagram']),
  Service(
    'meta',
    'Facebook / Meta',
    ['geosite:facebook', 'geosite:meta'],
    ['geoip:facebook'],
  ),
  Service('whatsapp', 'WhatsApp', ['geosite:whatsapp']),
  Service('twitter', 'X (Twitter)', ['geosite:twitter'], ['geoip:twitter']),
  Service('tiktok', 'TikTok', ['geosite:tiktok']),
  Service('openai', 'ChatGPT', ['geosite:openai']),
  Service('anthropic', 'Claude', ['geosite:anthropic']),
  Service('gemini', 'Gemini', ['geosite:google-gemini']),
  Service('spotify', 'Spotify', ['geosite:spotify']),
  Service('netflix', 'Netflix', ['geosite:netflix'], ['geoip:netflix']),
  Service('linkedin', 'LinkedIn', ['geosite:linkedin']),
  Service('github', 'GitHub', ['geosite:github']),
  Service('gosuslugi', 'Госуслуги', ['geosite:category-gov-ru']),
  Service('banks', 'Банки РФ', ['geosite:category-bank-ru']),
  Service('yandex', 'Яндекс', ['geosite:yandex']),
  Service('vk', 'VK', ['geosite:vk']),
  Service('mailru', 'Mail.ru', ['geosite:mailru']),
];

// ---- user settings (RT-5, RT-7, RT-8) ----

/// Kept locally by key (mode id, service id, site), so subscription updates never touch it.
class RoutingSettings {
  RoutingSettings({
    this.modeId,
    this.country = true,
    this.ads = true,
    this.bypassBittorrent = true,
    this.blockQuic = true,
    this.directLan = true,
    Map<String, ServiceState>? services,
    List<String>? proxySites,
    List<String>? directSites,
  }) : services = services ?? {},
       proxySites = proxySites ?? [],
       directSites = directSites ?? [];

  String? modeId;

  /// "Правила для страны: Россия".
  bool country;
  bool ads;

  /// Quick routing toggles.
  bool bypassBittorrent;
  bool blockQuic;
  bool directLan;

  final Map<String, ServiceState> services;
  final List<String> proxySites, directSites;

  int get customCount =>
      services.length +
      proxySites.length +
      directSites.length +
      (ads ? 0 : 1) +
      (bypassBittorrent ? 0 : 1) +
      (blockQuic ? 0 : 1) +
      (directLan ? 0 : 1);

  Map<String, dynamic> toJson() => {
    'mode': modeId,
    'country': country,
    'ads': ads,
    'bypassBittorrent': bypassBittorrent,
    'blockQuic': blockQuic,
    'directLan': directLan,
    'services': {for (final e in services.entries) e.key: e.value.name},
    'proxy': proxySites,
    'direct': directSites,
  };

  static RoutingSettings fromJson(Map<String, dynamic> j) => RoutingSettings(
    modeId: j['mode'] as String?,
    country: j['country'] as bool? ?? true,
    ads: j['ads'] as bool? ?? true,
    bypassBittorrent: j['bypassBittorrent'] as bool? ?? true,
    blockQuic: j['blockQuic'] as bool? ?? true,
    directLan:
        j['directLan'] as bool? ?? j['directLanIp'] as bool? ?? true,
    services: {
      for (final e in (j['services'] as Map? ?? const {}).entries)
        '${e.key}': ?ServiceState.parse('${e.value}'),
    },
    proxySites: [for (final s in j['proxy'] as List? ?? const []) '$s'],
    directSites: [for (final s in j['direct'] as List? ?? const []) '$s'],
  );
}

/// Turns user input (domain, full URL, IP or CIDR) into a stored site entry (RT-5).
/// Throws [FormatException] with a human message.
String normalizeSite(String input) {
  var s = input.trim().toLowerCase();
  if (s.isEmpty) throw FormatException(tr.siteEmpty);
  if (s.contains('://')) {
    final host = Uri.tryParse(s)?.host ?? '';
    if (host.isEmpty) {
      throw FormatException(tr.siteNoHost);
    }
    s = host;
  }
  final cidr = RegExp(r'^(.+)/(\d{1,3})$').firstMatch(s);
  if (cidr != null && InternetAddress.tryParse(cidr.group(1)!) != null) {
    final bits = int.parse(cidr.group(2)!);
    final max =
        InternetAddress.tryParse(cidr.group(1)!)!.type ==
            InternetAddressType.IPv4
        ? 32
        : 128;
    if (bits > max) throw FormatException(tr.siteBadMask);
    return s;
  }
  s = s.split('/').first.split('?').first.split(':').first;
  if (InternetAddress.tryParse(s) != null) return s;
  if (s.startsWith('www.')) s = s.substring(4);
  if (!RegExp(r'^[a-z0-9-]+(\.[a-z0-9-]+)+$').hasMatch(s)) {
    throw FormatException(tr.siteInvalid);
  }
  return s;
}

bool _isIpEntry(String entry) =>
    InternetAddress.tryParse(entry.split('/').first) != null;

// ---- Xray routing (RT-6) ----

class BuiltRouting {
  BuiltRouting(this.rules, this.descriptions, this.dns, this.domainStrategy);

  final List<Map<String, dynamic>> rules;

  /// Human description per rule, same order (for "Куда пойдёт сайт").
  final List<String> descriptions;
  final Map<String, dynamic> dns;
  final String domainStrategy;
}

const _privateCidrs = [
  '10.0.0.0/8',
  '100.64.0.0/10',
  '127.0.0.0/8',
  '169.254.0.0/16',
  '172.16.0.0/12',
  '192.168.0.0/16',
  'fc00::/7',
  'fe80::/10',
];

/// [modeName] labels the mode's rules in [BuiltRouting.descriptions] (default: the profile name).
BuiltRouting buildRouting({
  required RoutingProfile profile,
  String? modeId,
  String? modeName,
  required RoutingSettings user,
  required Map<String, ServiceState> serviceDefaults,
  required Geo geo,
}) {
  final rules = <Map<String, dynamic>>[];
  final descriptions = <String>[];

  bool known(String entry) {
    if (entry.startsWith('geosite:')) {
      return geo.siteCategories.contains(entry.substring(8).split('@').first);
    }
    if (entry.startsWith('geoip:')) {
      return geo.ipCategories.contains(
        entry.substring(6).replaceFirst('!', ''),
      );
    }
    return true;
  }

  void add(
    List<String> sites,
    List<String> ips,
    String outbound,
    String description,
  ) {
    final s = sites.where(known).toList();
    final i = ips.where(known).toList();
    if (s.isNotEmpty) {
      rules.add({'type': 'field', 'domain': s, 'outboundTag': outbound});
      descriptions.add(description);
    }
    if (i.isNotEmpty) {
      rules.add({'type': 'field', 'ip': i, 'outboundTag': outbound});
      descriptions.add(description);
    }
  }

  // System DNS points at the TUN; answer it with Xray's DNS.
  rules.add({
    'type': 'field',
    'inboundTag': ['tun'],
    'port': '53',
    'outboundTag': 'dns-out',
  });
  descriptions.add('DNS');
  // Xray's own DNS queries: the remote resolver through the proxy, the domestic one directly.
  rules.add({
    'type': 'field',
    'inboundTag': ['dns-query'],
    'ip': [profile.remoteDnsIp],
    'outboundTag': 'proxy',
  });
  descriptions.add('DNS');
  rules.add({
    'type': 'field',
    'inboundTag': ['dns-query'],
    'outboundTag': 'direct',
  });
  descriptions.add('DNS');

  // 1. Local networks & quick built-in rules (V2Box-style toggles).
  if (user.bypassBittorrent) {
    rules.add({
      'type': 'field',
      'protocol': ['bittorrent'],
      'outboundTag': 'direct',
    });
    descriptions.add(tr.ruleDirect('BitTorrent'));
  }
  if (user.blockQuic) {
    rules.add({
      'type': 'field',
      'network': 'udp',
      'port': '443',
      'outboundTag': 'block',
    });
    descriptions.add(tr.ruleBlock('UDP 443 (QUIC)'));
  }
  if (user.directLan) {
    add(
      const ['geosite:private'],
      [..._privateCidrs, 'geoip:private'],
      'direct',
      tr.ruleDirect(tr.ruleLocal),
    );
  }

  // 2. My sites.
  List<String> domains(List<String> l) => [
    for (final e in l)
      if (!_isIpEntry(e)) 'domain:$e',
  ];
  List<String> addrs(List<String> l) => [
    for (final e in l)
      if (_isIpEntry(e)) e,
  ];
  add(
    domains(user.directSites),
    addrs(user.directSites),
    'direct',
    tr.ruleDirect(tr.mySites),
  );
  add(
    domains(user.proxySites),
    addrs(user.proxySites),
    'proxy',
    tr.ruleVpn(tr.mySites),
  );

  // 3. Services not on "Авто".
  ServiceState effectiveServiceState(Service service) =>
      user.services[service.id] ??
      serviceDefaults[service.id] ??
      ServiceState.auto;

  for (final service in services) {
    final state = effectiveServiceState(service);
    if (state == ServiceState.auto) continue;
    final out = state == ServiceState.proxy ? 'proxy' : 'direct';
    add(
      service.sites,
      service.ips,
      out,
      out == 'proxy' ? tr.ruleVpn(service.name) : tr.ruleDirect(service.name),
    );
  }

  // 4. Ads (before mode rules, so a broad proxy/direct category cannot swallow ad domains).
  if (user.ads) {
    add(
      const ['geosite:category-ads'],
      const [],
      'block',
      tr.ruleBlock(tr.ruleAds),
    );
  }

  // 5. Mode (subscription profile), in its RouteOrder.
  final mode = tr.ruleMode(modeName ?? profile.name);
  for (final group in profile.routeOrder.split('-')) {
    switch (group) {
      case 'block':
        add(profile.blockSites, profile.blockIp, 'block', tr.ruleBlock(mode));
      case 'proxy':
        add(profile.proxySites, profile.proxyIp, 'proxy', tr.ruleVpn(mode));
      case 'direct':
        add(
          profile.directSites,
          profile.directIp,
          'direct',
          tr.ruleDirect(mode),
        );
    }
  }

  // 6. Country rules (skipped in pure "Everything via VPN" and "Selected only" modes).
  final isPureAllVpn =
      modeId == 'all' ||
      (profile.globalProxy &&
          profile.directSites.isEmpty &&
          profile.proxySites.isEmpty);
  final isWhitelist = modeId == 'whitelist';
  final countryActive = user.country && !isPureAllVpn && !isWhitelist;
  if (countryActive) {
    add(
      const ['geosite:ru-available-only-inside'],
      const [],
      'direct',
      tr.ruleDirect(tr.ruleRuInsideOnly),
    );
    add(
      const ['geosite:ru-blocked'],
      const ['geoip:ru-blocked', 'geoip:ru-blocked-community'],
      'proxy',
      tr.ruleVpn(tr.ruleRuBlocked),
    );
  }

  // 7. Everything else.
  final finalOut = profile.globalProxy ? 'proxy' : 'direct';
  rules.add({'type': 'field', 'network': 'tcp,udp', 'outboundTag': finalOut});
  descriptions.add(
    finalOut == 'proxy' ? tr.ruleVpn(tr.ruleRest) : tr.ruleDirect(tr.ruleRest),
  );

  String dnsAddress(String type, String ip, String domain) => switch (type) {
    'DoU' => ip,
    // Xray has no DoT; DoH to the same resolver instead.
    _ => 'https://${domain.isNotEmpty ? domain : ip}/dns-query',
  };
  final remoteAddr = dnsAddress(
    profile.remoteDnsType,
    profile.remoteDnsIp,
    profile.remoteDnsDomain,
  );
  final domesticAddr = dnsAddress(
    profile.domesticDnsType,
    profile.domesticDnsIp,
    '',
  );
  final Map<String, dynamic> dns;
  if (profile.globalProxy) {
    final domesticDomains = [
      ...domains(user.directSites),
      ...['geosite:category-ru', 'geosite:ru-available-only-inside'].where(known),
    ];
    dns = {
      'tag': 'dns-query',
      'queryStrategy': 'UseIPv4',
      'servers': [
        remoteAddr,
        {
          'address': domesticAddr,
          'domains': domesticDomains,
          'skipFallback': true,
        },
      ],
    };
  } else {
    // Direct-by-default modes (`blocked`, `whitelist`): resolve via domesticDns
    // by default so background OS queries never touch the VPN tunnel, and only
    // send proxied domains to remoteDns (without falling back to domesticDns).
    final directOverrideDomains = {
      ...domains(user.directSites),
      for (final service in services)
        if (effectiveServiceState(service) == ServiceState.direct)
          ...service.sites.where(known),
    }.toList();
    final proxyDomains = {
      ...domains(user.proxySites),
      for (final service in services)
        if (effectiveServiceState(service) == ServiceState.proxy)
          ...service.sites.where(known),
      ...profile.proxySites.where(known),
      if (countryActive && known('geosite:ru-blocked')) 'geosite:ru-blocked',
    }.toList();
    dns = {
      'tag': 'dns-query',
      'queryStrategy': 'UseIPv4',
      'servers': [
        if (proxyDomains.isNotEmpty && directOverrideDomains.isNotEmpty)
          {
            'address': domesticAddr,
            'domains': directOverrideDomains,
            'skipFallback': true,
            'finalQuery': true,
          },
        if (proxyDomains.isNotEmpty)
          {
            'address': remoteAddr,
            'domains': proxyDomains,
            'skipFallback': true,
            'finalQuery': true,
          },
        domesticAddr,
      ],
    };
  }

  return BuiltRouting(rules, descriptions, dns, profile.domainStrategy);
}

bool _ipMatchesEntry(InternetAddress addr, String entry) {
  if (entry.startsWith('geoip:')) return false;
  final parts = entry.split('/');
  final target = InternetAddress.tryParse(parts.first);
  if (target == null || target.type != addr.type) return false;
  if (parts.length == 1) return addr == target;
  final bits = int.tryParse(parts[1]);
  if (bits == null) return false;
  final a = addr.rawAddress, b = target.rawAddress;
  final fullBytes = bits ~/ 8;
  for (var i = 0; i < fullBytes; i++) {
    if (a[i] != b[i]) return false;
  }
  final rem = bits % 8;
  if (rem > 0) {
    final mask = (0xFF << (8 - rem)) & 0xFF;
    if ((a[fullBytes] & mask) != (b[fullBytes] & mask)) return false;
  }
  return true;
}

/// "Куда пойдёт сайт" (RT-9): first matching domain or explicit IP/CIDR rule for [host].
Future<(String outbound, String rule)> explainRoute(
  BuiltRouting routing,
  Geo geo,
  String host,
) async {
  host = host.toLowerCase();
  final parsedIp = InternetAddress.tryParse(host.split('/').first);
  Future<bool> matches(String entry) async {
    if (entry.startsWith('domain:')) {
      final d = entry.substring(7);
      return host == d || host.endsWith('.$d');
    }
    if (entry.startsWith('full:')) return host == entry.substring(5);
    if (entry.startsWith('keyword:')) return host.contains(entry.substring(8));
    if (entry.startsWith('regexp:')) {
      return RegExp(entry.substring(7)).hasMatch(host);
    }
    if (entry.startsWith('geosite:')) {
      for (final (type, value) in await geo.domainsOf(
        entry.substring(8).split('@').first,
      )) {
        final hit = switch (type) {
          1 => RegExp(value).hasMatch(host),
          2 => host == value || host.endsWith('.$value'),
          3 => host == value,
          _ => host.contains(value),
        };
        if (hit) return true;
      }
      return false;
    }
    return host.contains(entry);
  }

  for (var i = 0; i < routing.rules.length; i++) {
    final rule = routing.rules[i];
    if (rule['inboundTag'] != null) continue;
    // Skip protocol-only (e.g. bittorrent) and port-only (e.g. udp:443) rules when explaining a domain/IP.
    if (rule['protocol'] != null || rule['port'] != null) continue;
    final out = rule['outboundTag'] as String;
    if (rule['network'] != null) return (out, routing.descriptions[i]);
    if (parsedIp != null) {
      final ipList = rule['ip'] as List?;
      if (ipList != null) {
        for (final entry in ipList) {
          if (_ipMatchesEntry(parsedIp, '$entry')) {
            return (out, routing.descriptions[i]);
          }
        }
      }
      continue;
    }
    final list = rule['domain'] as List?;
    if (list == null) continue;
    for (final entry in list) {
      if (await matches('$entry')) return (out, routing.descriptions[i]);
    }
  }
  return ('direct', tr.ruleRest);
}
