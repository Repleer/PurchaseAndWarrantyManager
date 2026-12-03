# Лабораторна робота 7: конфігурації та CI/CD

## Середовища macOS

Застосунок отримує налаштування під час збирання через `--dart-define`. У
`lib/core/config/app_config.dart` визначено три параметри:

| Параметр | `dev` | `prod` |
| --- | --- | --- |
| `APP_ENV` | `development` | `production` |
| `APP_DISPLAY_NAME` | `Менеджер гарантій і покупок (DEV)` | `Менеджер гарантій і покупок` |
| `ENABLE_LOGGING` | `true` | `false` |

Зібрати та запустити development-версію на macOS:

```sh
flutter run -d macos \
  --dart-define=APP_ENV=development \
  --dart-define=APP_DISPLAY_NAME='Менеджер гарантій і покупок (DEV)' \
  --dart-define=ENABLE_LOGGING=true
```

Зібрати та запустити production-версію:

```sh
flutter run -d macos --release \
  --dart-define=APP_ENV=production \
  --dart-define=APP_DISPLAY_NAME='Менеджер гарантій і покупок' \
  --dart-define=ENABLE_LOGGING=false
```

Значення `APP_ENV` відображається в діагностичному журналі development-збірки,
`APP_DISPLAY_NAME` задає назву застосунку, а `ENABLE_LOGGING` керує виведенням
цього журналу. Параметри збірки вбудовуються у клієнтський застосунок, тому їх
не слід використовувати для приватних ключів чи інших секретів.

## GitHub Actions

Workflow `.github/workflows/macos-ci-cd.yml` запускається під час push,
pull request до `main` або `master`, а також вручну. Він встановлює залежності,
виконує `flutter analyze` і `flutter test`, збирає production-застосунок macOS,
архівує `.app` у ZIP і публікує його як артефакт запуску workflow на 14 днів.

Для цільової платформи macOS методичка вимагає збереження артефакту для
завантаження. Розгортання до магазину застосунків у цій роботі не налаштовується.
