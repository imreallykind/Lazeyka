import 'dart:async';
import 'dart:io';

/// MVP-TZ 4.6: is the current network in "white lists" mode?
enum NetState {
  /// 🟢 Russian and foreign probes answer.
  open,

  /// 🔴 Russian probes answer, no foreign one does.
  whitelist,

  /// ⚪ Not even Russian probes answer: no network or a captive portal.
  unknown,
}

/// Whitelisted Russian sites.
const _ruProbes = [
  'https://ya.ru/',
  'https://vk.com/',
  'https://www.gosuslugi.ru/',
];

/// Foreign sites on different networks that are not blocked the ordinary way.
const _intlProbes = [
  'https://www.gstatic.com/generate_204',
  'https://cp.cloudflare.com/generate_204',
  'https://example.com/',
];

const _timeout = Duration(seconds: 4);

/// Runs outside the VPN: this app is excluded from the TUN, so its sockets use the physical network.
/// [servers] are our TCP endpoints, counted as foreign probes.
Future<NetState> probeNetwork(List<(String host, int port)> servers) async {
  final ru = Future.wait([for (final u in _ruProbes) _http(u)]);
  final intl = Future.wait([
    for (final u in _intlProbes) _http(u),
    for (final (h, p) in servers.take(3)) _tcp(h, p),
  ]);
  final ruOk = (await ru).any((ok) => ok);
  final intlOk = (await intl).any((ok) => ok);
  if (!ruOk) return NetState.unknown;
  return intlOk ? NetState.open : NetState.whitelist;
}

Future<bool> _http(String url) async {
  final client = HttpClient()
    ..connectionTimeout = _timeout
    ..userAgent = 'Lazeyka';
  try {
    final request = await client.headUrl(Uri.parse(url)).timeout(_timeout);
    request.followRedirects = false;
    final response = await request.close().timeout(_timeout);
    await response.drain<void>();
    return true;
  } catch (_) {
    return false;
  } finally {
    client.close(force: true);
  }
}

Future<bool> _tcp(String host, int port) async {
  try {
    final socket = await Socket.connect(host, port, timeout: _timeout);
    socket.destroy();
    return true;
  } catch (_) {
    return false;
  }
}
