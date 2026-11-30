import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/vpn.dart';
import '../l10n/l10n.dart';

String formatSpeed(int bytesPerSecond, L t) {
  if (bytesPerSecond < 1024) return t.bytesPerSec('$bytesPerSecond');
  if (bytesPerSecond < 1024 * 1024) {
    return t.kbPerSec('${(bytesPerSecond / 1024).round()}');
  }
  return t.mbPerSec((bytesPerSecond / (1024 * 1024)).toStringAsFixed(1));
}

String formatDuration(Duration d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
}

String formatTime(DateTime t) {
  String two(int n) => n.toString().padLeft(2, '0');
  final now = DateTime.now();
  final sameDay =
      t.year == now.year && t.month == now.month && t.day == now.day;
  final time = '${two(t.hour)}:${two(t.minute)}';
  return sameDay ? time : '${two(t.day)}.${two(t.month)} $time';
}

/// "Осталось 12.3 ГБ · до 31.12.2026", or null without limits (MVP-TZ SUB-3).
String? formatSubInfo(SubInfo? info, L t) {
  if (info == null || !info.hasLimits) return null;
  final parts = <String>[];
  if (info.total > 0) {
    final left = (info.total - info.upload - info.download).clamp(
      0,
      info.total,
    );
    parts.add(t.subLeftGb((left / (1 << 30)).toStringAsFixed(1)));
  }
  if (info.expire > 0) {
    final d = DateTime.fromMillisecondsSinceEpoch(info.expire * 1000);
    String two(int n) => n.toString().padLeft(2, '0');
    parts.add(t.subUntil('${two(d.day)}.${two(d.month)}.${d.year}'));
  }
  return parts.join(' · ');
}

/// Ping label and color per MVP-TZ MAIN-3: < 300 green, < 800 orange (amber is the brand accent), else red.
(String, Color?) pingLabel(PingResult? r, ColorScheme scheme, L t) {
  if (r == null) return ('—', null);
  final d = r.delayMs;
  if (d == null) return (t.noAnswer, scheme.error);
  final color = d < 300
      ? Colors.green.shade400
      : d < 800
      ? Colors.orange.shade400
      : Colors.red.shade400;
  return (t.ms('$d'), color);
}
