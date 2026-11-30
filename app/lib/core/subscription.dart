import 'dart:convert';
import 'dart:io';

import '../l10n/l10n.dart';
import 'amneziawg.dart';
import 'models.dart';
import 'update.dart';
import 'vpn.dart';

final userAgent =
    'Lazeyka/$appVersion (${Platform.operatingSystem})';

/// Fetches (or, for a pasted link, just parses) [sub] and updates it in place.
/// On failure [sub] keeps its previous servers and gets [Subscription.lastError].
Future<void> refreshSubscription(Subscription sub) async {
  try {
    if (sub.isLink) {
      sub.outbounds = await _parse(sub.source);
    } else {
      final r = await _fetch(sub.source);
      sub.outbounds = await _parse(r.body);
      sub.title = _decodeTitle(r.headers['profile-title']) ?? sub.title;
      sub.intervalHours =
          int.tryParse(r.headers['profile-update-interval'] ?? '') ??
          Subscription.defaultIntervalHours;
      sub.info = SubInfo.parse(r.headers['subscription-userinfo']);
      sub.routing = r.headers['routing'];
      sub.lazeykaRouting = r.headers['lazeyka-routing'];
    }
    sub.updatedAt = DateTime.now();
    sub.lastError = null;
  } catch (e) {
    sub.lastError = describeError(e);
    rethrow;
  }
}

/// libXray's links, AmneziaWG `vpn://` links, and raw Xray JSON configs.
Future<List<Map<String, dynamic>>> _parse(String text) async {
  final rawJson = _tryParseXrayJson(text);
  if (rawJson != null && rawJson.isNotEmpty) return rawJson;
  final split = splitAmneziaLinks(text);
  if (split.outbounds.isEmpty) return Vpn.parseLinks(text);
  return [
    if (split.rest.trim().isNotEmpty) ...await Vpn.parseLinks(split.rest),
    ...split.outbounds,
  ];
}

const _nonProxyProtocols = {'freedom', 'blackhole', 'dns', 'loopback'};

/// Accepts a full Xray JSON config (`{"outbounds": [...]}`), an array of
/// configs/outbounds, or a single outbound JSON object.
List<Map<String, dynamic>>? _tryParseXrayJson(String text) {
  final trimmed = text.trim();
  if (!trimmed.startsWith('{') && !trimmed.startsWith('[')) return null;
  try {
    final decoded = jsonDecode(trimmed);
    final result = <Map<String, dynamic>>[];
    void collect(dynamic node, [String? fallbackTag]) {
      if (node is List) {
        for (final item in node) {
          collect(item);
        }
      } else if (node is Map) {
        final m = node.cast<String, dynamic>();
        if (m['outbounds'] is List) {
          final remarks = m['remarks'] as String?;
          for (final o in m['outbounds'] as List) {
            collect(o, remarks);
          }
        } else if (m['protocol'] is String &&
            !_nonProxyProtocols.contains(m['protocol'])) {
          final copy = Map<String, dynamic>.from(m);
          if ((copy['tag'] as String? ?? '').isEmpty &&
              fallbackTag != null &&
              fallbackTag.isNotEmpty) {
            copy['tag'] = fallbackTag;
          }
          result.add(copy);
        }
      }
    }

    collect(decoded);
    return result.isEmpty ? null : result;
  } catch (_) {
    return null;
  }
}

/// Human wording for fetch / parse failures (MVP-TZ MAIN-4).
String describeError(Object e) => switch (e) {
  SocketException() => tr.errNoConnection,
  HandshakeException() => tr.errTls,
  HttpException(:final message) => message,
  FormatException(:final message) => message,
  _ => '$e',
};

Future<({String body, Map<String, String> headers})> _fetch(String url) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    final request = await client.getUrl(Uri.parse(url));
    request.headers.set(HttpHeaders.userAgentHeader, userAgent);
    final response = await request.close().timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw HttpException(tr.errHttpCode(response.statusCode));
    }
    final headers = <String, String>{};
    response.headers.forEach(
      (name, values) => headers[name.toLowerCase()] = values.join(','),
    );
    return (
      body: await response.transform(utf8.decoder).join(),
      headers: headers,
    );
  } finally {
    client.close(force: true);
  }
}

/// `Profile-Title` may be plain or "base64:<...>".
String? _decodeTitle(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  if (raw.startsWith('base64:')) {
    try {
      return utf8.decode(base64.decode(raw.substring(7)));
    } catch (_) {
      return null;
    }
  }
  return raw;
}
