// Renders the brand mark (concept B, "arch-Л") into every raster the platforms need.
// Run from app/: flutter test tool/render_brand.dart
// Vector variants for Android live in android/app/src/main/res/drawable/ic_*.xml.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const indigo = Color(0xFF1E1B4B);
const amber = Color(0xFFF5B942);
const cream = Color(0xFFF5F0E6);

/// The mark in a 120×120 box. [small]: thicker strokes for 16–24 px.
/// [light]: the arch's inside (tray states use a dim or dark one).
void paintMark(
  Canvas c,
  double size, {
  bool small = false,
  bool tile = true,
  Color light = amber,
}) {
  c.save();
  c.scale(size / 120);
  if (tile) {
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, 120, 120),
        const Radius.circular(26),
      ),
      Paint()..color = indigo,
    );
  }
  final inner = small
      ? (Path()
          ..moveTo(42, 98)
          ..lineTo(42, 56)
          ..quadraticBezierTo(42, 36, 60, 36)
          ..quadraticBezierTo(78, 36, 78, 56)
          ..lineTo(78, 98)
          ..close())
      : (Path()
          ..moveTo(46, 98)
          ..lineTo(46, 56)
          ..quadraticBezierTo(46, 40, 60, 40)
          ..quadraticBezierTo(74, 40, 74, 56)
          ..lineTo(74, 98)
          ..close());
  c.drawPath(inner, Paint()..color = light);
  final arch = Path()
    ..moveTo(34, 98)
    ..lineTo(34, 52)
    ..quadraticBezierTo(34, 26, 60, 26)
    ..quadraticBezierTo(86, 26, 86, 52)
    ..lineTo(86, 98);
  c.drawPath(
    arch,
    Paint()
      ..color = cream
      ..style = PaintingStyle.stroke
      ..strokeWidth = small ? 16 : 12
      ..strokeCap = StrokeCap.round,
  );
  c.restore();
}

Future<Uint8List> render(int w, int h, void Function(Canvas c) paint) async {
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder));
  final image = await recorder.endRecording().toImage(w, h);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

Future<Uint8List> icon(int size, {Color light = amber}) => render(
  size,
  size,
  (c) => paintMark(c, size.toDouble(), small: size <= 24, light: light),
);

/// ICO with PNG entries (Windows Vista+).
Uint8List buildIco(List<(int, Uint8List)> images) {
  final header = BytesBuilder()..add([0, 0, 1, 0, images.length, 0]);
  var offset = 6 + 16 * images.length;
  final body = BytesBuilder();
  for (final (size, png) in images) {
    final entry = ByteData(16)
      ..setUint8(0, size >= 256 ? 0 : size)
      ..setUint8(1, size >= 256 ? 0 : size)
      ..setUint16(4, 1, Endian.little)
      ..setUint16(6, 32, Endian.little)
      ..setUint32(8, png.length, Endian.little)
      ..setUint32(12, offset, Endian.little);
    header.add(entry.buffer.asUint8List());
    body.add(png);
    offset += png.length;
  }
  return (header..add(body.takeBytes())).takeBytes();
}

Future<void> write(String path, Uint8List bytes) async {
  await File(path).parent.create(recursive: true);
  await File(path).writeAsBytes(bytes);
  // ignore: avoid_print
  print('$path  ${bytes.length} B');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('render brand rasters', () async {
    final fontDir =
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    final font = FontLoader('Roboto')
      ..addFont(
        Future.value(
          ByteData.sublistView(
            File('$fontDir/Roboto-Medium.ttf').readAsBytesSync(),
          ),
        ),
      );
    await font.load();

    // Android launcher fallback (adaptive icons are vectors).
    const mipmaps = {
      'mdpi': 48,
      'hdpi': 72,
      'xhdpi': 96,
      'xxhdpi': 144,
      'xxxhdpi': 192,
    };
    for (final e in mipmaps.entries) {
      await write(
        'android/app/src/main/res/mipmap-${e.key}/ic_launcher.png',
        await icon(e.value),
      );
    }

    // TV banner 320×180 dp at xhdpi.
    await write(
      'android/app/src/main/res/drawable-xhdpi/banner.png',
      await render(640, 360, (c) {
        c.drawRect(
          const Rect.fromLTWH(0, 0, 640, 360),
          Paint()..color = indigo,
        );
        final text = TextPainter(
          text: const TextSpan(
            text: 'Лазейка',
            style: TextStyle(
              fontFamily: 'Roboto',
              fontSize: 76,
              color: cream,
              fontWeight: FontWeight.w500,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        // The visible arch spans x 28…92 and y 20…104 of the 120 box: center mark + text as one group.
        const mark = 200.0, gap = 36.0;
        final groupWidth = mark * 64 / 120 + gap + text.width;
        final left = (640 - groupWidth) / 2;
        c.save();
        c.translate(left - mark * 28 / 120, 180 - mark * 62 / 120);
        paintMark(c, mark, tile: false);
        c.restore();
        text.paint(
          c,
          Offset(left + mark * 64 / 120 + gap, 180 - text.height / 2),
        );
      }),
    );

    // Windows: exe / installer / tray icon.
    final sizes = [16, 20, 24, 32, 40, 48, 64, 128, 256];
    final images = await Future.wait(
      sizes.map((s) async => (s, await icon(s))),
    );
    await write('windows/runner/resources/app_icon.ico', buildIco(images));

    // Tray (1.0-TZ WIN-1): no light when off, half light while connecting.
    const trayStates = {
      'off': Color(0xFF3A3760),
      'connecting': Color(0xFF8A6A2E),
      'on': amber,
    };
    for (final e in trayStates.entries) {
      final tray = await Future.wait(
        [
          16,
          20,
          24,
          32,
          40,
          48,
        ].map((s) async => (s, await icon(s, light: e.value))),
      );
      await write('assets/tray/${e.key}.ico', buildIco(tray));
    }

    // macOS AppIcon.appiconset (Apple HIG: ~9% transparent margin so the squircle matches Dock size).
    for (final s in [16, 32, 64, 128, 256, 512, 1024]) {
      await write(
        'macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_$s.png',
        await render(s, s, (c) {
          final pad = s <= 32 ? 0.0 : s * 0.09;
          final inner = s - pad * 2;
          c.save();
          c.translate(pad, pad);
          paintMark(c, inner, small: s <= 32);
          c.restore();
        }),
      );
    }

    // Inno Setup "modern" wizard images, 100% and 200%.
    for (final (scale, suffix) in [(1, ''), (2, '@2x')]) {
      await write(
        '../installer/windows/wizard$suffix.png',
        await render(164 * scale, 314 * scale, (c) {
          c.drawRect(
            Rect.fromLTWH(0, 0, 164.0 * scale, 314.0 * scale),
            Paint()..color = indigo,
          );
          c.save();
          c.translate(22.0 * scale, 97.0 * scale);
          paintMark(c, 120.0 * scale, tile: false);
          c.restore();
        }),
      );
      await write(
        '../installer/windows/wizard-small$suffix.png',
        await icon(55 * scale),
      );
    }
  });
}
