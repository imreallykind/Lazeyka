/// Country names for server groups, keyed by ISO code from the flag emoji.
const _names = <String, (String ru, String en)>{
  'AM': ('Армения', 'Armenia'),
  'AT': ('Австрия', 'Austria'),
  'BG': ('Болгария', 'Bulgaria'),
  'CA': ('Канада', 'Canada'),
  'CH': ('Швейцария', 'Switzerland'),
  'CZ': ('Чехия', 'Czechia'),
  'DE': ('Германия', 'Germany'),
  'EE': ('Эстония', 'Estonia'),
  'ES': ('Испания', 'Spain'),
  'FI': ('Финляндия', 'Finland'),
  'FR': ('Франция', 'France'),
  'GB': ('Великобритания', 'United Kingdom'),
  'GE': ('Грузия', 'Georgia'),
  'HK': ('Гонконг', 'Hong Kong'),
  'IT': ('Италия', 'Italy'),
  'JP': ('Япония', 'Japan'),
  'KZ': ('Казахстан', 'Kazakhstan'),
  'LT': ('Литва', 'Lithuania'),
  'LV': ('Латвия', 'Latvia'),
  'MD': ('Молдова', 'Moldova'),
  'MK': ('Македония', 'North Macedonia'),
  'NL': ('Нидерланды', 'Netherlands'),
  'NO': ('Норвегия', 'Norway'),
  'PL': ('Польша', 'Poland'),
  'RO': ('Румыния', 'Romania'),
  'RS': ('Сербия', 'Serbia'),
  'RU': ('Россия', 'Russia'),
  'SE': ('Швеция', 'Sweden'),
  'SG': ('Сингапур', 'Singapore'),
  'TR': ('Турция', 'Turkey'),
  'UA': ('Украина', 'Ukraine'),
  'US': ('США', 'United States'),
};

final _flag = RegExp(r'^([\u{1F1E6}-\u{1F1FF}]{2})\s*', unicode: true);

/// Splits "🇫🇷 Reality" into ("🇫🇷", "FR", "Reality"); no flag -> null.
(String flag, String code, String rest)? splitFlag(String remark) {
  final m = _flag.firstMatch(remark);
  if (m == null) return null;
  final flag = m.group(1)!;
  final code = String.fromCharCodes(flag.runes.map((r) => r - 0x1F1E6 + 0x41));
  return (flag, code, remark.substring(m.end).trim());
}

String countryName(String code, {required bool ru}) {
  final n = _names[code];
  if (n == null) return code;
  return ru ? n.$1 : n.$2;
}
