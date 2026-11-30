import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lazeyka/core/geo.dart';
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

    test('everything via VPN still keeps Russia-only sites direct with country rules on', () async {
      expect(await route('example.com', modeId: 'all'), 'proxy');
      expect(await route('gosuslugi.ru', modeId: 'all'), 'direct');
    });

    test('user rules override the mode', () async {
      final user = RoutingSettings(
        directSites: ['instagram.com'],
        services: {'yandex': ServiceState.proxy},
      );
      expect(await route('instagram.com', user: user), 'direct');
      expect(await route('ya.ru', user: user), 'proxy');
    });

    test('ads are blocked', () async {
      expect(await route('doubleclick.net'), 'block');
      expect(
        await route('doubleclick.net', user: RoutingSettings(ads: false)),
        isNot('block'),
      );
    });

    test('V2Box-style toggles emit expected rules', () async {
      final built = buildRouting(
        profile: mode('all').profile,
        user: RoutingSettings(
          bypassBittorrent: true,
          blockQuic: true,
          directLanIp: true,
          directLanDomains: true,
          bypassRuDomains: true,
          bypassRuIp: true,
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
      expect((await explainRoute(built, geo, 'ya.ru')).$1, 'direct');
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
