import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lazeyka/core/routing.dart';
import 'package:lazeyka/core/xray_config.dart';

void main() {
  final routing = BuiltRouting(
    [
      {
        'type': 'field',
        'inboundTag': ['tun'],
        'port': '53',
        'outboundTag': 'dns-out',
      },
      {
        'type': 'field',
        'domain': ['geosite:ru-blocked'],
        'outboundTag': 'proxy',
      },
      {'type': 'field', 'network': 'tcp,udp', 'outboundTag': 'direct'},
    ],
    const [],
    const {},
    'AsIs',
  );

  List<Map<String, dynamic>> rules(Map<String, dynamic> c) =>
      ((c['routing'] as Map)['rules'] as List).cast();

  Map<String, dynamic> build({
    List<String> bypass = const [],
    List<String> only = const [],
    List<Map<String, dynamic>> alternatives = const [],
  }) => buildXrayConfig(
    {'protocol': 'vless'},
    routing: routing,
    geoDir: '/g',
    logDir: '/l',
    inbound: InboundKind.windowsTun,
    bypassProcesses: bypass,
    onlyProcesses: only,
    alternatives: alternatives,
  );

  test('no split: rules as built, after the TUN loop guard', () {
    expect(rules(build()).length, 4);
  });

  // Android's Private DNS ("automatic") probes DNS-over-TLS on the TUN's DNS
  // address. Sent "direct", it came back into the TUN: a loop of tens of
  // thousands of sockets that left the core no file descriptors for the proxy.
  test('tun: the TUN own addresses are blocked except DNS on port 53', () {
    for (final kind in [
      InboundKind.androidTun,
      InboundKind.windowsTun,
      InboundKind.macosTun,
    ]) {
      final c = buildXrayConfig(
        {'protocol': 'vless'},
        routing: routing,
        geoDir: '/g',
        logDir: '/l',
        inbound: kind,
      );
      expect(rules(c).first, {
        'type': 'field',
        'inboundTag': ['tun'],
        'ip': ['172.19.0.0/30', 'fdfe:dcba:9876::/126'],
        'port': '0-52,54-65535',
        'outboundTag': 'block',
      });
    }
    final proxy = buildXrayConfig(
      {'protocol': 'vless'},
      routing: routing,
      geoDir: '/g',
      logDir: '/l',
      inbound: InboundKind.systemProxy,
    );
    expect(rules(proxy).length, 3);
  });

  test('bypass: chosen programs go direct first', () {
    final r = rules(build(bypass: ['chrome']));
    expect(r[1], {
      'type': 'field',
      'process': ['chrome'],
      'outboundTag': 'direct',
    });
    expect(r.length, 5);
  });

  test('only: rules limited to chosen programs, the rest direct', () {
    final r = rules(build(only: ['telegram']));
    expect(r[1]['process'], isNull, reason: 'DNS stays for everyone');
    expect(r[2]['process'], ['telegram']);
    expect(r[3]['process'], ['telegram']);
    expect(r.last, {
      'type': 'field',
      'network': 'tcp,udp',
      'outboundTag': 'direct',
    });
  });

  test('macosTun: supports bundle folder paths in onlyProcesses and bypassProcesses', () {
    final bundle = '/Applications/Google Chrome.app/';
    final c = buildXrayConfig(
      {'protocol': 'vless'},
      routing: routing,
      geoDir: '/g',
      logDir: '/l',
      inbound: InboundKind.macosTun,
      onlyProcesses: [bundle],
    );
    final r = rules(c);
    expect(r[1]['process'], isNull, reason: 'DNS stays for everyone');
    expect(r[2]['process'], [bundle]);
    expect(r.last, {
      'type': 'field',
      'network': 'tcp,udp',
      'outboundTag': 'direct',
    });
  });

  // Russian DPI stalls a burst of new REALITY connections to one server, and
  // connecting a phone is such a burst. XHTTP carries it all in one connection,
  // while keeping rotation limits so a single TCP connection isn't held forever.
  test('xhttp: one multiplexed connection with default rotation, other settings kept', () {
    final xhttp = {
      'protocol': 'vless',
      'streamSettings': {
        'network': 'xhttp',
        'xhttpSettings': {
          'path': '/',
          'extra': {'xPaddingBytes': '100-1000'},
        },
      },
    };
    final c = buildXrayConfig(
      xhttp,
      routing: routing,
      geoDir: '/g',
      logDir: '/l',
    );
    final x =
        (((c['outbounds'] as List).first as Map)['streamSettings']
                as Map)['xhttpSettings']
            as Map;
    expect(x['path'], '/');
    expect(x['extra'], {
      'xPaddingBytes': '100-1000',
      'xmux': {
        'maxConnections': 1,
        'hMaxRequestTimes': '600-900',
        'hMaxReusableSecs': '1800-3000',
      },
    });
    // The parsed outbound itself stays as it was (it is cached per inbound).
    expect(
      ((xhttp['streamSettings'] as Map)['xhttpSettings'] as Map)['extra'],
      {'xPaddingBytes': '100-1000'},
    );
    final raw = buildXrayConfig(
      {
        'protocol': 'vless',
        'streamSettings': {'network': 'raw'},
      },
      routing: routing,
      geoDir: '/g',
      logDir: '/l',
    );
    expect(((raw['outbounds'] as List).first as Map)['streamSettings'], {
      'network': 'raw',
    });
  });

  test('xhttp: merges existing xmux settings and strips incompatible maxConcurrency', () {
    final xhttp = {
      'protocol': 'vless',
      'streamSettings': {
        'network': 'xhttp',
        'xhttpSettings': {
          'path': '/x',
          'extra': {
            'xPaddingBytes': '100-500',
            'xmux': {
              'maxConnections': '1-4',
              'maxConcurrency': '16-32',
              'hMaxRequestTimes': '200-400',
              'hMaxReusableSecs': '900-1200',
              'cMaxReuseTimes': '10-20',
              'hKeepAlivePeriod': 30,
            },
          },
        },
      },
    };
    final c = buildXrayConfig(
      xhttp,
      routing: routing,
      geoDir: '/g',
      logDir: '/l',
    );
    final xmux =
        ((((c['outbounds'] as List).first as Map)['streamSettings']
                    as Map)['xhttpSettings']
                as Map)['extra']['xmux']
            as Map;
    expect(xmux, {
      'maxConnections': 1,
      'hMaxRequestTimes': '200-400',
      'hMaxReusableSecs': '900-1200',
      'cMaxReuseTimes': '10-20',
      'hKeepAlivePeriod': 30,
    });
    expect(xmux.containsKey('maxConcurrency'), isFalse);
    // Original outbound xmux is not mutated.
    final origXmux =
        (((xhttp['streamSettings'] as Map)['xhttpSettings'] as Map)['extra']
                as Map)['xmux']
            as Map;
    expect(origXmux['maxConcurrency'], '16-32');
    expect(origXmux['maxConnections'], '1-4');
  });

  // A burst of WS connections offering "h2,http/1.1" in the ClientHello is
  // stalled by Russian DPI; with http/1.1 alone it passes (and WS can't run
  // over HTTP/2 anyway).
  test('ws over tls: ALPN is http/1.1 only, other TLS settings kept', () {
    final ws = {
      'protocol': 'vless',
      'streamSettings': {
        'network': 'ws',
        'security': 'tls',
        'tlsSettings': {
          'serverName': 'example.org',
          'alpn': ['h2', 'http/1.1'],
        },
      },
    };
    final c = buildXrayConfig(ws, routing: routing, geoDir: '/g', logDir: '/l');
    final tls =
        (((c['outbounds'] as List).first as Map)['streamSettings']
                as Map)['tlsSettings']
            as Map;
    expect(tls, {
      'serverName': 'example.org',
      'alpn': ['http/1.1'],
    });
    expect(((ws['streamSettings'] as Map)['tlsSettings'] as Map)['alpn'], [
      'h2',
      'http/1.1',
    ]);
  });

  test('auto: proxy rules go to the leastPing balancer', () {
    final c = build(
      alternatives: [
        {'protocol': 'hysteria'},
        {'protocol': 'vless'},
      ],
    );
    final tags = [for (final o in c['outbounds'] as List) (o as Map)['tag']];
    expect(tags.take(3), ['proxy-0', 'proxy-1', 'proxy-2']);
    final balancer = ((c['routing'] as Map)['balancers'] as List).single as Map;
    expect(balancer['fallbackTag'], 'proxy-0');
    expect((c['observatory'] as Map)['subjectSelector'], ['proxy-']);
    final r = rules(c);
    expect(r[2]['balancerTag'], 'auto');
    expect(r[2].containsKey('outboundTag'), isFalse);
    expect(r.last['outboundTag'], 'direct');
    // For a manual load check with the real core (see core/windows).
    final out = Platform.environment['LAZEYKA_CONFIG_OUT'];
    if (out != null) File(out).writeAsStringSync(jsonEncode(c));
  });
}
