# Scripts

Вспомогательные скрипты для локальной проверки и сборки проекта.

## `verify.sh`

Запускает полный прогон проверок из корня репозитория:

```bash
./scripts/verify.sh
```

Что выполняется:
1. `backend`: `./mvnw -Dapi.version=1.40 test` (unit-тесты + PostgreSQL Testcontainers + миграции Flyway `V1`–`V9`).
2. `app`: `dart format --output=none --set-exit-if-changed .`, `flutter analyze`, `flutter test`, `flutter build web`.
