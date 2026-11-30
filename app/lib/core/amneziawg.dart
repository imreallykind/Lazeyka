/// AmneziaWG links (1.x AWG): 3x-ui gives them in the subscription as
/// `vpn://<base64url of an AmneziaWG .conf>`, which libXray doesn't parse.
/// They become Xray `wireguard` outbounds; the core runs amneziawg-go and takes
/// the obfuscation fields (core/awg).
library;

import 'dart:convert';

const _ints = ['Jc', 'Jmin', 'Jmax', 'S1', 'S2', 'S3', 'S4'];
const _strings = ['H1', 'H2', 'H3', 'H4', 'I1', 'I2', 'I3', 'I4', 'I5'];

/// Subscription [body] (plain or base64 lines) split into the AmneziaWG
/// outbounds and the [rest] for libXray. Without AmneziaWG links [rest] is
/// [body] unchanged.
({String rest, List<Map<String, dynamic>> outbounds}) splitAmneziaLinks(
  String body,
) {
  final text = _maybeBase64(body);
  final lines = const LineSplitter().convert(text);
  if (!lines.any((l) => l.trim().startsWith('vpn://'))) {
    return (rest: body, outbounds: const []);
  }
  final outbounds = <Map<String, dynamic>>[];
  final rest = <String>[];
  for (final line in lines) {
    final l = line.trim();
    if (l.startsWith('vpn://')) {
      final o = parseAmneziaLink(l);
      if (o != null) outbounds.add(o);
    } else if (l.isNotEmpty) {
      rest.add(l);
    }
  }
  return (rest: rest.join('\n'), outbounds: outbounds);
}

/// One `vpn://` link as an Xray outbound, or null when it isn't an
/// AmneziaWG/WireGuard config (Amnezia's own compressed format, garbage).
Map<String, dynamic>? parseAmneziaLink(String link) {
  final String conf;
  try {
    conf = utf8.decode(
      base64Url.decode(base64Url.normalize(link.substring(6))),
    );
  } catch (_) {
    return null;
  }
  final iface = <String, String>{}, peer = <String, String>{};
  String? section, remark;
  for (final raw in const LineSplitter().convert(conf)) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    if (line.startsWith('#')) {
      final c = line.substring(1).trim();
      if (c.isNotEmpty) remark ??= c;
      continue;
    }
    if (line.startsWith('[')) {
      section = line.toLowerCase();
      continue;
    }
    final eq = line.indexOf('=');
    if (eq <= 0) continue;
    final key = line.substring(0, eq).trim(),
        value = line.substring(eq + 1).trim();
    if (section == '[interface]') iface[key] = value;
    if (section == '[peer]') peer[key] = value;
  }
  final secret = iface['PrivateKey'], public = peer['PublicKey'];
  final endpoint = peer['Endpoint'];
  if (secret == null || public == null || endpoint == null) return null;

  List<String> list(String? v) => [
    for (final p in (v ?? '').split(','))
      if (p.trim().isNotEmpty) p.trim(),
  ];
  final awg = <String, dynamic>{
    for (final k in _ints)
      if (int.tryParse(iface[k] ?? '') case final int v when v > 0)
        k.toLowerCase(): v,
    for (final k in _strings)
      if (iface[k] case final String v when v.isNotEmpty) k.toLowerCase(): v,
  };
  return {
    'tag': remark ?? (awg.isEmpty ? 'WireGuard' : 'AmneziaWG'),
    'protocol': 'wireguard',
    'settings': {
      'secretKey': secret,
      'address': list(iface['Address']),
      'mtu': int.tryParse(iface['MTU'] ?? '') ?? 1280,
      // Android and Windows: Xray's own stack, never a kernel TUN of its own.
      'noKernelTun': true,
      'peers': [
        {
          'publicKey': public,
          'endpoint': endpoint,
          'allowedIPs': list(peer['AllowedIPs']).isEmpty
              ? ['0.0.0.0/0', '::/0']
              : list(peer['AllowedIPs']),
          if (peer['PresharedKey'] case final String psk when psk.isNotEmpty)
            'preSharedKey': psk,
          'keepAlive': int.tryParse(peer['PersistentKeepalive'] ?? '') ?? 25,
        },
      ],
      ...awg,
    },
  };
}

/// [outbound] with its wireguard peers' endpoint host replaced by [ips] (host → IP).
/// Xray resolves a wireguard endpoint with its own DNS: the remote resolver goes
/// through that very tunnel, and the system one doesn't work in the core's
/// process on Android (no resolv.conf). The app resolves it before connecting.
Map<String, dynamic> withEndpointIps(
  Map<String, dynamic> outbound,
  Map<String, String> ips,
) {
  final host = wireguardHost(outbound);
  final ip = host == null ? null : ips[host];
  if (ip == null) return outbound;
  final settings = Map<String, dynamic>.from(outbound['settings'] as Map);
  settings['peers'] = [
    for (final p in settings['peers'] as List)
      {
        ...(p as Map),
        'endpoint':
            '${ip.contains(':') ? '[$ip]' : ip}:'
            '${(p['endpoint'] as String).split(':').last}',
      },
  ];
  return {...outbound, 'settings': settings};
}

/// The host of a wireguard outbound's first peer ("host:port", "[v6]:port").
String? wireguardHost(Map<String, dynamic> outbound) {
  final peers = (outbound['settings'] as Map?)?['peers'];
  if (peers is! List || peers.isEmpty) return null;
  final endpoint = (peers.first as Map?)?['endpoint'];
  if (endpoint is! String) return null;
  final colon = endpoint.lastIndexOf(':');
  if (colon <= 0) return null;
  final host = endpoint.substring(0, colon);
  return host.startsWith('[') && host.endsWith(']')
      ? host.substring(1, host.length - 1)
      : host;
}

String _maybeBase64(String body) {
  final t = body.trim();
  if (t.contains('://')) return t;
  try {
    return utf8.decode(
      base64.decode(base64.normalize(t.replaceAll(RegExp(r'\s'), ''))),
    );
  } catch (_) {
    return t;
  }
}
