import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'subscription.dart' show userAgent;

/// geosite.dat / geoip.dat for Xray (MVP-TZ 4.4).
///
/// Bundled copies are installed on first run; [update] refreshes them daily.
/// Xray finds them through `env["xray.location.asset"] = dir`.
class Geo {
  Geo(this.dir);

  final String dir;

  /// Public community-maintained geo databases (with Russia + global categories).
  static const defaultSiteUrl =
      'https://github.com/runetfreedom/russia-v2ray-rules-dat/releases/latest/download/geosite.dat';
  static const defaultIpUrl =
      'https://github.com/runetfreedom/russia-v2ray-rules-dat/releases/latest/download/geoip.dat';
  static const _files = ['geosite.dat', 'geoip.dat'];

  /// Without `private` a downloaded file is treated as broken.
  static const _requiredSite = {'private'};
  static const _requiredIp = {'private'};

  Set<String> siteCategories = {};
  Set<String> ipCategories = {};
  final Map<String, List<(int type, String value)>> _domains = {};

  /// Copies bundled files when missing or when the app ships a newer bundle.
  Future<void> install({
    required String bundleVersion,
    required String? installedVersion,
  }) async {
    await Directory(dir).create(recursive: true);
    final missing = _files.any((f) => !File('$dir/$f').existsSync());
    if (missing ||
        installedVersion == null ||
        _newer(bundleVersion, installedVersion)) {
      for (final f in _files) {
        final data = await rootBundle.load('assets/geo/$f');
        await File('$dir/$f')
            .writeAsBytes(data.buffer.asUint8List(), flush: true);
      }
    }
    await _index();
  }

  /// Downloads both files, checks them and swaps them in. Returns false on any failure.
  Future<bool> update({String? siteUrl, String? ipUrl}) async {
    final tmp = Directory('$dir/.new');
    try {
      await tmp.create(recursive: true);
      final site = await _download(siteUrl ?? defaultSiteUrl);
      final ip = await _download(ipUrl ?? defaultIpUrl);
      if (!_codes(site).containsAll(_requiredSite) ||
          !_codes(ip).containsAll(_requiredIp)) {
        return false;
      }
      await File('${tmp.path}/geosite.dat').writeAsBytes(site, flush: true);
      await File('${tmp.path}/geoip.dat').writeAsBytes(ip, flush: true);
      for (final f in _files) {
        await File('${tmp.path}/$f').rename('$dir/$f');
      }
      _domains.clear();
      await _index();
      return true;
    } catch (_) {
      return false;
    } finally {
      if (tmp.existsSync()) await tmp.delete(recursive: true);
    }
  }

  /// Domain rules of a geosite category: (type, value), type 0 keyword, 1 regex, 2 domain, 3 full.
  Future<List<(int, String)>> domainsOf(String category) async {
    final cached = _domains[category];
    if (cached != null) return cached;
    final data = await File('$dir/geosite.dat').readAsBytes();
    for (final (code, entry) in _entries(data)) {
      if (code != category) continue;
      final list = <(int, String)>[];
      for (final (field, value) in _fields(entry)) {
        if (field != 2 || value is! Uint8List) continue;
        var type = 0;
        var text = '';
        for (final (f, v) in _fields(value)) {
          if (f == 1 && v is int) type = v;
          if (f == 2 && v is Uint8List) text = utf8.decode(v);
        }
        list.add((type, text));
      }
      return _domains[category] = list;
    }
    return _domains[category] = const [];
  }

  @visibleForTesting
  Future<void> reindexForTest() => _index();

  Future<void> _index() async {
    siteCategories = _codes(await File('$dir/geosite.dat').readAsBytes());
    ipCategories = _codes(await File('$dir/geoip.dat').readAsBytes());
  }

  static Future<Uint8List> _download(String url) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(Uri.parse(url));
      request.headers.set(HttpHeaders.userAgentHeader, userAgent);
      final response = await request.close().timeout(
        const Duration(seconds: 60),
      );
      if (response.statusCode != 200) {
        throw HttpException('geo ${response.statusCode}');
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in response) {
        builder.add(chunk);
        if (builder.length > 32 << 20) {
          throw const HttpException('geo file too large');
        }
      }
      return builder.takeBytes();
    } finally {
      client.close(force: true);
    }
  }

  static bool _newer(String a, String b) => a.compareTo(b) > 0;

  // ---- minimal protobuf reading: GeoSiteList / GeoIPList = repeated entry (field 1) ----

  static Set<String> _codes(Uint8List data) => {
    for (final (code, _) in _entries(data)) code,
  };

  /// Top-level entries with their lowercase country_code (field 1 of the entry).
  static Iterable<(String, Uint8List)> _entries(Uint8List data) sync* {
    for (final (field, value) in _fields(data)) {
      if (field != 1 || value is! Uint8List) continue;
      for (final (f, v) in _fields(value)) {
        if (f == 1 && v is Uint8List) {
          yield (utf8.decode(v).toLowerCase(), value);
          break;
        }
      }
    }
  }

  /// (field number, int for varint | Uint8List for length-delimited); other wire types skipped.
  static Iterable<(int, Object)> _fields(Uint8List b) sync* {
    var i = 0;
    (int, int) varint() {
      var shift = 0, result = 0;
      while (true) {
        final x = b[i++];
        result |= (x & 0x7F) << shift;
        if (x & 0x80 == 0) return (result, i);
        shift += 7;
      }
    }

    while (i < b.length) {
      final (key, _) = varint();
      final wire = key & 7;
      switch (wire) {
        case 0:
          final (v, _) = varint();
          yield (key >> 3, v);
        case 2:
          final (len, _) = varint();
          yield (key >> 3, Uint8List.sublistView(b, i, i + len));
          i += len;
        case 5:
          i += 4;
        case 1:
          i += 8;
        default:
          return;
      }
    }
  }
}
