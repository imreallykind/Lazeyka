import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lazeyka/core/tv_import.dart';

void main() {
  Future<(int, String)> get(Uri url) async {
    final client = HttpClient();
    try {
      final r = await (await client.getUrl(url)).close();
      return (r.statusCode, await r.transform(utf8.decoder).join());
    } finally {
      client.close(force: true);
    }
  }

  test('page, wrong key, link, stop after success', () async {
    final links = <String>[];
    final server = await TvImportServer.start((l) async => links.add(l));
    expect(server, isNotNull);
    final url = server!.url;
    expect(isTvImportUrl('$url'), isTrue);

    final (ok, page) = await get(url);
    expect(ok, HttpStatus.ok);
    expect(page, contains('name="url"'));
    expect(
      (await get(url.replace(queryParameters: {'k': 'nope'}))).$1,
      HttpStatus.forbidden,
    );

    expect(await sendToTv(url, ' https://example.com/sub/1 '), isNull);
    expect(links, ['https://example.com/sub/1']);
    await server.done.timeout(const Duration(seconds: 2));
  });

  test('error from adding comes back to the phone', () async {
    final server = await TvImportServer.start(
      (_) async => throw const FormatException('bad'),
    );
    final error = await sendToTv(server!.url, 'x');
    expect(error, isNotNull);
    await server.close();
  });

  test('isTvImportUrl', () {
    expect(isTvImportUrl('http://192.168.1.5:8080/?k=abc'), isTrue);
    expect(isTvImportUrl('http://8.8.8.8:8080/?k=abc'), isFalse);
    expect(isTvImportUrl('https://192.168.1.5:8080/?k=abc'), isFalse);
    expect(isTvImportUrl('http://192.168.1.5:8080/'), isFalse);
    expect(isTvImportUrl('https://dapfgihpgoufr.xyz:2096/sub/x'), isFalse);
  });
}
