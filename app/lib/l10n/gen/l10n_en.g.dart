// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'l10n.g.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class LEn extends L {
  LEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Lazeyka';

  @override
  String get refreshSubs => 'Update subscriptions';

  @override
  String get routing => 'Routing';

  @override
  String get settings => 'Settings';

  @override
  String subsRefreshFailed(int count) {
    return 'Some subscriptions failed to update ($count). Servers were kept.';
  }

  @override
  String get noServers => 'No servers yet';

  @override
  String get noServersHint =>
      'Add a subscription link, key (vless://, hy2://, vpn://) or JSON';

  @override
  String get addSubscription => 'Add subscription';

  @override
  String get subAdded => 'Source added';

  @override
  String get subUpdated => 'Subscription updated';

  @override
  String get setupRouting => 'Routing settings';

  @override
  String get servers => 'Servers';

  @override
  String get checkAll => 'Check all';

  @override
  String get netOpen => 'Unrestricted internet';

  @override
  String get netOpenHint => 'Foreign sites respond directly.';

  @override
  String get netWhitelist => 'Whitelists';

  @override
  String get netWhitelistHint =>
      'Your carrier only lets approved sites through. VPN servers abroad are unreachable right now — connect to Wi-Fi.';

  @override
  String get netUnknown => 'Couldn\'t check network';

  @override
  String get netUnknownHint =>
      'Even Russian sites don\'t respond: no network, or the Wi-Fi sign-in page is waiting.';

  @override
  String get netChecking => 'Checking network…';

  @override
  String get netCheckingHint => 'Checking whether whitelists are on.';

  @override
  String get checkAgain => 'Check again';

  @override
  String get gotIt => 'Got it';

  @override
  String get blockedPlate => 'Internet blocked: the VPN dropped';

  @override
  String get reconnect => 'Reconnect';

  @override
  String get disableProtection => 'Turn off protection';

  @override
  String get connect => 'Connect';

  @override
  String get disconnect => 'Disconnect';

  @override
  String get cancelConnect => 'Cancel';

  @override
  String get stateDisconnected => 'Disconnected';

  @override
  String get stateConnecting => 'Connecting…';

  @override
  String get stateConnected => 'Connected';

  @override
  String stateConnectedFor(String duration) {
    return 'Connected · $duration';
  }

  @override
  String stateError(String error) {
    return 'Error: $error';
  }

  @override
  String get errorUnknown => 'unknown';

  @override
  String get stateBlocked => 'Internet blocked';

  @override
  String get auto => 'Auto';

  @override
  String get check => 'Check';

  @override
  String get serverNotResponding =>
      'The server isn\'t responding — try another inbound';

  @override
  String get siteAlreadyListed => 'This site is already on the list';

  @override
  String get serviceNotRunning =>
      'the Lazeyka service isn\'t running — reinstall the app';

  @override
  String get errNoConnection => 'can\'t reach the subscription server';

  @override
  String get errTls => 'secure connection error';

  @override
  String errHttpCode(int code) {
    return 'the subscription returned code $code';
  }

  @override
  String get errNoServersInLink => 'no supported servers in the link';

  @override
  String get errMacAdminCancelled => 'administrator authorization cancelled';

  @override
  String get errMacCoreMissing =>
      'Lazeyka core binary not found — reinstall the app';

  @override
  String get errMacCoreStart => 'failed to start Lazeyka core';

  @override
  String get keyName => 'Key';

  @override
  String get modeFromSubscription => 'From subscription';

  @override
  String get serviceGosuslugi => 'Gosuslugi';

  @override
  String get serviceBanks => 'Russian banks';

  @override
  String get serviceYandex => 'Yandex';

  @override
  String get siteEmpty => 'Enter a site or an IP';

  @override
  String get siteNoHost => 'Couldn\'t find a site address in the link';

  @override
  String get siteBadMask => 'Invalid subnet mask';

  @override
  String get siteInvalid => 'That doesn\'t look like a site address';

  @override
  String get ruleLocal => 'Local network';

  @override
  String ruleVpn(String name) {
    return '$name → VPN';
  }

  @override
  String ruleDirect(String name) {
    return '$name → direct';
  }

  @override
  String ruleBlock(String name) {
    return '$name → blocked';
  }

  @override
  String get ruleAds => 'Ads';

  @override
  String ruleMode(String name) {
    return 'Mode “$name”';
  }

  @override
  String get ruleRuInsideOnly => 'Russia: works only from Russia';

  @override
  String get ruleRuBlocked => 'Russia: blocked';

  @override
  String get ruleRest => 'Everything else';

  @override
  String get mySites => 'My sites';

  @override
  String get mode => 'Mode';

  @override
  String get modeHintBlocked => 'Only blocked sites via VPN, the rest direct';

  @override
  String get modeHintNonRu => 'Only Russian sites go direct';

  @override
  String get modeHintAll => 'All traffic via VPN';

  @override
  String get modeHintWhitelist =>
      'Only your sites and services via VPN, everything else direct';

  @override
  String get modeHintProxyDefault => 'Via VPN by default';

  @override
  String get modeHintDirectDefault => 'Direct by default';

  @override
  String get fineTuning => 'Fine-tuning';

  @override
  String get fineTuningHint => 'Services, your sites, ads and system rules';

  @override
  String fineTuningActive(int count) {
    return 'Custom overrides: $count';
  }

  @override
  String get rules => 'Rules';

  @override
  String get countryRules => 'Rules for Russia';

  @override
  String get countryRulesHint =>
      'Blocked sites via VPN, Russia-only sites (banks, Gosuslugi) direct';

  @override
  String get countryRulesOffInAll => 'Inactive in “Everything via VPN” mode';

  @override
  String get countryRulesOffInWhitelist => 'Inactive in “Selected only” mode';

  @override
  String get blockAds => 'Block ads';

  @override
  String get blockAdsHint => 'Ad domains and trackers are blocked';

  @override
  String get bypassBittorrent => 'Torrents direct';

  @override
  String get bypassBittorrentHint =>
      'BitTorrent bypasses the VPN at full speed';

  @override
  String get blockQuic => 'Block QUIC (UDP 443)';

  @override
  String get blockQuicHint => 'Helps YouTube and websites load without stalls';

  @override
  String get directLan => 'Local network direct';

  @override
  String get directLanHint => 'Router, printers and home devices';

  @override
  String get services => 'Services';

  @override
  String get checkHeader => 'Check';

  @override
  String get geoHeader => 'Databases';

  @override
  String get geoLists => 'Site and address lists';

  @override
  String get geoBuiltin => 'built into the app';

  @override
  String geoUpdatedAt(String time) {
    return 'updated $time';
  }

  @override
  String get geoUpdated => 'Databases updated';

  @override
  String get geoUpdateFailed => 'Couldn\'t update the databases';

  @override
  String get update => 'Update';

  @override
  String get resetRouting => 'Reset routing settings';

  @override
  String get resetRoutingTitle => 'Reset settings?';

  @override
  String get resetRoutingBody =>
      'Mode, rule toggles, services and “My sites” will return to defaults.';

  @override
  String get cancel => 'Cancel';

  @override
  String get reset => 'Reset';

  @override
  String get save => 'Save';

  @override
  String get undo => 'Undo';

  @override
  String get rename => 'Rename';

  @override
  String get renameSubTitle => 'Name';

  @override
  String siteRemoved(String site) {
    return 'Removed $site';
  }

  @override
  String get routeToVpn => 'Route via VPN';

  @override
  String get routeDirect => 'Route direct';

  @override
  String get directShort => 'Direct';

  @override
  String get alwaysVpn => 'Always via VPN';

  @override
  String get alwaysDirect => 'Always direct';

  @override
  String get siteHint => 'example.com, a link or an IP';

  @override
  String get add => 'Add';

  @override
  String get emptyList => 'empty';

  @override
  String get goesVpn => 'via VPN';

  @override
  String get goesBlocked => 'blocked';

  @override
  String get goesDirect => 'direct';

  @override
  String explainResult(String where, String rule) {
    return 'Goes $where\nRule: $rule';
  }

  @override
  String get explainHint => 'Where will a site go? E.g. youtube.com';

  @override
  String get subscriptions => 'Subscriptions';

  @override
  String get connectionMethod => 'Connection method';

  @override
  String get systemProxyHint => 'System proxy: only apps that support it';

  @override
  String get tunHint => 'TUN: all of the computer\'s traffic';

  @override
  String get tunHintMac => 'TUN: all Mac traffic (asks for admin password)';

  @override
  String get proxy => 'Proxy';

  @override
  String get splitTunneling => 'Split tunneling';

  @override
  String get splitOffShort => 'off';

  @override
  String splitExcludeCount(int count) {
    return 'all except selected ($count)';
  }

  @override
  String splitIncludeCount(int count) {
    return 'only selected ($count)';
  }

  @override
  String get splitWindowsHint =>
      'Showing running apps. Launch the app you need and refresh the list';

  @override
  String get splitMacHint =>
      'Showing installed and running apps. Works in TUN mode';

  @override
  String get splitHintProxy => 'Unavailable in system proxy mode';

  @override
  String get splitSelectAtLeastOne => 'Select at least one app';

  @override
  String get killSwitchHintProxy => 'Unavailable in system proxy mode';

  @override
  String get killSwitchHint =>
      'If the VPN drops, block the internet until it reconnects';

  @override
  String get fullProtection => 'Full Android protection';

  @override
  String get fullProtectionHint =>
      'Protects even when the app is unloaded: turn on “Always-on VPN” and “Block connections without VPN” for Lazeyka';

  @override
  String get theme => 'Theme';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get language => 'Language';

  @override
  String get sendLogs => 'Send logs';

  @override
  String get sendLogsHint => 'Keys and subscription addresses are hidden';

  @override
  String get logsSaved => 'Logs saved to file';

  @override
  String get copied => 'Copied to clipboard';

  @override
  String get version => 'Version';

  @override
  String get advanced => 'Advanced';

  @override
  String get logs => 'Logs';

  @override
  String get xrayConfig => 'Final Xray config';

  @override
  String get viewOnly => 'View only';

  @override
  String get xrayConfigTitle => 'Xray config';

  @override
  String get noServerSelected => 'No server selected';

  @override
  String get splitOff => 'Off';

  @override
  String get splitOffHint => 'All apps via VPN';

  @override
  String get splitExclude => 'All except selected';

  @override
  String get splitInclude => 'Only selected';

  @override
  String get searchApp => 'Search apps';

  @override
  String get copy => 'Copy';

  @override
  String get share => 'Share';

  @override
  String get emptyText => 'Empty';

  @override
  String addFailed(String error) {
    return 'Couldn\'t add: $error';
  }

  @override
  String get sourceHint => 'https://…, vless:// / hy2:// / vpn:// key or JSON';

  @override
  String get paste => 'Paste';

  @override
  String get loading => 'Loading…';

  @override
  String get deleteSubTitle => 'Delete subscription?';

  @override
  String deleteSubBody(String name) {
    return '“$name” and all its servers will be removed from the list.';
  }

  @override
  String get delete => 'Delete';

  @override
  String get noSubs => 'No subscriptions';

  @override
  String updateFailed(String error) {
    return 'Couldn\'t update: $error';
  }

  @override
  String serversCount(int count) {
    return '$count servers';
  }

  @override
  String updatedAt(String time) {
    return 'updated $time';
  }

  @override
  String everyHours(int hours) {
    return 'every $hours h';
  }

  @override
  String bytesPerSec(String value) {
    return '$value B/s';
  }

  @override
  String kbPerSec(String value) {
    return '$value KB/s';
  }

  @override
  String mbPerSec(String value) {
    return '$value MB/s';
  }

  @override
  String subLeftGb(String value) {
    return '$value GB left';
  }

  @override
  String subUntil(String date) {
    return 'until $date';
  }

  @override
  String get noAnswer => 'no response';

  @override
  String ms(String value) {
    return '$value ms';
  }

  @override
  String appUpdateAvailable(String version) {
    return 'Version $version is available';
  }

  @override
  String get appUpdateRequired => 'This version is outdated, please update';

  @override
  String get appUpdateInstall => 'Update';

  @override
  String get appUpdateLater => 'Later';

  @override
  String appUpdateDownloading(int percent) {
    return 'Downloading $percent%';
  }

  @override
  String get appUpdateFailed => 'Couldn\'t download the update';

  @override
  String get appUpdateBadFile => 'The update file is corrupted, try again';

  @override
  String get appUpdateCheck => 'Check for updates';

  @override
  String get appUpdateLatest => 'You have the latest version';

  @override
  String get appUpdateAllowInstall =>
      'Allow installs from Lazeyka, then tap Update again';

  @override
  String get appUpdateCheckFailed => 'Couldn\'t check for updates';

  @override
  String get appUpdateCancelled => 'Installation cancelled';

  @override
  String get appUpdateMacOpened =>
      'Disk image opened in Finder — drag Lazeyka to Applications';

  @override
  String get scanQr => 'Scan QR code';

  @override
  String get scanQrFailed => 'Couldn\'t open the QR scanner';

  @override
  String get appUpdateAllowInstallTv =>
      'Turn on Lazeyka in the \"Install unknown apps\" list. Android will close Lazeyka: open it again and press Update';

  @override
  String get tvSettingsHint =>
      'Per-site and advanced rules are available on phone and desktop';

  @override
  String get tvPageTitle => 'Subscription for Lazeyka on your TV';

  @override
  String get tvPageField => 'Subscription link';

  @override
  String get tvPageSend => 'Send';

  @override
  String get tvPageDone => 'Done';

  @override
  String get tvPageDoneHint =>
      'The subscription is on your TV. You can close this page.';

  @override
  String get tvPageWrongKey =>
      'This link has expired. Scan the QR code on the TV again.';

  @override
  String get tvImportTitle => 'Add a subscription from your phone';

  @override
  String get tvImportStep1 => 'Point your phone\'s camera at the QR code';

  @override
  String get tvImportStep2 => 'Paste the subscription link and tap Send';

  @override
  String get tvImportStep3 =>
      'Or in Lazeyka on your phone: subscription → ⋮ → Send to TV';

  @override
  String get tvImportNote =>
      'The phone and the TV must be on the same Wi-Fi. The link travels over your home network unencrypted.';

  @override
  String get tvImportManual => 'Type it in';

  @override
  String get tvImportNoNetwork =>
      'The TV isn\'t on a home network. Connect Wi-Fi or a cable.';

  @override
  String get tvImportExpired => 'The code has expired';

  @override
  String get tvImportRestart => 'Show a new code';

  @override
  String get sendToTv => 'Send to TV';

  @override
  String get sentToTv => 'Subscription sent to the TV';

  @override
  String get notTvQr => 'This isn\'t a QR code from Lazeyka on a TV';

  @override
  String get netWhitelistNotif => 'Whitelists are on';

  @override
  String get trayOpen => 'Open Lazeyka';

  @override
  String get getSubInBot => 'Get a subscription in the bot';

  @override
  String get trayQuit => 'Quit';

  @override
  String get autostart => 'Start with Windows';

  @override
  String get autostartHint =>
      'Lazeyka waits in the tray and doesn\'t turn the VPN on by itself';

  @override
  String get autostartMac => 'Open at login';

  @override
  String get autostartHintMac =>
      'Lazeyka waits in the menu bar and doesn\'t turn the VPN on';

  @override
  String sendToTvFailed(String error) {
    return 'Couldn\'t send: $error';
  }
}
