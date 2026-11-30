import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lazeyka/core/amneziawg.dart';

// Made-up keys: the shape of what 3x-ui puts into its vpn:// links.
const _conf = '''
[Interface]
PrivateKey = aGVsbG8taGVsbG8taGVsbG8taGVsbG8taGVsbG8tMTI=
Address = 10.77.0.2/32
DNS = 1.1.1.1, 1.0.0.1
MTU = 1280
Jc = 4
Jmin = 40
Jmax = 70
S1 = 52
S2 = 38
H1 = 403668572
H2 = 868525741
H3 = 1572598594
H4 = 983465900

# 🇫🇷 AmneziaWG
[Peer]
PublicKey = d29ybGQtd29ybGQtd29ybGQtd29ybGQtd29ybGQtMTI=
AllowedIPs = 0.0.0.0/0, ::/0
Endpoint = gateapp.casa:47443
''';

String _link(String conf) =>
    'vpn://${base64Url.encode(utf8.encode(conf)).replaceAll('=', '')}';

void main() {
  test(
    'vpn:// AmneziaWG link becomes a wireguard outbound with the obfuscation',
    () {
      final o = parseAmneziaLink(_link(_conf))!;
      expect(o['tag'], '🇫🇷 AmneziaWG');
      expect(o['protocol'], 'wireguard');
      final s = o['settings'] as Map;
      expect(s['secretKey'], 'aGVsbG8taGVsbG8taGVsbG8taGVsbG8taGVsbG8tMTI=');
      expect(s['address'], ['10.77.0.2/32']);
      expect(s['mtu'], 1280);
      expect(s['noKernelTun'], true);
      expect(
        [s['jc'], s['jmin'], s['jmax'], s['s1'], s['s2']],
        [4, 40, 70, 52, 38],
      );
      expect([s['h1'], s['h4']], ['403668572', '983465900']);
      expect(s.containsKey('s3'), isFalse, reason: 'unset fields stay out');
      final peer = (s['peers'] as List).single as Map;
      expect(peer['publicKey'], 'd29ybGQtd29ybGQtd29ybGQtd29ybGQtd29ybGQtMTI=');
      expect(peer['endpoint'], 'gateapp.casa:47443');
      expect(peer['allowedIPs'], ['0.0.0.0/0', '::/0']);
      expect(wireguardHost(o), 'gateapp.casa');
    },
  );

  test(
    'endpoint host replaced by its resolved IP, the parsed outbound kept',
    () {
      final o = parseAmneziaLink(_link(_conf))!;
      final r = withEndpointIps(o, {'gateapp.casa': '130.49.218.223'});
      final peer = (((r['settings'] as Map)['peers'] as List).single as Map);
      expect(peer['endpoint'], '130.49.218.223:47443');
      expect(peer['publicKey'], 'd29ybGQtd29ybGQtd29ybGQtd29ybGQtd29ybGQtMTI=');
      expect(wireguardHost(o), 'gateapp.casa');
      expect(withEndpointIps(o, const {}), same(o));
      expect(withEndpointIps({'protocol': 'vless'}, {'a': 'b'}), {
        'protocol': 'vless',
      });
    },
  );

  test('not an AmneziaWG config: null', () {
    expect(parseAmneziaLink('vpn://AAAA'), isNull);
    expect(
      parseAmneziaLink(_link('[Interface]\nAddress = 10.0.0.2/32\n')),
      isNull,
    );
  });

  test(
    'base64 subscription: AmneziaWG split out, other links left for libXray',
    () {
      const vless = 'vless://id@gateapp.casa:443?type=xhttp#FR';
      final body = base64.encode(utf8.encode('$vless\n${_link(_conf)}\n'));
      final r = splitAmneziaLinks(body);
      expect(r.rest, vless);
      expect(r.outbounds.single['protocol'], 'wireguard');
    },
  );

  test('no AmneziaWG links: body passed through untouched', () {
    final body = base64.encode(utf8.encode('vless://id@h:443#A\n'));
    final r = splitAmneziaLinks(body);
    expect(r.rest, body);
    expect(r.outbounds, isEmpty);
  });
}
