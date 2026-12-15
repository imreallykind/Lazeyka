import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'l10n_en.g.dart';
import 'l10n_ru.g.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of L
/// returned by `L.of(context)`.
///
/// Applications need to include `L.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/l10n.g.dart';
///
/// return MaterialApp(
///   localizationsDelegates: L.localizationsDelegates,
///   supportedLocales: L.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the L.supportedLocales
/// property.
abstract class L {
  L(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static L of(BuildContext context) {
    return Localizations.of<L>(context, L)!;
  }

  static const LocalizationsDelegate<L> delegate = _LDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ru'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In ru, this message translates to:
  /// **'Лазейка'**
  String get appTitle;

  /// No description provided for @refreshSubs.
  ///
  /// In ru, this message translates to:
  /// **'Обновить подписки'**
  String get refreshSubs;

  /// No description provided for @routing.
  ///
  /// In ru, this message translates to:
  /// **'Маршрутизация'**
  String get routing;

  /// No description provided for @settings.
  ///
  /// In ru, this message translates to:
  /// **'Настройки'**
  String get settings;

  /// No description provided for @subsRefreshFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не все подписки обновились ({count}). Серверы остались прежними.'**
  String subsRefreshFailed(int count);

  /// No description provided for @noServers.
  ///
  /// In ru, this message translates to:
  /// **'Серверов пока нет'**
  String get noServers;

  /// No description provided for @noServersHint.
  ///
  /// In ru, this message translates to:
  /// **'Добавьте ссылку подписки, ключ (vless://, hy2://, vpn://) или JSON'**
  String get noServersHint;

  /// No description provided for @addSubscription.
  ///
  /// In ru, this message translates to:
  /// **'Добавить подписку'**
  String get addSubscription;

  /// No description provided for @subAdded.
  ///
  /// In ru, this message translates to:
  /// **'Источник добавлен'**
  String get subAdded;

  /// No description provided for @subUpdated.
  ///
  /// In ru, this message translates to:
  /// **'Подписка обновлена'**
  String get subUpdated;

  /// No description provided for @setupRouting.
  ///
  /// In ru, this message translates to:
  /// **'Настроить маршрутизацию'**
  String get setupRouting;

  /// No description provided for @servers.
  ///
  /// In ru, this message translates to:
  /// **'Серверы'**
  String get servers;

  /// No description provided for @checkAll.
  ///
  /// In ru, this message translates to:
  /// **'Проверить всё'**
  String get checkAll;

  /// No description provided for @netOpen.
  ///
  /// In ru, this message translates to:
  /// **'Интернет без ограничений'**
  String get netOpen;

  /// No description provided for @netOpenHint.
  ///
  /// In ru, this message translates to:
  /// **'Зарубежные сайты отвечают напрямую.'**
  String get netOpenHint;

  /// No description provided for @netWhitelist.
  ///
  /// In ru, this message translates to:
  /// **'Белые списки'**
  String get netWhitelist;

  /// No description provided for @netWhitelistHint.
  ///
  /// In ru, this message translates to:
  /// **'Оператор пропускает только разрешённые сайты. VPN-серверы за рубежом сейчас недоступны — подключитесь к Wi-Fi.'**
  String get netWhitelistHint;

  /// No description provided for @netUnknown.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось определить сеть'**
  String get netUnknown;

  /// No description provided for @netUnknownHint.
  ///
  /// In ru, this message translates to:
  /// **'Не отвечают даже российские сайты: нет сети или нужно войти на странице Wi-Fi.'**
  String get netUnknownHint;

  /// No description provided for @netChecking.
  ///
  /// In ru, this message translates to:
  /// **'Проверка сети…'**
  String get netChecking;

  /// No description provided for @netCheckingHint.
  ///
  /// In ru, this message translates to:
  /// **'Проверяем, работают ли белые списки.'**
  String get netCheckingHint;

  /// No description provided for @checkAgain.
  ///
  /// In ru, this message translates to:
  /// **'Проверить ещё раз'**
  String get checkAgain;

  /// No description provided for @gotIt.
  ///
  /// In ru, this message translates to:
  /// **'Понятно'**
  String get gotIt;

  /// No description provided for @blockedPlate.
  ///
  /// In ru, this message translates to:
  /// **'Интернет заблокирован: VPN отключился'**
  String get blockedPlate;

  /// No description provided for @reconnect.
  ///
  /// In ru, this message translates to:
  /// **'Переподключить'**
  String get reconnect;

  /// No description provided for @disableProtection.
  ///
  /// In ru, this message translates to:
  /// **'Выключить защиту'**
  String get disableProtection;

  /// No description provided for @connect.
  ///
  /// In ru, this message translates to:
  /// **'Подключить'**
  String get connect;

  /// No description provided for @disconnect.
  ///
  /// In ru, this message translates to:
  /// **'Отключить'**
  String get disconnect;

  /// No description provided for @cancelConnect.
  ///
  /// In ru, this message translates to:
  /// **'Отменить'**
  String get cancelConnect;

  /// No description provided for @stateDisconnected.
  ///
  /// In ru, this message translates to:
  /// **'Отключено'**
  String get stateDisconnected;

  /// No description provided for @stateConnecting.
  ///
  /// In ru, this message translates to:
  /// **'Подключение…'**
  String get stateConnecting;

  /// No description provided for @stateConnected.
  ///
  /// In ru, this message translates to:
  /// **'Подключено'**
  String get stateConnected;

  /// No description provided for @stateConnectedFor.
  ///
  /// In ru, this message translates to:
  /// **'Подключено · {duration}'**
  String stateConnectedFor(String duration);

  /// No description provided for @stateError.
  ///
  /// In ru, this message translates to:
  /// **'Ошибка: {error}'**
  String stateError(String error);

  /// No description provided for @errorUnknown.
  ///
  /// In ru, this message translates to:
  /// **'неизвестно'**
  String get errorUnknown;

  /// No description provided for @stateBlocked.
  ///
  /// In ru, this message translates to:
  /// **'Интернет заблокирован'**
  String get stateBlocked;

  /// No description provided for @auto.
  ///
  /// In ru, this message translates to:
  /// **'Авто'**
  String get auto;

  /// No description provided for @check.
  ///
  /// In ru, this message translates to:
  /// **'Проверить'**
  String get check;

  /// No description provided for @serverNotResponding.
  ///
  /// In ru, this message translates to:
  /// **'Сервер не отвечает — попробуйте другой инбаунд'**
  String get serverNotResponding;

  /// No description provided for @siteAlreadyListed.
  ///
  /// In ru, this message translates to:
  /// **'Этот сайт уже в списке'**
  String get siteAlreadyListed;

  /// No description provided for @serviceNotRunning.
  ///
  /// In ru, this message translates to:
  /// **'служба Лазейки не запущена — переустановите приложение'**
  String get serviceNotRunning;

  /// No description provided for @errNoConnection.
  ///
  /// In ru, this message translates to:
  /// **'нет связи с сервером подписки'**
  String get errNoConnection;

  /// No description provided for @errTls.
  ///
  /// In ru, this message translates to:
  /// **'ошибка защищённого соединения'**
  String get errTls;

  /// No description provided for @errHttpCode.
  ///
  /// In ru, this message translates to:
  /// **'подписка ответила кодом {code}'**
  String errHttpCode(int code);

  /// No description provided for @errNoServersInLink.
  ///
  /// In ru, this message translates to:
  /// **'в ссылке нет поддерживаемых серверов'**
  String get errNoServersInLink;

  /// No description provided for @errMacAdminCancelled.
  ///
  /// In ru, this message translates to:
  /// **'ввод пароля администратора отменён'**
  String get errMacAdminCancelled;

  /// No description provided for @errMacCoreMissing.
  ///
  /// In ru, this message translates to:
  /// **'ядро Лазейки не найдено — переустановите приложение'**
  String get errMacCoreMissing;

  /// No description provided for @errMacCoreStart.
  ///
  /// In ru, this message translates to:
  /// **'не удалось запустить ядро Лазейки'**
  String get errMacCoreStart;

  /// No description provided for @keyName.
  ///
  /// In ru, this message translates to:
  /// **'Ключ'**
  String get keyName;

  /// No description provided for @modeFromSubscription.
  ///
  /// In ru, this message translates to:
  /// **'Из подписки'**
  String get modeFromSubscription;

  /// No description provided for @serviceGosuslugi.
  ///
  /// In ru, this message translates to:
  /// **'Госуслуги'**
  String get serviceGosuslugi;

  /// No description provided for @serviceBanks.
  ///
  /// In ru, this message translates to:
  /// **'Банки РФ'**
  String get serviceBanks;

  /// No description provided for @serviceYandex.
  ///
  /// In ru, this message translates to:
  /// **'Яндекс'**
  String get serviceYandex;

  /// No description provided for @siteEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Введите сайт или IP'**
  String get siteEmpty;

  /// No description provided for @siteNoHost.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось найти адрес сайта в ссылке'**
  String get siteNoHost;

  /// No description provided for @siteBadMask.
  ///
  /// In ru, this message translates to:
  /// **'Неверная маска подсети'**
  String get siteBadMask;

  /// No description provided for @siteInvalid.
  ///
  /// In ru, this message translates to:
  /// **'Это не похоже на адрес сайта'**
  String get siteInvalid;

  /// No description provided for @ruleLocal.
  ///
  /// In ru, this message translates to:
  /// **'Локальная сеть'**
  String get ruleLocal;

  /// No description provided for @ruleVpn.
  ///
  /// In ru, this message translates to:
  /// **'{name} → VPN'**
  String ruleVpn(String name);

  /// No description provided for @ruleDirect.
  ///
  /// In ru, this message translates to:
  /// **'{name} → напрямую'**
  String ruleDirect(String name);

  /// No description provided for @ruleBlock.
  ///
  /// In ru, this message translates to:
  /// **'{name} → блок'**
  String ruleBlock(String name);

  /// No description provided for @ruleAds.
  ///
  /// In ru, this message translates to:
  /// **'Реклама'**
  String get ruleAds;

  /// No description provided for @ruleMode.
  ///
  /// In ru, this message translates to:
  /// **'Режим «{name}»'**
  String ruleMode(String name);

  /// No description provided for @ruleRuInsideOnly.
  ///
  /// In ru, this message translates to:
  /// **'Россия: работает только из РФ'**
  String get ruleRuInsideOnly;

  /// No description provided for @ruleRuBlocked.
  ///
  /// In ru, this message translates to:
  /// **'Россия: заблокировано'**
  String get ruleRuBlocked;

  /// No description provided for @ruleRest.
  ///
  /// In ru, this message translates to:
  /// **'Остальное'**
  String get ruleRest;

  /// No description provided for @mySites.
  ///
  /// In ru, this message translates to:
  /// **'Мои сайты'**
  String get mySites;

  /// No description provided for @mode.
  ///
  /// In ru, this message translates to:
  /// **'Режим'**
  String get mode;

  /// No description provided for @modeHintBlocked.
  ///
  /// In ru, this message translates to:
  /// **'Через VPN только заблокированное, остальное напрямую'**
  String get modeHintBlocked;

  /// No description provided for @modeHintNonRu.
  ///
  /// In ru, this message translates to:
  /// **'Напрямую только российские сайты'**
  String get modeHintNonRu;

  /// No description provided for @modeHintAll.
  ///
  /// In ru, this message translates to:
  /// **'Весь трафик через VPN'**
  String get modeHintAll;

  /// No description provided for @modeHintWhitelist.
  ///
  /// In ru, this message translates to:
  /// **'Через VPN только ваши сайты и сервисы, остальное напрямую'**
  String get modeHintWhitelist;

  /// No description provided for @modeHintProxyDefault.
  ///
  /// In ru, this message translates to:
  /// **'По умолчанию через VPN'**
  String get modeHintProxyDefault;

  /// No description provided for @modeHintDirectDefault.
  ///
  /// In ru, this message translates to:
  /// **'По умолчанию напрямую'**
  String get modeHintDirectDefault;

  /// No description provided for @fineTuning.
  ///
  /// In ru, this message translates to:
  /// **'Тонкая настройка'**
  String get fineTuning;

  /// No description provided for @fineTuningHint.
  ///
  /// In ru, this message translates to:
  /// **'Сервисы, свои сайты, реклама и системные правила'**
  String get fineTuningHint;

  /// No description provided for @fineTuningActive.
  ///
  /// In ru, this message translates to:
  /// **'Активные правки: {count}'**
  String fineTuningActive(int count);

  /// No description provided for @rules.
  ///
  /// In ru, this message translates to:
  /// **'Правила'**
  String get rules;

  /// No description provided for @countryRules.
  ///
  /// In ru, this message translates to:
  /// **'Правила для России'**
  String get countryRules;

  /// No description provided for @countryRulesHint.
  ///
  /// In ru, this message translates to:
  /// **'Заблокированное — через VPN, сайты «только из РФ» (банки, Госуслуги) — напрямую'**
  String get countryRulesHint;

  /// No description provided for @countryRulesOffInAll.
  ///
  /// In ru, this message translates to:
  /// **'Отключено в режиме «Всё через VPN»'**
  String get countryRulesOffInAll;

  /// No description provided for @countryRulesOffInWhitelist.
  ///
  /// In ru, this message translates to:
  /// **'Отключено в режиме «Только выбранное»'**
  String get countryRulesOffInWhitelist;

  /// No description provided for @blockAds.
  ///
  /// In ru, this message translates to:
  /// **'Блокировать рекламу'**
  String get blockAds;

  /// No description provided for @blockAdsHint.
  ///
  /// In ru, this message translates to:
  /// **'Рекламные домены и трекеры блокируются'**
  String get blockAdsHint;

  /// No description provided for @bypassBittorrent.
  ///
  /// In ru, this message translates to:
  /// **'Торренты напрямую'**
  String get bypassBittorrent;

  /// No description provided for @bypassBittorrentHint.
  ///
  /// In ru, this message translates to:
  /// **'BitTorrent идёт мимо VPN на полной скорости'**
  String get bypassBittorrentHint;

  /// No description provided for @blockQuic.
  ///
  /// In ru, this message translates to:
  /// **'Блокировать QUIC (UDP 443)'**
  String get blockQuic;

  /// No description provided for @blockQuicHint.
  ///
  /// In ru, this message translates to:
  /// **'Ускоряет открытие YouTube и сайтов на некоторых сетях'**
  String get blockQuicHint;

  /// No description provided for @directLan.
  ///
  /// In ru, this message translates to:
  /// **'Локальная сеть напрямую'**
  String get directLan;

  /// No description provided for @directLanHint.
  ///
  /// In ru, this message translates to:
  /// **'Роутер, принтеры и домашние устройства'**
  String get directLanHint;

  /// No description provided for @services.
  ///
  /// In ru, this message translates to:
  /// **'Сервисы'**
  String get services;

  /// No description provided for @checkHeader.
  ///
  /// In ru, this message translates to:
  /// **'Проверка'**
  String get checkHeader;

  /// No description provided for @geoHeader.
  ///
  /// In ru, this message translates to:
  /// **'Базы'**
  String get geoHeader;

  /// No description provided for @geoLists.
  ///
  /// In ru, this message translates to:
  /// **'Списки сайтов и адресов'**
  String get geoLists;

  /// No description provided for @geoBuiltin.
  ///
  /// In ru, this message translates to:
  /// **'встроенные в приложение'**
  String get geoBuiltin;

  /// No description provided for @geoUpdatedAt.
  ///
  /// In ru, this message translates to:
  /// **'обновлены {time}'**
  String geoUpdatedAt(String time);

  /// No description provided for @geoUpdated.
  ///
  /// In ru, this message translates to:
  /// **'Базы обновлены'**
  String get geoUpdated;

  /// No description provided for @geoUpdateFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось обновить базы'**
  String get geoUpdateFailed;

  /// No description provided for @update.
  ///
  /// In ru, this message translates to:
  /// **'Обновить'**
  String get update;

  /// No description provided for @resetRouting.
  ///
  /// In ru, this message translates to:
  /// **'Сбросить настройки маршрутизации'**
  String get resetRouting;

  /// No description provided for @resetRoutingTitle.
  ///
  /// In ru, this message translates to:
  /// **'Сбросить настройки?'**
  String get resetRoutingTitle;

  /// No description provided for @resetRoutingBody.
  ///
  /// In ru, this message translates to:
  /// **'Режим, тумблеры правил, сервисы и «Мои сайты» вернутся к значениям по умолчанию.'**
  String get resetRoutingBody;

  /// No description provided for @cancel.
  ///
  /// In ru, this message translates to:
  /// **'Отмена'**
  String get cancel;

  /// No description provided for @reset.
  ///
  /// In ru, this message translates to:
  /// **'Сбросить'**
  String get reset;

  /// No description provided for @save.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить'**
  String get save;

  /// No description provided for @undo.
  ///
  /// In ru, this message translates to:
  /// **'Отменить'**
  String get undo;

  /// No description provided for @rename.
  ///
  /// In ru, this message translates to:
  /// **'Переименовать'**
  String get rename;

  /// No description provided for @renameSubTitle.
  ///
  /// In ru, this message translates to:
  /// **'Название'**
  String get renameSubTitle;

  /// No description provided for @siteRemoved.
  ///
  /// In ru, this message translates to:
  /// **'Сайт {site} удалён'**
  String siteRemoved(String site);

  /// No description provided for @routeToVpn.
  ///
  /// In ru, this message translates to:
  /// **'Пускать через VPN'**
  String get routeToVpn;

  /// No description provided for @routeDirect.
  ///
  /// In ru, this message translates to:
  /// **'Пускать напрямую'**
  String get routeDirect;

  /// No description provided for @directShort.
  ///
  /// In ru, this message translates to:
  /// **'Прямо'**
  String get directShort;

  /// No description provided for @alwaysVpn.
  ///
  /// In ru, this message translates to:
  /// **'Всегда через VPN'**
  String get alwaysVpn;

  /// No description provided for @alwaysDirect.
  ///
  /// In ru, this message translates to:
  /// **'Всегда напрямую'**
  String get alwaysDirect;

  /// No description provided for @siteHint.
  ///
  /// In ru, this message translates to:
  /// **'example.com, ссылка или IP'**
  String get siteHint;

  /// No description provided for @add.
  ///
  /// In ru, this message translates to:
  /// **'Добавить'**
  String get add;

  /// No description provided for @emptyList.
  ///
  /// In ru, this message translates to:
  /// **'пусто'**
  String get emptyList;

  /// No description provided for @goesVpn.
  ///
  /// In ru, this message translates to:
  /// **'через VPN'**
  String get goesVpn;

  /// No description provided for @goesBlocked.
  ///
  /// In ru, this message translates to:
  /// **'заблокирован'**
  String get goesBlocked;

  /// No description provided for @goesDirect.
  ///
  /// In ru, this message translates to:
  /// **'напрямую'**
  String get goesDirect;

  /// No description provided for @explainResult.
  ///
  /// In ru, this message translates to:
  /// **'Пойдёт {where}\nПравило: {rule}'**
  String explainResult(String where, String rule);

  /// No description provided for @explainHint.
  ///
  /// In ru, this message translates to:
  /// **'Куда пойдёт сайт? Например, youtube.com'**
  String get explainHint;

  /// No description provided for @subscriptions.
  ///
  /// In ru, this message translates to:
  /// **'Подписки'**
  String get subscriptions;

  /// No description provided for @connectionMethod.
  ///
  /// In ru, this message translates to:
  /// **'Способ подключения'**
  String get connectionMethod;

  /// No description provided for @systemProxyHint.
  ///
  /// In ru, this message translates to:
  /// **'Системный прокси: только программы, которые его поддерживают'**
  String get systemProxyHint;

  /// No description provided for @tunHint.
  ///
  /// In ru, this message translates to:
  /// **'TUN: весь трафик компьютера'**
  String get tunHint;

  /// No description provided for @tunHintMac.
  ///
  /// In ru, this message translates to:
  /// **'TUN: весь трафик Mac (спросит пароль администратора)'**
  String get tunHintMac;

  /// No description provided for @proxy.
  ///
  /// In ru, this message translates to:
  /// **'Прокси'**
  String get proxy;

  /// No description provided for @splitTunneling.
  ///
  /// In ru, this message translates to:
  /// **'Раздельное туннелирование'**
  String get splitTunneling;

  /// No description provided for @splitOffShort.
  ///
  /// In ru, this message translates to:
  /// **'выключено'**
  String get splitOffShort;

  /// No description provided for @splitExcludeCount.
  ///
  /// In ru, this message translates to:
  /// **'все, кроме выбранных ({count})'**
  String splitExcludeCount(int count);

  /// No description provided for @splitIncludeCount.
  ///
  /// In ru, this message translates to:
  /// **'только выбранные ({count})'**
  String splitIncludeCount(int count);

  /// No description provided for @splitWindowsHint.
  ///
  /// In ru, this message translates to:
  /// **'Показаны запущенные программы. Откройте нужную программу и обновите список'**
  String get splitWindowsHint;

  /// No description provided for @splitMacHint.
  ///
  /// In ru, this message translates to:
  /// **'Показаны установленные и запущенные приложения. Работает в режиме TUN'**
  String get splitMacHint;

  /// No description provided for @splitHintProxy.
  ///
  /// In ru, this message translates to:
  /// **'Недоступно в режиме системного прокси'**
  String get splitHintProxy;

  /// No description provided for @splitSelectAtLeastOne.
  ///
  /// In ru, this message translates to:
  /// **'Выберите хотя бы одно приложение'**
  String get splitSelectAtLeastOne;

  /// No description provided for @killSwitchHintProxy.
  ///
  /// In ru, this message translates to:
  /// **'Недоступен в режиме системного прокси'**
  String get killSwitchHintProxy;

  /// No description provided for @killSwitchHint.
  ///
  /// In ru, this message translates to:
  /// **'Если VPN упал, блокировать интернет, пока он не переподключится'**
  String get killSwitchHint;

  /// No description provided for @fullProtection.
  ///
  /// In ru, this message translates to:
  /// **'Полная защита Android'**
  String get fullProtection;

  /// No description provided for @fullProtectionHint.
  ///
  /// In ru, this message translates to:
  /// **'Защитит и когда приложение выгружено: включите «Постоянный VPN» и «Блокировать соединения без VPN» для Лазейки'**
  String get fullProtectionHint;

  /// No description provided for @theme.
  ///
  /// In ru, this message translates to:
  /// **'Тема'**
  String get theme;

  /// No description provided for @themeLight.
  ///
  /// In ru, this message translates to:
  /// **'Светлая'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In ru, this message translates to:
  /// **'Тёмная'**
  String get themeDark;

  /// No description provided for @language.
  ///
  /// In ru, this message translates to:
  /// **'Язык'**
  String get language;

  /// No description provided for @sendLogs.
  ///
  /// In ru, this message translates to:
  /// **'Отправить логи'**
  String get sendLogs;

  /// No description provided for @sendLogsHint.
  ///
  /// In ru, this message translates to:
  /// **'Ключи и адреса подписок скрыты'**
  String get sendLogsHint;

  /// No description provided for @logsSaved.
  ///
  /// In ru, this message translates to:
  /// **'Логи сохранены в файл'**
  String get logsSaved;

  /// No description provided for @copied.
  ///
  /// In ru, this message translates to:
  /// **'Скопировано в буфер обмена'**
  String get copied;

  /// No description provided for @version.
  ///
  /// In ru, this message translates to:
  /// **'Версия'**
  String get version;

  /// No description provided for @advanced.
  ///
  /// In ru, this message translates to:
  /// **'Расширенные'**
  String get advanced;

  /// No description provided for @logs.
  ///
  /// In ru, this message translates to:
  /// **'Логи'**
  String get logs;

  /// No description provided for @xrayConfig.
  ///
  /// In ru, this message translates to:
  /// **'Итоговый конфиг Xray'**
  String get xrayConfig;

  /// No description provided for @viewOnly.
  ///
  /// In ru, this message translates to:
  /// **'Только просмотр'**
  String get viewOnly;

  /// No description provided for @xrayConfigTitle.
  ///
  /// In ru, this message translates to:
  /// **'Конфиг Xray'**
  String get xrayConfigTitle;

  /// No description provided for @noServerSelected.
  ///
  /// In ru, this message translates to:
  /// **'Сервер не выбран'**
  String get noServerSelected;

  /// No description provided for @splitOff.
  ///
  /// In ru, this message translates to:
  /// **'Выключено'**
  String get splitOff;

  /// No description provided for @splitOffHint.
  ///
  /// In ru, this message translates to:
  /// **'Все приложения через VPN'**
  String get splitOffHint;

  /// No description provided for @splitExclude.
  ///
  /// In ru, this message translates to:
  /// **'Все, кроме выбранных'**
  String get splitExclude;

  /// No description provided for @splitInclude.
  ///
  /// In ru, this message translates to:
  /// **'Только выбранные'**
  String get splitInclude;

  /// No description provided for @searchApp.
  ///
  /// In ru, this message translates to:
  /// **'Поиск приложения'**
  String get searchApp;

  /// No description provided for @copy.
  ///
  /// In ru, this message translates to:
  /// **'Копировать'**
  String get copy;

  /// No description provided for @share.
  ///
  /// In ru, this message translates to:
  /// **'Поделиться'**
  String get share;

  /// No description provided for @emptyText.
  ///
  /// In ru, this message translates to:
  /// **'Пусто'**
  String get emptyText;

  /// No description provided for @addFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось добавить: {error}'**
  String addFailed(String error);

  /// No description provided for @sourceHint.
  ///
  /// In ru, this message translates to:
  /// **'https://…, ключ vless:// / hy2:// / vpn:// или JSON'**
  String get sourceHint;

  /// No description provided for @paste.
  ///
  /// In ru, this message translates to:
  /// **'Вставить'**
  String get paste;

  /// No description provided for @loading.
  ///
  /// In ru, this message translates to:
  /// **'Загрузка…'**
  String get loading;

  /// No description provided for @deleteSubTitle.
  ///
  /// In ru, this message translates to:
  /// **'Удалить подписку?'**
  String get deleteSubTitle;

  /// No description provided for @deleteSubBody.
  ///
  /// In ru, this message translates to:
  /// **'«{name}» и все её серверы пропадут из списка.'**
  String deleteSubBody(String name);

  /// No description provided for @delete.
  ///
  /// In ru, this message translates to:
  /// **'Удалить'**
  String get delete;

  /// No description provided for @noSubs.
  ///
  /// In ru, this message translates to:
  /// **'Подписок нет'**
  String get noSubs;

  /// No description provided for @updateFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось обновить: {error}'**
  String updateFailed(String error);

  /// No description provided for @serversCount.
  ///
  /// In ru, this message translates to:
  /// **'{count} серв.'**
  String serversCount(int count);

  /// No description provided for @updatedAt.
  ///
  /// In ru, this message translates to:
  /// **'обновлено {time}'**
  String updatedAt(String time);

  /// No description provided for @everyHours.
  ///
  /// In ru, this message translates to:
  /// **'каждые {hours} ч'**
  String everyHours(int hours);

  /// No description provided for @bytesPerSec.
  ///
  /// In ru, this message translates to:
  /// **'{value} Б/с'**
  String bytesPerSec(String value);

  /// No description provided for @kbPerSec.
  ///
  /// In ru, this message translates to:
  /// **'{value} КБ/с'**
  String kbPerSec(String value);

  /// No description provided for @mbPerSec.
  ///
  /// In ru, this message translates to:
  /// **'{value} МБ/с'**
  String mbPerSec(String value);

  /// No description provided for @subLeftGb.
  ///
  /// In ru, this message translates to:
  /// **'Осталось {value} ГБ'**
  String subLeftGb(String value);

  /// No description provided for @subUntil.
  ///
  /// In ru, this message translates to:
  /// **'до {date}'**
  String subUntil(String date);

  /// No description provided for @noAnswer.
  ///
  /// In ru, this message translates to:
  /// **'нет ответа'**
  String get noAnswer;

  /// No description provided for @ms.
  ///
  /// In ru, this message translates to:
  /// **'{value} мс'**
  String ms(String value);

  /// No description provided for @appUpdateAvailable.
  ///
  /// In ru, this message translates to:
  /// **'Доступна версия {version}'**
  String appUpdateAvailable(String version);

  /// No description provided for @appUpdateRequired.
  ///
  /// In ru, this message translates to:
  /// **'Эта версия устарела, обновите приложение'**
  String get appUpdateRequired;

  /// No description provided for @appUpdateInstall.
  ///
  /// In ru, this message translates to:
  /// **'Обновить'**
  String get appUpdateInstall;

  /// No description provided for @appUpdateLater.
  ///
  /// In ru, this message translates to:
  /// **'Позже'**
  String get appUpdateLater;

  /// No description provided for @appUpdateDownloading.
  ///
  /// In ru, this message translates to:
  /// **'Загрузка {percent}%'**
  String appUpdateDownloading(int percent);

  /// No description provided for @appUpdateFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось скачать обновление'**
  String get appUpdateFailed;

  /// No description provided for @appUpdateBadFile.
  ///
  /// In ru, this message translates to:
  /// **'Файл обновления повреждён, попробуйте ещё раз'**
  String get appUpdateBadFile;

  /// No description provided for @appUpdateCheck.
  ///
  /// In ru, this message translates to:
  /// **'Проверить обновления'**
  String get appUpdateCheck;

  /// No description provided for @appUpdateLatest.
  ///
  /// In ru, this message translates to:
  /// **'Установлена последняя версия'**
  String get appUpdateLatest;

  /// No description provided for @appUpdateAllowInstall.
  ///
  /// In ru, this message translates to:
  /// **'Разрешите установку из Лазейки и нажмите «Обновить» ещё раз'**
  String get appUpdateAllowInstall;

  /// No description provided for @appUpdateCheckFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось проверить обновления'**
  String get appUpdateCheckFailed;

  /// No description provided for @appUpdateCancelled.
  ///
  /// In ru, this message translates to:
  /// **'Установка отменена'**
  String get appUpdateCancelled;

  /// No description provided for @appUpdateMacOpened.
  ///
  /// In ru, this message translates to:
  /// **'Образ открыт в Finder — перетащите Лазейку в «Программы»'**
  String get appUpdateMacOpened;

  /// No description provided for @scanQr.
  ///
  /// In ru, this message translates to:
  /// **'Сканировать QR-код'**
  String get scanQr;

  /// No description provided for @scanQrFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось открыть сканер QR'**
  String get scanQrFailed;

  /// No description provided for @appUpdateAllowInstallTv.
  ///
  /// In ru, this message translates to:
  /// **'Включите Лазейку в открывшемся списке «Установка неизвестных приложений». Android закроет Лазейку — откройте её снова и нажмите «Обновить»'**
  String get appUpdateAllowInstallTv;

  /// No description provided for @tvSettingsHint.
  ///
  /// In ru, this message translates to:
  /// **'Тонкая настройка сайтов и правил — только на телефоне и компьютере'**
  String get tvSettingsHint;

  /// No description provided for @tvPageTitle.
  ///
  /// In ru, this message translates to:
  /// **'Подписка для Лазейки на телевизоре'**
  String get tvPageTitle;

  /// No description provided for @tvPageField.
  ///
  /// In ru, this message translates to:
  /// **'Ссылка подписки'**
  String get tvPageField;

  /// No description provided for @tvPageSend.
  ///
  /// In ru, this message translates to:
  /// **'Отправить'**
  String get tvPageSend;

  /// No description provided for @tvPageDone.
  ///
  /// In ru, this message translates to:
  /// **'Готово'**
  String get tvPageDone;

  /// No description provided for @tvPageDoneHint.
  ///
  /// In ru, this message translates to:
  /// **'Подписка добавлена на телевизор. Эту страницу можно закрыть.'**
  String get tvPageDoneHint;

  /// No description provided for @tvPageWrongKey.
  ///
  /// In ru, this message translates to:
  /// **'Ссылка устарела. Отсканируйте QR-код на телевизоре ещё раз.'**
  String get tvPageWrongKey;

  /// No description provided for @tvImportTitle.
  ///
  /// In ru, this message translates to:
  /// **'Добавьте подписку с телефона'**
  String get tvImportTitle;

  /// No description provided for @tvImportStep1.
  ///
  /// In ru, this message translates to:
  /// **'Наведите камеру телефона на QR-код'**
  String get tvImportStep1;

  /// No description provided for @tvImportStep2.
  ///
  /// In ru, this message translates to:
  /// **'Вставьте ссылку подписки и нажмите «Отправить»'**
  String get tvImportStep2;

  /// No description provided for @tvImportStep3.
  ///
  /// In ru, this message translates to:
  /// **'Или в Лазейке на телефоне: подписка → ⋮ → «Отправить на TV»'**
  String get tvImportStep3;

  /// No description provided for @tvImportNote.
  ///
  /// In ru, this message translates to:
  /// **'Телефон и телевизор должны быть в одной сети Wi-Fi. Ссылка идёт по домашней сети без шифрования.'**
  String get tvImportNote;

  /// No description provided for @tvImportManual.
  ///
  /// In ru, this message translates to:
  /// **'Ввести вручную'**
  String get tvImportManual;

  /// No description provided for @tvImportNoNetwork.
  ///
  /// In ru, this message translates to:
  /// **'Телевизор не подключён к домашней сети. Подключите Wi-Fi или кабель.'**
  String get tvImportNoNetwork;

  /// No description provided for @tvImportExpired.
  ///
  /// In ru, this message translates to:
  /// **'Код устарел'**
  String get tvImportExpired;

  /// No description provided for @tvImportRestart.
  ///
  /// In ru, this message translates to:
  /// **'Показать новый код'**
  String get tvImportRestart;

  /// No description provided for @sendToTv.
  ///
  /// In ru, this message translates to:
  /// **'Отправить на TV'**
  String get sendToTv;

  /// No description provided for @sentToTv.
  ///
  /// In ru, this message translates to:
  /// **'Подписка отправлена на телевизор'**
  String get sentToTv;

  /// No description provided for @notTvQr.
  ///
  /// In ru, this message translates to:
  /// **'Это не QR-код с экрана Лазейки на телевизоре'**
  String get notTvQr;

  /// No description provided for @netWhitelistNotif.
  ///
  /// In ru, this message translates to:
  /// **'Работают белые списки'**
  String get netWhitelistNotif;

  /// No description provided for @trayOpen.
  ///
  /// In ru, this message translates to:
  /// **'Открыть Лазейку'**
  String get trayOpen;

  /// No description provided for @getSubInBot.
  ///
  /// In ru, this message translates to:
  /// **'Получить подписку в боте'**
  String get getSubInBot;

  /// No description provided for @trayQuit.
  ///
  /// In ru, this message translates to:
  /// **'Выйти'**
  String get trayQuit;

  /// No description provided for @autostart.
  ///
  /// In ru, this message translates to:
  /// **'Запускать вместе с Windows'**
  String get autostart;

  /// No description provided for @autostartHint.
  ///
  /// In ru, this message translates to:
  /// **'Лазейка ждёт в трее, VPN сама не включает'**
  String get autostartHint;

  /// No description provided for @autostartMac.
  ///
  /// In ru, this message translates to:
  /// **'Запускать при входе в систему'**
  String get autostartMac;

  /// No description provided for @autostartHintMac.
  ///
  /// In ru, this message translates to:
  /// **'Лазейка ждёт в строке меню, VPN сама не включает'**
  String get autostartHintMac;

  /// No description provided for @sendToTvFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось отправить: {error}'**
  String sendToTvFailed(String error);
}

class _LDelegate extends LocalizationsDelegate<L> {
  const _LDelegate();

  @override
  Future<L> load(Locale locale) {
    return SynchronousFuture<L>(lookupL(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ru'].contains(locale.languageCode);

  @override
  bool shouldReload(_LDelegate old) => false;
}

L lookupL(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return LEn();
    case 'ru':
      return LRu();
  }

  throw FlutterError(
    'L.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
