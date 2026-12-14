---
name: flutter-android-release
description: Sign, verify and publish a Flutter APK release.
---

# Выпуск Android-релиза Flutter

1. Поднять версию в `pubspec.yaml` (`version: X.Y.Z+N`), коротко описать изменение.
2. Собрать подписанный APK: `flutter build apk --release`. `key.properties` берётся из `~/.token`, в git не попадает — проверить `.gitignore` (`key.properties`, `*.jks`, `*.keystore`).
3. Проверить подпись: `apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk`; отпечаток сертификата должен совпасть с эталонным.
4. Прогнать `flutter analyze` и тесты. APK ставится на телефон (`adb install -r`), проверить вход и главный экран.
5. Поставить тег `vX.Y.Z` на тот коммит, который собирали.
6. Создать релиз в Forgejo: `POST /api/v1/repos/<org>/<repo>/releases` с токеном из `~/.token/forgejoAPI.env`, приложить APK (`POST .../releases/<id>/assets?name=...`).
7. Прочитать релиз обратно (`GET .../releases/tags/vX.Y.Z`) и убедиться, что asset виден и размер совпадает с локальным файлом.

Правила:
- без подписанного и проверенного артефакта релиз не публикуется;
- значения токенов и паролей не печатать и не коммитить;
- тег, версия в `pubspec.yaml` и имя APK совпадают.
