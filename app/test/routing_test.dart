import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lazeyka/core/geo.dart';
import 'package:lazeyka/core/models.dart';
import 'package:lazeyka/core/routing.dart';

/// Uses the bundled assets/geo files (tests run with the app dir as cwd).
Future<Geo> loadGeo() async {
  final geo = Geo('assets/geo');
  await geo.reindexForTest();
  return geo;
}

RoutingMode mode(String id) => builtinModes.firstWhere((m) => m.id == id);

void main() {
  group('normalizeSite', () {
    test('URL, www and path are reduced to the host', () {
      expect(normalizeSite('https://www.Example.com/path?q=1'), 'example.com');
      expect(normalizeSite('sub.example.org/abc'), 'sub.example.org');
    });
    test('IP and CIDR stay', () {
      expect(normalizeSite('1.2.3.4'), '1.2.3.4');
      expect(normalizeSite('10.0.0.0/8'), '10.0.0.0/8');
    });
    test('garbage is rejected', () {
      expect(() => normalizeSite('not a site'), throwsFormatException);
      expect(() => normalizeSite('10.0.0.0/40'), throwsFormatException);
      expect(() => normalizeSite(''), throwsFormatException);
    });
  });

  test('Happ header is decoded', () {
    final json = jsonEncode({
      'Name': 'Всё через VPN',
      'GlobalProxy': 'true',
      'DirectIp': ['geoip:private'],
    });
    final p = RoutingProfile.parseHeader(
      'happ://routing/onadd/${base64.encode(utf8.encode(json))}',
    )!;
    expect(p.name, 'Всё через VPN');
    expect(p.globalProxy, isTrue);
    expect(p.directIp, ['geoip:private']);
  });

  test('Lazeyka-Routing wins and keeps service defaults', () {
    final header = base64.encode(
      utf8.encode(
        jsonEncode({
          'v': 1,
          'default': 'b',
          'modes': [
            {
              'id': 'a',
              'name': {'ru': 'А', 'en': 'A'},
              'profile': {'Name': 'A'},
            },
            {
              'id': 'b',
              'name': {'ru': 'Б', 'en': 'B'},
              'profile': {'Name': 'B', 'GlobalProxy': true},
            },
          ],
          'services': {'youtube': 'proxy', 'gosuslugi': 'direct'},
        }),
      ),
    );
    final s = RoutingSource.parseForTest(header, null);
    expect(s.modes.map((m) => m.id), ['a', 'b']);
    expect(s.defaultId, 'b');
    expect(s.serviceDefaults['youtube'], ServiceState.proxy);
  });

  test('Server.displayLabel does not duplicate leading flag emoji', () {
    final sub = Subscription(
      id: 's1',
      source: 'https://example.com/sub',
      customTitle: 'Моя подписка',
      outbounds: const [
        {'tag': '🇫🇷 Reality', 'protocol': 'vless'},
        {'tag': 'Plain Node', 'protocol': 'vless'},
      ],
    );
    expect(sub.displayTitle, 'Моя подписка');
    final grouped = Server.group(sub, ru: true);
    expect(grouped[0].displayLabel, '🇫🇷 Reality');
    expect(grouped[1].displayLabel, '🌐 Plain Node');
  });

  test('RoutingSettings migrates legacy directLanIp and counts custom overrides', () {
    final migrated = RoutingSettings.fromJson({'directLanIp': false});
    expect(migrated.directLan, isFalse);
    expect(migrated.customCount, 1);
  });

  group('routes with bundled geo', () {
    late Geo geo;
    setUpAll(() async => geo = await loadGeo());

    Future<String> route(
      String host, {
      String modeId = 'blocked',
      RoutingSettings? user,
    }) async {
      final built = buildRouting(
        profile: mode(modeId).profile,
        modeId: modeId,
        user: user ?? RoutingSettings(),
        serviceDefaults: const {},
        geo: geo,
      );
      return (await explainRoute(built, geo, host)).$1;
    }

    test('blocked only: blocked and geoblocked services via VPN, Russian sites direct', () async {
      expect(await route('instagram.com'), 'proxy');
      expect(await route('chatgpt.com'), 'proxy');
      expect(await route('gosuslugi.ru'), 'direct');
      expect(await route('ya.ru'), 'direct');
    });

    test('everything via VPN routes all traffic via VPN, without implicit Russia bypass', () async {
      expect(await route('example.com', modeId: 'all'), 'proxy');
      expect(await route('gosuslugi.ru', modeId: 'all'), 'proxy');
      expect(await route('ya.ru', modeId: 'all'), 'proxy');
    });

    test('non-ru mode routes Russia sites direct and foreign sites via VPN', () async {
      expect(await route('example.com', modeId: 'non-ru'), 'proxy');
      expect(await route('gosuslugi.ru', modeId: 'non-ru'), 'direct');
      expect(await route('ya.ru', modeId: 'non-ru'), 'direct');
    });

    test('whitelist mode routes everything direct except chosen sites and services', () async {
      final profile = mode('whitelist').profile;
      expect(profile.globalProxy, isFalse);
      expect(profile.proxySites, isEmpty);
      expect(profile.proxyIp, isEmpty);
      expect(profile.directIp, ['geoip:private']);
      expect(profile.routeOrder, 'block-proxy-direct');

      // Even with default country=true, blocked sites and Russian sites stay direct.
      expect(await route('instagram.com', modeId: 'whitelist'), 'direct');
      expect(await route('chatgpt.com', modeId: 'whitelist'), 'direct');
      expect(await route('example.com', modeId: 'whitelist'), 'direct');
      expect(await route('ya.ru', modeId: 'whitelist'), 'direct');

      // Only user-selected sites and proxy services go via VPN.
      final user = RoutingSettings(
        proxySites: ['example.com'],
        services: {'youtube': ServiceState.proxy},
      );
      expect(await route('example.com', modeId: 'whitelist', user: user), 'proxy');
      expect(await route('youtube.com', modeId: 'whitelist', user: user), 'proxy');
      expect(await route('instagram.com', modeId: 'whitelist', user: user), 'direct');
      expect(await route('github.com', modeId: 'whitelist', user: user), 'direct');
    });

    test('DNS uses domesticDns by default in direct-default modes (blocked, whitelist)', () {
      // Whitelist without proxy sites/services: only domesticDns, no remoteDns.
      final emptyWhitelist = buildRouting(
        profile: mode('whitelist').profile,
        modeId: 'whitelist',
        user: RoutingSettings(),
        serviceDefaults: const {},
        geo: geo,
      );
      expect(emptyWhitelist.dns['servers'], ['77.88.8.8']);

      // Whitelist with selected site + service: remoteDns only for those domains,
      // skipFallback + finalQuery so non-VPN domains stay on domesticDns and VPN
      // domains don't leak to domesticDns.
      final activeWhitelist = buildRouting(
        profile: mode('whitelist').profile,
        modeId: 'whitelist',
        user: RoutingSettings(
          proxySites: ['claude.ai'],
          services: {'youtube': ServiceState.proxy},
        ),
        serviceDefaults: const {},
        geo: geo,
      );
      final wlServers = activeWhitelist.dns['servers'] as List;
      expect(wlServers.length, 2);
      expect(wlServers[0], {
        'address': 'https://1.1.1.1/dns-query',
        'domains': ['domain:claude.ai', 'geosite:youtube'],
        'skipFallback': true,
        'finalQuery': true,
      });
      expect(wlServers[1], '77.88.8.8');

      // Blocked mode: remoteDns handles profile.proxySites + ru-blocked; default is domesticDns.
      final blocked = buildRouting(
        profile: mode('blocked').profile,
        modeId: 'blocked',
        user: RoutingSettings(
          directSites: ['instagram.com'],
          services: {'telegram': ServiceState.direct},
        ),
        serviceDefaults: const {},
        geo: geo,
      );
      final bServers = blocked.dns['servers'] as List;
      expect(bServers.length, 3);
      expect(bServers[0], {
        'address': '77.88.8.8',
        'domains': ['domain:instagram.com', 'geosite:telegram'],
        'skipFallback': true,
        'finalQuery': true,
      });
      final remoteEntry = bServers[1] as Map<String, dynamic>;
      expect(remoteEntry['address'], 'https://1.1.1.1/dns-query');
      expect(remoteEntry['skipFallback'], isTrue);
      expect(remoteEntry['finalQuery'], isTrue);
      expect(
        remoteEntry['domains'],
        containsAll(['geosite:ru-blocked', 'geosite:openai', 'geosite:anthropic']),
      );
      expect(bServers[2], '77.88.8.8');

      // GlobalProxy modes (non-ru, all) keep remoteDns as default and domesticDns for RU domains.
      for (final id in ['non-ru', 'all']) {
        final built = buildRouting(
          profile: mode(id).profile,
          modeId: id,
          user: RoutingSettings(),
          serviceDefaults: const {},
          geo: geo,
        );
        final servers = built.dns['servers'] as List;
        expect(servers.length, 2);
        expect(servers[0], 'https://1.1.1.1/dns-query');
        final dom = servers[1] as Map<String, dynamic>;
        expect(dom['address'], '77.88.8.8');
        expect(dom['skipFallback'], isTrue);
        expect(dom['domains'], contains('geosite:category-ru'));
      }
    });

    test('user rules override the mode, including IP/CIDR explain', () async {
      final user = RoutingSettings(
        directSites: ['instagram.com', '8.8.8.8'],
        services: {'yandex': ServiceState.proxy},
      );
      expect(await route('instagram.com', user: user), 'direct');
      expect(await route('ya.ru', user: user), 'proxy');
      expect(await route('8.8.8.8', modeId: 'all', user: user), 'direct');
      expect(await route('192.168.1.1', modeId: 'all', user: user), 'direct');
    });

    test('ads are blocked', () async {
      expect(await route('doubleclick.net'), 'block');
      expect(
        await route('doubleclick.net', user: RoutingSettings(ads: false)),
        isNot('block'),
      );
    });

    test('rule toggles emit bittorrent, quic and LAN rules', () async {
      final built = buildRouting(
        profile: mode('all').profile,
        modeId: 'all',
        user: RoutingSettings(
          bypassBittorrent: true,
          blockQuic: true,
          directLan: true,
        ),
        serviceDefaults: const {},
        geo: geo,
      );
      expect(
        built.rules.any(
          (r) =>
              (r['protocol'] as List?)?.contains('bittorrent') == true &&
              r['outboundTag'] == 'direct',
        ),
        isTrue,
      );
      expect(
        built.rules.any(
          (r) =>
              r['network'] == 'udp' &&
              r['port'] == '443' &&
              r['outboundTag'] == 'block',
        ),
        isTrue,
      );
    });

    test('unknown geo categories are dropped instead of breaking Xray', () {
      const profile = RoutingProfile(
        name: 'x',
        proxySites: ['geosite:does-not-exist', 'domain:a.com'],
      );
      final built = buildRouting(
        profile: profile,
        user: RoutingSettings(),
        serviceDefaults: const {},
        geo: geo,
      );
      final domains = [
        for (final r in built.rules) ...(r['domain'] as List? ?? const []),
      ];
      expect(domains, isNot(contains('geosite:does-not-exist')));
      expect(domains, contains('domain:a.com'));
    });
  });
}
