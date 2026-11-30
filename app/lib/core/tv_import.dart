import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/widgets.dart' show Locale;

import '../l10n/gen/l10n.g.dart';
import 'subscription.dart' show describeError;

/// TV-TZ TV-3: a one-shot page on the home network. The TV shows its address
/// as a QR code, the phone opens it and sends a subscription link back.
///
/// Only requests with the key from the QR are accepted. The server stops
/// after one link, after [lifetime], or after too many wrong keys.
class TvImportServer {
  TvImportServer._(this._server, this.url, this._key, this._onLink);

  static const lifetime = Duration(minutes: 10);
  static const _maxWrongKeys = 20;
  static const _maxBody = 16 << 10;

  final HttpServer _server;

  /// What the QR code holds: `http://<lan ip>:<port>/?k=<key>`.
  final Uri url;
  final String _key;
  final Future<void> Function(String link) _onLink;
  final _done = Completer<void>();
  Timer? _timer;
  int _wrongKeys = 0;

  /// Completes when the server has stopped, for any reason.
  Future<void> get done => _done.future;

  /// Null when the TV has no address in a home network (no Wi-Fi / Ethernet).
  static Future<TvImportServer?> start(
    Future<void> Function(String link) onLink,
  ) async {
    final ip = await lanAddress();
    if (ip == null) return null;
    final server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
    final key = base64Url
        .encode(List.generate(12, (_) => Random.secure().nextInt(256)))
        .replaceAll('=', '');
    final url = Uri(
      scheme: 'http',
      host: ip.address,
      port: server.port,
      path: '/',
      queryParameters: {'k': key},
    );
    final import = TvImportServer._(server, url, key, onLink);
    import._timer = Timer(lifetime, import.close);
    server.listen(import._handle, onDone: import.close);
    return import;
  }

  Future<void> close() async {
    _timer?.cancel();
    await _server.close(force: true);
    if (!_done.isCompleted) _done.complete();
  }

  /// IPv4 of Wi-Fi / Ethernet in a private range; the VPN's TUN is skipped.
  static Future<InternetAddress?> lanAddress() async {
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
    );
    InternetAddress? fallback;
    for (final i in interfaces) {
      if (i.name.startsWith('tun')) continue;
      for (final a in i.addresses) {
        if (!isPrivate(a.address)) continue;
        if (i.name.startsWith('wlan') || i.name.startsWith('eth')) return a;
        fallback ??= a;
      }
    }
    return fallback;
  }

  static bool isPrivate(String ip) {
    final p = ip.split('.').map(int.tryParse).toList();
    if (p.length != 4 || p.contains(null)) return false;
    return p[0] == 10 ||
        (p[0] == 172 && p[1]! >= 16 && p[1]! <= 31) ||
        (p[0] == 192 && p[1] == 168);
  }

  Future<void> _handle(HttpRequest request) async {
    final t = _locale(request);
    final response = request.response;
    try {
      if (request.method == 'GET' && request.uri.path == '/') {
        if (!_keyOk(request.uri.queryParameters['k'])) {
          return await _text(response, HttpStatus.forbidden, t.tvPageWrongKey);
        }
        return await _page(response, HttpStatus.ok, _form(t));
      }
      if (request.method == 'POST' && request.uri.path == '/add') {
        final body = await _readBody(request);
        final form = Uri.splitQueryString(body);
        if (!_keyOk(form['k'])) {
          return await _text(response, HttpStatus.forbidden, t.tvPageWrongKey);
        }
        final link = form['url']?.trim() ?? '';
        if (link.isEmpty) {
          return await _page(response, HttpStatus.badRequest, _form(t));
        }
        try {
          await _onLink(link);
        } catch (e) {
          return await _page(
            response,
            HttpStatus.unprocessableEntity,
            _form(t, error: describeError(e)),
          );
        }
        await _page(
          response,
          HttpStatus.ok,
          '<h1>${t.tvPageDone}</h1><p>${t.tvPageDoneHint}</p>',
        );
        unawaited(close());
        return;
      }
      await _text(response, HttpStatus.notFound, 'Not found');
    } catch (_) {
      try {
        await response.close();
      } catch (_) {}
    }
  }

  bool _keyOk(String? key) {
    var ok = key != null && key.length == _key.length;
    // Constant time: compare every character.
    var diff = 0;
    for (var i = 0; i < _key.length; i++) {
      diff |= (ok ? key.codeUnitAt(i) : 0) ^ _key.codeUnitAt(i);
    }
    ok = ok && diff == 0;
    if (!ok && ++_wrongKeys >= _maxWrongKeys) unawaited(close());
    return ok;
  }

  static Future<String> _readBody(HttpRequest request) async {
    final bytes = <int>[];
    await for (final chunk in request) {
      bytes.addAll(chunk);
      if (bytes.length > _maxBody) throw const FormatException('too large');
    }
    return utf8.decode(bytes);
  }

  static L _locale(HttpRequest request) {
    final lang = request.headers.value(HttpHeaders.acceptLanguageHeader) ?? '';
    return lookupL(Locale(lang.toLowerCase().startsWith('ru') ? 'ru' : 'en'));
  }

  String _form(L t, {String? error}) {
    const esc = HtmlEscape();
    return '''
<h1>${esc.convert(t.tvPageTitle)}</h1>
<form method="post" action="/add">
<input type="hidden" name="k" value="$_key">
<label for="u">${esc.convert(t.tvPageField)}</label>
<textarea id="u" name="url" rows="3" required autofocus placeholder="https://…"></textarea>
${error == null ? '' : '<p class="err">${esc.convert(error)}</p>'}
<button type="submit">${esc.convert(t.tvPageSend)}</button>
</form>''';
  }

  static Future<void> _page(HttpResponse r, int status, String body) async {
    r.statusCode = status;
    r.headers.contentType = ContentType.html;
    r.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
    r.write('''<!doctype html><html><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Lazeyka</title><style>
body{font-family:system-ui,sans-serif;margin:0;padding:24px;background:#101411;color:#e1e3df}
h1{font-size:22px;font-weight:600}label{display:block;margin:16px 0 8px}
textarea{box-sizing:border-box;width:100%;font-size:16px;padding:12px;border-radius:12px;border:1px solid #8a938c;background:#1c211e;color:inherit}
button{margin-top:16px;width:100%;font-size:17px;padding:14px;border:0;border-radius:24px;background:#8fd5b0;color:#00391f}
.err{color:#ffb4ab}p{line-height:1.4}
</style></head><body>$body</body></html>''');
    await r.close();
  }

  static Future<void> _text(HttpResponse r, int status, String text) async {
    r.statusCode = status;
    r.headers.contentType = ContentType.text;
    r.write(text);
    await r.close();
  }
}

/// TV-TZ TV-4: the phone app sends [link] to the TV whose QR it scanned.
/// Returns null on success, or the TV's error text.
Future<String?> sendToTv(Uri tvUrl, String link) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
  try {
    final request = await client.postUrl(
      tvUrl.replace(path: '/add', query: ''),
    );
    request.headers.contentType = ContentType(
      'application',
      'x-www-form-urlencoded',
      charset: 'utf-8',
    );
    request.write(
      Uri(queryParameters: {'k': tvUrl.queryParameters['k'] ?? '', 'url': link})
          .query,
    );
    final response = await request.close().timeout(const Duration(seconds: 30));
    final text = await response.transform(utf8.decoder).join();
    if (response.statusCode == HttpStatus.ok) return null;
    final match = RegExp(r'class="err">([^<]*)<').firstMatch(text);
    return match?.group(1) ?? text.trim();
  } finally {
    client.close(force: true);
  }
}

/// A QR from a Lazeyka TV import screen: `http://<private ip>:<port>/?k=…`.
bool isTvImportUrl(String text) {
  final uri = Uri.tryParse(text.trim());
  return uri != null &&
      uri.scheme == 'http' &&
      TvImportServer.isPrivate(uri.host) &&
      uri.hasPort &&
      (uri.queryParameters['k'] ?? '').isNotEmpty;
}
