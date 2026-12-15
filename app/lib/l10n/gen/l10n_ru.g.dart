// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'l10n.g.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class LRu extends L {
  LRu([String locale = 'ru']) : super(locale);

  @override
  String get appTitle => 'Лазейка';

  @override
  String get refreshSubs => 'Обновить подписки';

  @override
  String get routing => 'Маршрутизация';

  @override
  String get settings => 'Настройки';

  @override
  String subsRefreshFailed(int count) {
    return 'Не все подписки обновились ($count). Серверы остались прежними.';
  }

  @override
  String get noServers => 'Серверов пока нет';

  @override
  String get noServersHint =>
      'Добавьте ссылку подписки, ключ (vless://, hy2://, vpn://) или JSON';

  @override
  String get addSubscription => 'Добавить подписку';

  @override
  String get subAdded => 'Источник добавлен';

  @override
  String get subUpdated => 'Подписка обновлена';

  @override
  String get setupRouting => 'Настроить маршрутизацию';

  @override
  String get servers => 'Серверы';

  @override
  String get checkAll => 'Проверить всё';

  @override
  String get netOpen => 'Интернет без ограничений';

  @override
  String get netOpenHint => 'Зарубежные сайты отвечают напрямую.';

  @override
  String get netWhitelist => 'Белые списки';

  @override
  String get netWhitelistHint =>
      'Оператор пропускает только разрешённые сайты. VPN-серверы за рубежом сейчас недоступны — подключитесь к Wi-Fi.';

  @override
  String get netUnknown => 'Не удалось определить сеть';

  @override
  String get netUnknownHint =>
      'Не отвечают даже российские сайты: нет сети или нужно войти на странице Wi-Fi.';

  @override
  String get netChecking => 'Проверка сети…';

  @override
  String get netCheckingHint => 'Проверяем, работают ли белые списки.';

  @override
  String get checkAgain => 'Проверить ещё раз';

  @override
  String get gotIt => 'Понятно';

  @override
  String get blockedPlate => 'Интернет заблокирован: VPN отключился';

  @override
  String get reconnect => 'Переподключить';

  @override
  String get disableProtection => 'Выключить защиту';

  @override
  String get connect => 'Подключить';

  @override
  String get disconnect => 'Отключить';

  @override
  String get cancelConnect => 'Отменить';

  @override
  String get stateDisconnected => 'Отключено';

  @override
  String get stateConnecting => 'Подключение…';

  @override
  String get stateConnected => 'Подключено';

  @override
  String stateConnectedFor(String duration) {
    return 'Подключено · $duration';
  }

  @override
  String stateError(String error) {
    return 'Ошибка: $error';
  }

  @override
  String get errorUnknown => 'неизвестно';

  @override
  String get stateBlocked => 'Интернет заблокирован';

  @override
  String get auto => 'Авто';

  @override
  String get check => 'Проверить';

  @override
  String get serverNotResponding =>
      'Сервер не отвечает — попробуйте другой инбаунд';

  @override
  String get siteAlreadyListed => 'Этот сайт уже в списке';

  @override
  String get serviceNotRunning =>
      'служба Лазейки не запущена — переустановите приложение';

  @override
  String get errNoConnection => 'нет связи с сервером подписки';

  @override
  String get errTls => 'ошибка защищённого соединения';

  @override
  String errHttpCode(int code) {
    return 'подписка ответила кодом $code';
  }

  @override
  String get errNoServersInLink => 'в ссылке нет поддерживаемых серверов';

  @override
  String get errMacAdminCancelled => 'ввод пароля администратора отменён';

  @override
  String get errMacCoreMissing =>
      'ядро Лазейки не найдено — переустановите приложение';

  @override
  String get errMacCoreStart => 'не удалось запустить ядро Лазейки';

  @override
  String get keyName => 'Ключ';

  @override
  String get modeFromSubscription => 'Из подписки';

  @override
  String get serviceGosuslugi => 'Госуслуги';

  @override
  String get serviceBanks => 'Банки РФ';

  @override
  String get serviceYandex => 'Яндекс';

  @override
  String get siteEmpty => 'Введите сайт или IP';

  @override
  String get siteNoHost => 'Не удалось найти адрес сайта в ссылке';

  @override
  String get siteBadMask => 'Неверная маска подсети';

  @override
  String get siteInvalid => 'Это не похоже на адрес сайта';

  @override
  String get ruleLocal => 'Локальная сеть';

  @override
  String ruleVpn(String name) {
    return '$name → VPN';
  }

  @override
  String ruleDirect(String name) {
    return '$name → напрямую';
  }

  @override
  String ruleBlock(String name) {
    return '$name → блок';
  }

  @override
  String get ruleAds => 'Реклама';

  @override
  String ruleMode(String name) {
    return 'Режим «$name»';
  }

  @override
  String get ruleRuInsideOnly => 'Россия: работает только из РФ';

  @override
  String get ruleRuBlocked => 'Россия: заблокировано';

  @override
  String get ruleRest => 'Остальное';

  @override
  String get mySites => 'Мои сайты';

  @override
  String get mode => 'Режим';

  @override
  String get modeHintBlocked =>
      'Через VPN только заблокированное, остальное напрямую';

  @override
  String get modeHintNonRu => 'Напрямую только российские сайты';

  @override
  String get modeHintAll => 'Весь трафик через VPN';

  @override
  String get modeHintWhitelist =>
      'Через VPN только ваши сайты и сервисы, остальное напрямую';

  @override
  String get modeHintProxyDefault => 'По умолчанию через VPN';

  @override
  String get modeHintDirectDefault => 'По умолчанию напрямую';

  @override
  String get fineTuning => 'Тонкая настройка';

  @override
  String get fineTuningHint =>
      'Сервисы, свои сайты, реклама и системные правила';

  @override
  String fineTuningActive(int count) {
    return 'Активные правки: $count';
  }

  @override
  String get rules => 'Правила';

  @override
  String get countryRules => 'Правила для России';

  @override
  String get countryRulesHint =>
      'Заблокированное — через VPN, сайты «только из РФ» (банки, Госуслуги) — напрямую';

  @override
  String get countryRulesOffInAll => 'Отключено в режиме «Всё через VPN»';

  @override
  String get countryRulesOffInWhitelist =>
      'Отключено в режиме «Только выбранное»';

  @override
  String get blockAds => 'Блокировать рекламу';

  @override
  String get blockAdsHint => 'Рекламные домены и трекеры блокируются';

  @override
  String get bypassBittorrent => 'Торренты напрямую';

  @override
  String get bypassBittorrentHint =>
      'BitTorrent идёт мимо VPN на полной скорости';

  @override
  String get blockQuic => 'Блокировать QUIC (UDP 443)';

  @override
  String get blockQuicHint =>
      'Ускоряет открытие YouTube и сайтов на некоторых сетях';

  @override
  String get directLan => 'Локальная сеть напрямую';

  @override
  String get directLanHint => 'Роутер, принтеры и домашние устройства';

  @override
  String get services => 'Сервисы';

  @override
  String get checkHeader => 'Проверка';

  @override
  String get geoHeader => 'Базы';

  @override
  String get geoLists => 'Списки сайтов и адресов';

  @override
  String get geoBuiltin => 'встроенные в приложение';

  @override
  String geoUpdatedAt(String time) {
    return 'обновлены $time';
  }

  @override
  String get geoUpdated => 'Базы обновлены';

  @override
  String get geoUpdateFailed => 'Не удалось обновить базы';

  @override
  String get update => 'Обновить';

  @override
  String get resetRouting => 'Сбросить настройки маршрутизации';

  @override
  String get resetRoutingTitle => 'Сбросить настройки?';

  @override
  String get resetRoutingBody =>
      'Режим, тумблеры правил, сервисы и «Мои сайты» вернутся к значениям по умолчанию.';

  @override
  String get cancel => 'Отмена';

  @override
  String get reset => 'Сбросить';

  @override
  String get save => 'Сохранить';

  @override
  String get undo => 'Отменить';

  @override
  String get rename => 'Переименовать';

  @override
  String get renameSubTitle => 'Название';

  @override
  String siteRemoved(String site) {
    return 'Сайт $site удалён';
  }

  @override
  String get routeToVpn => 'Пускать через VPN';

  @override
  String get routeDirect => 'Пускать напрямую';

  @override
  String get directShort => 'Прямо';

  @override
  String get alwaysVpn => 'Всегда через VPN';

  @override
  String get alwaysDirect => 'Всегда напрямую';

  @override
  String get siteHint => 'example.com, ссылка или IP';

  @override
  String get add => 'Добавить';

  @override
  String get emptyList => 'пусто';

  @override
  String get goesVpn => 'через VPN';

  @override
  String get goesBlocked => 'заблокирован';

  @override
  String get goesDirect => 'напрямую';

  @override
  String explainResult(String where, String rule) {
    return 'Пойдёт $where\nПравило: $rule';
  }

  @override
  String get explainHint => 'Куда пойдёт сайт? Например, youtube.com';

  @override
  String get subscriptions => 'Подписки';

  @override
  String get connectionMethod => 'Способ подключения';

  @override
  String get systemProxyHint =>
      'Системный прокси: только программы, которые его поддерживают';

  @override
  String get tunHint => 'TUN: весь трафик компьютера';

  @override
  String get tunHintMac =>
      'TUN: весь трафик Mac (спросит пароль администратора)';

  @override
  String get proxy => 'Прокси';

  @override
  String get splitTunneling => 'Раздельное туннелирование';

  @override
  String get splitOffShort => 'выключено';

  @override
  String splitExcludeCount(int count) {
    return 'все, кроме выбранных ($count)';
  }

  @override
  String splitIncludeCount(int count) {
    return 'только выбранные ($count)';
  }

  @override
  String get splitWindowsHint =>
      'Показаны запущенные программы. Откройте нужную программу и обновите список';

  @override
  String get splitMacHint =>
      'Показаны установленные и запущенные приложения. Работает в режиме TUN';

  @override
  String get splitHintProxy => 'Недоступно в режиме системного прокси';

  @override
  String get splitSelectAtLeastOne => 'Выберите хотя бы одно приложение';

  @override
  String get killSwitchHintProxy => 'Недоступен в режиме системного прокси';

  @override
  String get killSwitchHint =>
      'Если VPN упал, блокировать интернет, пока он не переподключится';

  @override
  String get fullProtection => 'Полная защита Android';

  @override
  String get fullProtectionHint =>
      'Защитит и когда приложение выгружено: включите «Постоянный VPN» и «Блокировать соединения без VPN» для Лазейки';

  @override
  String get theme => 'Тема';

  @override
  String get themeLight => 'Светлая';

  @override
  String get themeDark => 'Тёмная';

  @override
  String get language => 'Язык';

  @override
  String get sendLogs => 'Отправить логи';

  @override
  String get sendLogsHint => 'Ключи и адреса подписок скрыты';

  @override
  String get logsSaved => 'Логи сохранены в файл';

  @override
  String get copied => 'Скопировано в буфер обмена';

  @override
  String get version => 'Версия';

  @override
  String get advanced => 'Расширенные';

  @override
  String get logs => 'Логи';

  @override
  String get xrayConfig => 'Итоговый конфиг Xray';

  @override
  String get viewOnly => 'Только просмотр';

  @override
  String get xrayConfigTitle => 'Конфиг Xray';

  @override
  String get noServerSelected => 'Сервер не выбран';

  @override
  String get splitOff => 'Выключено';

  @override
  String get splitOffHint => 'Все приложения через VPN';

  @override
  String get splitExclude => 'Все, кроме выбранных';

  @override
  String get splitInclude => 'Только выбранные';

  @override
  String get searchApp => 'Поиск приложения';

  @override
  String get copy => 'Копировать';

  @override
  String get share => 'Поделиться';

  @override
  String get emptyText => 'Пусто';

  @override
  String addFailed(String error) {
    return 'Не удалось добавить: $error';
  }

  @override
  String get sourceHint =>
      'https://…, ключ vless:// / hy2:// / vpn:// или JSON';

  @override
  String get paste => 'Вставить';

  @override
  String get loading => 'Загрузка…';

  @override
  String get deleteSubTitle => 'Удалить подписку?';

  @override
  String deleteSubBody(String name) {
    return '«$name» и все её серверы пропадут из списка.';
  }

  @override
  String get delete => 'Удалить';

  @override
  String get noSubs => 'Подписок нет';

  @override
  String updateFailed(String error) {
    return 'Не удалось обновить: $error';
  }

  @override
  String serversCount(int count) {
    return '$count серв.';
  }

  @override
  String updatedAt(String time) {
    return 'обновлено $time';
  }

  @override
  String everyHours(int hours) {
    return 'каждые $hours ч';
  }

  @override
  String bytesPerSec(String value) {
    return '$value Б/с';
  }

  @override
  String kbPerSec(String value) {
    return '$value КБ/с';
  }

  @override
  String mbPerSec(String value) {
    return '$value МБ/с';
  }

  @override
  String subLeftGb(String value) {
    return 'Осталось $value ГБ';
  }

  @override
  String subUntil(String date) {
    return 'до $date';
  }

  @override
  String get noAnswer => 'нет ответа';

  @override
  String ms(String value) {
    return '$value мс';
  }

  @override
  String appUpdateAvailable(String version) {
    return 'Доступна версия $version';
  }

  @override
  String get appUpdateRequired => 'Эта версия устарела, обновите приложение';

  @override
  String get appUpdateInstall => 'Обновить';

  @override
  String get appUpdateLater => 'Позже';

  @override
  String appUpdateDownloading(int percent) {
    return 'Загрузка $percent%';
  }

  @override
  String get appUpdateFailed => 'Не удалось скачать обновление';

  @override
  String get appUpdateBadFile =>
      'Файл обновления повреждён, попробуйте ещё раз';

  @override
  String get appUpdateCheck => 'Проверить обновления';

  @override
  String get appUpdateLatest => 'Установлена последняя версия';

  @override
  String get appUpdateAllowInstall =>
      'Разрешите установку из Лазейки и нажмите «Обновить» ещё раз';

  @override
  String get appUpdateCheckFailed => 'Не удалось проверить обновления';

  @override
  String get appUpdateCancelled => 'Установка отменена';

  @override
  String get appUpdateMacOpened =>
      'Образ открыт в Finder — перетащите Лазейку в «Программы»';

  @override
  String get scanQr => 'Сканировать QR-код';

  @override
  String get scanQrFailed => 'Не удалось открыть сканер QR';

  @override
  String get appUpdateAllowInstallTv =>
      'Включите Лазейку в открывшемся списке «Установка неизвестных приложений». Android закроет Лазейку — откройте её снова и нажмите «Обновить»';

  @override
  String get tvSettingsHint =>
      'Тонкая настройка сайтов и правил — только на телефоне и компьютере';

  @override
  String get tvPageTitle => 'Подписка для Лазейки на телевизоре';

  @override
  String get tvPageField => 'Ссылка подписки';

  @override
  String get tvPageSend => 'Отправить';

  @override
  String get tvPageDone => 'Готово';

  @override
  String get tvPageDoneHint =>
      'Подписка добавлена на телевизор. Эту страницу можно закрыть.';

  @override
  String get tvPageWrongKey =>
      'Ссылка устарела. Отсканируйте QR-код на телевизоре ещё раз.';

  @override
  String get tvImportTitle => 'Добавьте подписку с телефона';

  @override
  String get tvImportStep1 => 'Наведите камеру телефона на QR-код';

  @override
  String get tvImportStep2 => 'Вставьте ссылку подписки и нажмите «Отправить»';

  @override
  String get tvImportStep3 =>
      'Или в Лазейке на телефоне: подписка → ⋮ → «Отправить на TV»';

  @override
  String get tvImportNote =>
      'Телефон и телевизор должны быть в одной сети Wi-Fi. Ссылка идёт по домашней сети без шифрования.';

  @override
  String get tvImportManual => 'Ввести вручную';

  @override
  String get tvImportNoNetwork =>
      'Телевизор не подключён к домашней сети. Подключите Wi-Fi или кабель.';

  @override
  String get tvImportExpired => 'Код устарел';

  @override
  String get tvImportRestart => 'Показать новый код';

  @override
  String get sendToTv => 'Отправить на TV';

  @override
  String get sentToTv => 'Подписка отправлена на телевизор';

  @override
  String get notTvQr => 'Это не QR-код с экрана Лазейки на телевизоре';

  @override
  String get netWhitelistNotif => 'Работают белые списки';

  @override
  String get trayOpen => 'Открыть Лазейку';

  @override
  String get getSubInBot => 'Получить подписку в боте';

  @override
  String get trayQuit => 'Выйти';

  @override
  String get autostart => 'Запускать вместе с Windows';

  @override
  String get autostartHint => 'Лазейка ждёт в трее, VPN сама не включает';

  @override
  String get autostartMac => 'Запускать при входе в систему';

  @override
  String get autostartHintMac =>
      'Лазейка ждёт в строке меню, VPN сама не включает';

  @override
  String sendToTvFailed(String error) {
    return 'Не удалось отправить: $error';
  }
}
