import '../l10n/l10n.dart';
import 'countries.dart';

/// Parsed `Subscription-Userinfo` header.
class SubInfo {
  const SubInfo({
    this.upload = 0,
    this.download = 0,
    this.total = 0,
    this.expire = 0,
  });

  final int upload, download, total;

  /// Unix seconds; 0 = never.
  final int expire;

  bool get hasLimits => total > 0 || expire > 0;

  bool get isDepleted =>
      (total > 0 && upload + download >= total) ||
      (expire > 0 &&
          DateTime.now().millisecondsSinceEpoch >= expire * 1000);

  static SubInfo? parse(String? header) {
    if (header == null || header.isEmpty) return null;
    final v = <String, int>{};
    for (final part in header.split(';')) {
      final kv = part.split('=');
      if (kv.length == 2) v[kv[0].trim()] = int.tryParse(kv[1].trim()) ?? 0;
    }
    return SubInfo(
      upload: v['upload'] ?? 0,
      download: v['download'] ?? 0,
      total: v['total'] ?? 0,
      expire: v['expire'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'upload': upload,
    'download': download,
    'total': total,
    'expire': expire,
  };

  static SubInfo fromJson(Map<String, dynamic> j) => SubInfo(
    upload: j['upload'] as int? ?? 0,
    download: j['download'] as int? ?? 0,
    total: j['total'] as int? ?? 0,
    expire: j['expire'] as int? ?? 0,
  );
}

/// A subscription URL, or a pasted share link (then [isLink] and nothing is fetched).
class Subscription {
  Subscription({
    required this.id,
    required this.source,
    this.title,
    this.customTitle,
    this.updatedAt,
    this.intervalHours = defaultIntervalHours,
    this.info,
    this.routing,
    this.lazeykaRouting,
    this.outbounds = const [],
    this.lastError,
  });

  static const defaultIntervalHours = 12;

  final String id;
  String source;
  String? title;
  String? customTitle;
  DateTime? updatedAt;
  int intervalHours;
  SubInfo? info;

  /// Raw `Routing` (Happ) and `Lazeyka-Routing` headers, used from M2.
  String? routing;
  String? lazeykaRouting;

  List<Map<String, dynamic>> outbounds;

  /// Last failed refresh; the previous [outbounds] stay usable.
  String? lastError;

  bool get isLink =>
      !source.startsWith('http://') && !source.startsWith('https://');

  String get displayTitle {
    if (customTitle != null && customTitle!.isNotEmpty) return customTitle!;
    if (title != null && title!.isNotEmpty) return title!;
    if (isLink) {
      return outbounds.isNotEmpty
          ? (outbounds.first['tag'] as String? ?? tr.keyName)
          : tr.keyName;
    }
    return Uri.tryParse(source)?.host ?? source;
  }

  bool get isDue =>
      !isLink &&
      (updatedAt == null ||
          DateTime.now().difference(updatedAt!) >
              Duration(hours: intervalHours));

  Map<String, dynamic> toJson() => {
    'id': id,
    'source': source,
    'title': title,
    'customTitle': customTitle,
    'updatedAt': updatedAt?.millisecondsSinceEpoch,
    'intervalHours': intervalHours,
    'info': info?.toJson(),
    'routing': routing,
    'lazeykaRouting': lazeykaRouting,
    'outbounds': outbounds,
    'lastError': lastError,
  };

  static Subscription fromJson(Map<String, dynamic> j) => Subscription(
    id: j['id'] as String,
    source: j['source'] as String,
    title: j['title'] as String?,
    customTitle: j['customTitle'] as String?,
    updatedAt: j['updatedAt'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(j['updatedAt'] as int),
    intervalHours: j['intervalHours'] as int? ?? defaultIntervalHours,
    info: j['info'] == null
        ? null
        : SubInfo.fromJson((j['info'] as Map).cast<String, dynamic>()),
    routing: j['routing'] as String?,
    lazeykaRouting: j['lazeykaRouting'] as String?,
    outbounds: [
      for (final o in j['outbounds'] as List? ?? const [])
        (o as Map).cast<String, dynamic>(),
    ],
    lastError: j['lastError'] as String?,
  );
}

/// One inbound of a server: an outbound from the subscription plus display data.
class Inbound {
  Inbound(this.outbound, this.name);

  final Map<String, dynamic> outbound;
  final String name;

  String get tag => outbound['tag'] as String? ?? name;

  /// Short uppercase badge for the vertical protocol strip (e.g. VLESS, HY2, AWG).
  String get protocolBadge => switch (outbound['protocol']) {
    'wireguard' =>
      (outbound['settings'] as Map?)?['jc'] != null ? 'AWG' : 'WG',
    'hysteria' => 'HY2',
    'vless' => 'VLESS',
    'vmess' => 'VMESS',
    'shadowsocks' => 'SS',
    'trojan' => 'TROJAN',
    final p => '$p'.toUpperCase(),
  };

  String get transport {
    final stream =
        outbound['streamSettings'] as Map<String, dynamic>? ?? const {};
    final protocol = switch (outbound['protocol']) {
      'wireguard' =>
        (outbound['settings'] as Map?)?['jc'] != null
            ? 'AmneziaWG'
            : 'WireGuard',
      'hysteria' => 'Hysteria2',
      'vless' => 'VLESS',
      'vmess' => 'VMess',
      'shadowsocks' => 'Shadowsocks',
      'trojan' => 'Trojan',
      final p => '$p',
    };
    final net = switch (stream['network']) {
      'xhttp' => 'XHTTP',
      'ws' => 'WS',
      'raw' || 'tcp' => 'TCP',
      'grpc' => 'gRPC',
      'httpupgrade' => 'HTTPUpgrade',
      _ => null,
    };
    final sec = switch (stream['security']) {
      'reality' => 'Reality',
      'tls' => 'TLS',
      _ => null,
    };
    return [
      protocol,
      if (protocol != 'Hysteria2' && outbound['protocol'] != 'wireguard') net,
      if (protocol != 'Hysteria2' && outbound['protocol'] != 'wireguard') sec,
    ].whereType<String>().join(' · ');
  }
}

/// Flat list entry representing one inbound from a subscription.
class Server {
  Server({
    required this.key,
    required this.flag,
    required this.name,
    required this.subscriptionId,
    required this.inbounds,
  });

  /// Unique within the app: `<subscriptionId>/<index>|<tag>`.
  final String key;
  final String flag;
  final String name;
  final String subscriptionId;
  final List<Inbound> inbounds;

  Inbound get inbound => inbounds.first;

  /// Avoids doubling the emoji when [name] already starts with [flag].
  String get displayLabel => name.startsWith(flag) ? name : '$flag $name';

  static List<Server> group(Subscription sub, {required bool ru}) {
    final list = <Server>[];
    for (var i = 0; i < sub.outbounds.length; i++) {
      final o = sub.outbounds[i];
      final remark = (o['tag'] as String? ?? '').trim();
      final split = splitFlag(remark);
      final flag = split?.$1 ?? '🌐';
      final name = remark.isNotEmpty
          ? remark
          : (o['settings'] as Map?)?['address'] as String? ??
              '${tr.keyName} ${i + 1}';
      list.add(
        Server(
          key: '${sub.id}/$i|$name',
          flag: flag,
          name: name,
          subscriptionId: sub.id,
          inbounds: [Inbound(o, name)],
        ),
      );
    }
    return list;
  }
}

/// What the user picked: a server in "Авто" mode ([inboundTag] == null) or one inbound.
class Selection {
  const Selection(this.serverKey, [this.inboundTag]);

  final String serverKey;
  final String? inboundTag;

  Map<String, dynamic> toJson() => {'server': serverKey, 'inbound': inboundTag};

  static Selection? fromJson(Map<String, dynamic>? j) =>
      j == null || j['server'] == null
      ? null
      : Selection(j['server'] as String, j['inbound'] as String?);
}
