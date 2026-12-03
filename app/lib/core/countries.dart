final _flag = RegExp(r'^([\u{1F1E6}-\u{1F1FF}]{2})\s*', unicode: true);

/// Splits "🇫🇷 Reality" into ("🇫🇷", "FR", "Reality"); no flag -> null.
(String flag, String code, String rest)? splitFlag(String remark) {
  final m = _flag.firstMatch(remark);
  if (m == null) return null;
  final flag = m.group(1)!;
  final code = String.fromCharCodes(flag.runes.map((r) => r - 0x1F1E6 + 0x41));
  return (flag, code, remark.substring(m.end).trim());
}
