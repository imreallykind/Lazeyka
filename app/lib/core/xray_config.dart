/// Full Xray config around one proxy outbound (MVP-TZ 4.3).
library;

import 'dart:io';

import 'routing.dart';

/// How traffic reaches Xray.
enum InboundKind {
  /// Android: the VpnService TUN, fd passed by the service.
  androidTun,

  /// Windows: Xray creates the Wintun adapter, routes and WFP leak filters itself.
  windowsTun,

  /// macOS: Xray creates a utun interface and system routes via privileged core.
  macosTun,

  /// Desktop system proxy (Windows / macOS): HTTP + SOCKS on localhost, no admin rights.
  systemProxy,
}

const _sniffing = {
  'enabled': true,
  'destOverride': ['http', 'tls', 'quic'],
  'routeOnly': true,
};

/// Windows TUN: connect by the sniffed domain, not by the address the app resolved.
/// Browsers there can get an answer past the tunnel (DNS cache, the ISP's resolver
/// answering in parallel) with a stub or ISP-local CDN address that fails through the proxy.
const _sniffingOverride = {
  'enabled': true,
  'destOverride': ['http', 'tls', 'quic'],
  'routeOnly': false,
};

List<Map<String, dynamic>> _inbounds(InboundKind kind) => switch (kind) {
  InboundKind.androidTun => [
    {
      'tag': 'tun',
      'port': 0,
      'protocol': 'tun',
      'settings': {'name': 'tun0', 'mtu': 1500},
      'sniffing': _sniffing,
    },
  ],
  InboundKind.windowsTun => [
    {
      'tag': 'tun',
      'port': 0,
      'protocol': 'tun',
      'settings': {
        'name': 'Lazeyka',
        'mtu': 1500,
        'gateway': ['172.19.0.1/30'],
        // Answered by the dns-out rule on port 53; must lie inside the routed range.
        'dns': ['172.19.0.2'],
        // IPv6 is routed in too: without an IPv6 address on the adapter it goes nowhere instead of leaking.
        'autoSystemRoutingTable': ['0.0.0.0/0', '::/0'],
        'autoSystemWfpBlockLeak': ['dns'],
      },
      'sniffing': _sniffingOverride,
    },
  ],
  InboundKind.macosTun => [
    {
      'tag': 'tun',
      'port': 0,
      'protocol': 'tun',
      'settings': {
        'name': 'utun9',
        'mtu': 1500,
        'gateway': ['172.19.0.1/30'],
        'dns': ['172.19.0.2'],
        'autoSystemRoutingTable': ['0.0.0.0/0', '::/0'],
      },
      'sniffing': _sniffingOverride,
    },
  ],
  InboundKind.systemProxy => [
    {
      'tag': 'socks',
      'listen': '127.0.0.1',
      'port': 10808,
      'protocol': 'socks',
      'settings': {'udp': true},
      'sniffing': _sniffing,
    },
    {
      'tag': 'http',
      'listen': '127.0.0.1',
      'port': 10809,
      'protocol': 'http',
      'sniffing': _sniffing,
    },
  ],
};

/// [serverHosts]: addresses of all our servers. They always go direct, so pings
/// and probes from the UI that enter the tunnel (Windows) are not proxied twice.
///
/// Desktop split tunneling (1.0-TZ WIN-3, macOS TUN), by process name
/// (Windows without ".exe") or executable/bundle path (macOS):
/// [bypassProcesses] always go direct; with [onlyProcesses] the routing rules
/// apply to those programs only and everything else goes direct.
///
/// [alternatives]: "Авто" — the server's other inbounds. Then the proxy rules go
/// to a `leastPing` balancer and Xray's observatory checks every inbound through
/// the tunnel: a stuck one is left without reconnecting. [outbound] is used until
/// the first check is in.
Map<String, dynamic> buildXrayConfig(
  Map<String, dynamic> outbound, {
  required BuiltRouting routing,
  required String geoDir,
  required String logDir,
  InboundKind inbound = InboundKind.androidTun,
  List<String> serverHosts = const [],
  List<String> bypassProcesses = const [],
  List<String> onlyProcesses = const [],
  List<Map<String, dynamic>> alternatives = const [],
}) {
  final balanced = alternatives.isNotEmpty;
  final proxies = [
    for (final (i, o) in [outbound, ...alternatives].indexed)
      _dpiSafe(o)..['tag'] = balanced ? 'proxy-$i' : 'proxy',
  ];
  final ips = [
    for (final h in serverHosts)
      if (InternetAddress.tryParse(h) != null) h,
  ];
  final domains = [
    for (final h in serverHosts)
      if (InternetAddress.tryParse(h) == null) 'full:$h',
  ];
  return {
    // Rotated before each start (Android service / Windows UI).
    'log': {
      'loglevel': 'warning',
      'access': 'none',
      'error': '$logDir/xray.log',
    },
    'env': {'xray.location.asset': geoDir},
    'dns': routing.dns,
    'inbounds': _inbounds(inbound),
    'outbounds': [
      ...proxies,
      {
        'tag': 'direct',
        'protocol': 'freedom',
        // With the domain as destination, resolve it with Xray's DNS, not the system's (the TUN).
        if (inbound == InboundKind.windowsTun || inbound == InboundKind.macosTun)
          'settings': {'domainStrategy': 'UseIPv4'},
      },
      {'tag': 'block', 'protocol': 'blackhole'},
      {'tag': 'dns-out', 'protocol': 'dns'},
    ],
    if (balanced)
      'observatory': {
        'subjectSelector': ['proxy-'],
        'probeURL': 'https://www.gstatic.com/generate_204',
        'probeInterval': '30s',
        'enableConcurrency': true,
      },
    'routing': {
      'domainStrategy': routing.domainStrategy,
      if (balanced)
        'balancers': [
          {
            'tag': 'auto',
            'selector': ['proxy-'],
            'strategy': {'type': 'leastPing'},
            'fallbackTag': 'proxy-0',
          },
        ],
      'rules': [
        for (final rule in _rules(
          routing: routing,
          ips: ips,
          domains: domains,
          bypassProcesses: bypassProcesses,
          onlyProcesses: onlyProcesses,
          tun: inbound != InboundKind.systemProxy,
        ))
          if (balanced && rule['outboundTag'] == 'proxy')
            ({...rule}..remove('outboundTag'))..['balancerTag'] = 'auto'
          else
            rule,
      ],
    },
  };
}

/// Settings that get past Russian DPI, which stalls a burst of new connections
/// to one server for about a minute (connecting a phone is such a burst: every
/// app reconnects at once):
/// - XHTTP: everything through one multiplexed connection (`maxConnections: 1`),
///   preserving rotation params from the link (`hMaxRequestTimes`,
///   `hMaxReusableSecs`, etc.) with safe defaults so one TCP connection isn't
///   held forever. `maxConcurrency` is removed because Xray-core rejects it
///   when combined with `maxConnections`. TCP REALITY with Vision cannot be
///   multiplexed.
/// - WS over TLS: ALPN http/1.1 only. A burst offering "h2,http/1.1" is
///   stalled while http/1.1 alone passes; WS can't run over HTTP/2 anyway.
Map<String, dynamic> _dpiSafe(Map<String, dynamic> outbound) {
  final o = Map<String, dynamic>.from(outbound);
  final ss = o['streamSettings'];
  if (ss is! Map) return o;
  if (ss['network'] == 'xhttp') {
    final x = (ss['xhttpSettings'] as Map?) ?? const {};
    final extra = (x['extra'] as Map?) ?? const {};
    final xmux = extra['xmux'] is Map
        ? Map<String, dynamic>.from(extra['xmux'] as Map)
        : <String, dynamic>{};
    // Xray-core rejects configs that specify both maxConnections and maxConcurrency.
    xmux.remove('maxConcurrency');
    xmux['maxConnections'] = 1;
    if (xmux['hMaxRequestTimes'] == null || xmux['hMaxRequestTimes'] == '') {
      xmux['hMaxRequestTimes'] = '600-900';
    }
    if (xmux['hMaxReusableSecs'] == null || xmux['hMaxReusableSecs'] == '') {
      xmux['hMaxReusableSecs'] = '1800-3000';
    }
    o['streamSettings'] = {
      ...ss,
      'xhttpSettings': {
        ...x,
        'extra': {...extra, 'xmux': xmux},
      },
    };
  } else if (ss['network'] == 'ws' && ss['security'] == 'tls') {
    final tls = (ss['tlsSettings'] as Map?) ?? const {};
    o['streamSettings'] = {
      ...ss,
      'tlsSettings': {
        ...tls,
        'alpn': ['http/1.1'],
      },
    };
  }
  return o;
}

/// The TUN subnets (Android service and Windows config above). Only DNS on
/// port 53 is answered there.
const _tunSubnets = ['172.19.0.0/30', 'fdfe:dcba:9876::/126'];

List<Map<String, dynamic>> _rules({
  required bool tun,
  required BuiltRouting routing,
  required List<String> ips,
  required List<String> domains,
  required List<String> bypassProcesses,
  required List<String> onlyProcesses,
}) => [
  // Android's Private DNS ("automatic", the default) probes DNS-over-TLS on the
  // TUN's DNS address. Sent "direct", it came back into the TUN: a loop of tens
  // of thousands of sockets that left no file descriptors for the proxy.
  if (tun)
    {
      'type': 'field',
      'inboundTag': ['tun'],
      'ip': _tunSubnets,
      'port': '0-52,54-65535',
      'outboundTag': 'block',
    },
  if (ips.isNotEmpty) {'type': 'field', 'ip': ips, 'outboundTag': 'direct'},
  if (domains.isNotEmpty)
    {'type': 'field', 'domain': domains, 'outboundTag': 'direct'},
  if (bypassProcesses.isNotEmpty)
    {'type': 'field', 'process': bypassProcesses, 'outboundTag': 'direct'},
  if (onlyProcesses.isEmpty)
    ...routing.rules
  else ...[
    // DNS rules (by inbound) stay for everyone; the rest only for the chosen programs.
    for (final rule in routing.rules)
      rule.containsKey('inboundTag')
          ? rule
          : {...rule, 'process': onlyProcesses},
    {'type': 'field', 'network': 'tcp,udp', 'outboundTag': 'direct'},
  ],
];
