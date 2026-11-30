# Выпуск версии Лазейки

Релизы собираются и публикуются автоматически через GitHub Actions ([release.yml](../.github/workflows/release.yml)).

## Шаги выпуска

1. Обновить версию в двух местах:
   - `app/pubspec.yaml` (`version: X.Y.Z+N`)
   - `appVersion` в `app/lib/core/update.dart`
2. Закоммитить, поставить аннотированный тег и запушить:
   ```bash
   git add app/pubspec.yaml app/lib/core/update.dart
   git commit -m "Release Lazeyka X.Y.Z"
   git tag -a vX.Y.Z -m "Lazeyka X.Y.Z"
   git push origin main vX.Y.Z
   ```
3. GitHub Actions соберёт:
   - **Android**: раздельные APK (`arm64` и `armv7`), подписанные ключом из секретов репозитория (`ANDROID_KEYSTORE_BASE64`, `ANDROID_STORE_PASSWORD`, `ANDROID_KEY_PASSWORD`);
   - **Windows**: установщик Inno Setup (`.exe`) со службой `lazeyka-svc` и `wintun.dll`;
   - **macOS**: `.dmg` с бандлом `Lazeyka.app` и встроенным Go-ядром `lazeyka-core`;
   - `version.json` с SHA256-хешами для встроенного автообновления.
4. Все артефакты и `version.json` автоматически публикуются в GitHub Release `vX.Y.Z`.
