# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Что это

Лазейка (Lazeyka) — минималистичный универсальный VPN-клиент: UI на Flutter + ядро Xray-core (с патчем AmneziaWG). Платформы: Android, Android TV, Windows, macOS (текущая ветка `main`, релиз 2.1.x).

Документы (на русском): `docs/MVP-TZ.md`, `docs/TV-TZ.md`, `docs/1.0-TZ.md`, `docs/AWG.md`, `docs/RELEASE.md`.

## Команды

Flutter-проект лежит в `app/`, все `flutter`-команды — оттуда. CI использует Flutter 3.47.9.

```bash
cd app && flutter pub get
cd app && flutter analyze          # android/ и windows/ исключены в analysis_options.yaml
cd app && flutter test             # все тесты (test/*_test.dart)
cd app && flutter test test/routing_test.dart --plain-name "имя теста"
cd app && flutter gen-l10n         # после правки lib/l10n/app_ru.arb / app_en.arb (шаблон — app_ru.arb, класс L, вывод в lib/l10n/gen/)
cd app && flutter test tool/render_brand.dart   # перерисовать растровые иконки бренда
```

Ядра:
- **Android**: `bash core/build-android.sh` — собирает `libXray.aar` с AmneziaWG (`core/awg/prepare.sh`) в `app/android/app/libs/libXray.aar`.
- **Windows**: собирается в CI (`.github/workflows/windows.yml`, `core/windows/`). Локально: `bash core/awg/prepare.sh core/windows && cd core/windows && go vet ./...`.
- **macOS**: собирается в CI (`.github/workflows/macos.yml`, `core/macos/` + `installer/macos/build-dmg.sh` → `.dmg`). Локально ядро собирается обычным `go build` без Xcode: `bash core/awg/prepare.sh core/macos && cd core/macos && go build -o ../../build/macos-core/lazeyka-core .`.

Выпуск: поднять версию в `app/pubspec.yaml` и `appVersion` в `app/lib/core/update.dart`, поставить тег `vX.Y.Z` и запушить — `.github/workflows/release.yml` соберёт все платформы, `version.json` и опубликует GitHub Release.

## Архитектура

**Dart (`app/lib/`)**
- `app_state.dart` — тонкий координатор `AppState` (ChangeNotifier) над четырьмя модулями в `lib/state/`:
  - `state/subscriptions_store.dart` — подписки, плоский список инбаундов, выбор;
  - `state/routing_store.dart` — режимы маршрутизации, быстрые тумблеры правил (BitTorrent, QUIC, LAN, RU, Ads), сервисы, свои сайты, гео-базы;
  - `state/settings_store.dart` — настройки, тема, язык, split tunneling, самообновление;
  - `state/connection_controller.dart` — подключение, батчевый пинг с live-сортировкой, счётчик скорости, индикатор белых списков.
- `core/vpn_backend.dart` — абстрактный интерфейс `VpnBackend` с отдельными реализациями (`vpn_android.dart`, `vpn_windows_backend.dart`, `vpn_macos.dart`, `vpn_apple.dart`), фасад — `core/vpn.dart`.
- `core/subscription.dart` — парсит ссылки (`vless://`, `hy2://`, `ss://`, `trojan://`, `vpn://` AmneziaWG), base64-подписки и сырой Xray JSON.
- `core/geo.dart` — предзагруженные `assets/geo/geosite.dat` и `geoip.dat`, автообновление из публичных релизов `runetfreedom/russia-v2ray-rules-dat`.
- `core/update.dart` — самообновление по `version.json` из GitHub Releases.
- `core/xray_config.dart` — собирает JSON-конфиг Xray под `InboundKind` (`androidTun`, `windowsTun`, `macosTun`, `systemProxy`).

**Android (`app/android/app/src/main/kotlin/com/lazeyka/app/`)**
- `MainActivity.kt`, `Core.kt`, `LazeykaVpnService.kt` (отдельный процесс `:vpn`, TUN-fd через `env: {"xray.tun.fd": ...}`, Always-on, Kill switch, `VpnTileService.kt`), шифрование подписок через Android Keystore (`Secure.kt`).

**Windows (`core/windows/`, Go)**
- Служба `lazeyka-svc` (LocalSystem, Wintun, WFP-фильтры), локальный HTTP API `127.0.0.1:47391`, `lazeyka-svc invoke` с параллельным warm HTTP ping (`ping.go`), трей, автозапуск, DPAPI.

**macOS (`core/macos/`, Go + `app/lib/core/vpn_macos.dart`)**
- Встроенный бинарник `lazeyka-core` внутри `Lazeyka.app/Contents/MacOS/` (без Xcode NetworkExtension): System Proxy без прав root (через `networksetup`), TUN (`utun9`) с разовым запросом прав, локальный HTTP API `127.0.0.1:47392`, параллельный warm HTTP ping (`ping.go`), хранение подписок в macOS Keychain, автозапуск через `LaunchAgents`, упаковка в `.dmg`.

## Особенности

- `core/out/` — клон upstream libXray и сгенерированные `prepare.sh` копии Xray и amneziawg-go (в `.gitignore`), не редактировать. Правки ядра — только через `core/awg/xray-core.patch`.
- Ссылки `vpn://` содержат закрытый ключ клиента — не выводить в логи.
- Принцип продукта — минимализм.
