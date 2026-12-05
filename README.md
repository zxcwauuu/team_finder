# TeamFinder

Кроссплатформенное приложение для поиска участников в команды, хакатоны и совместные проекты.

## Структура проекта

- `app/` — Flutter-приложение: интерфейс, навигация, состояние и интеграция с API.
- `backend/` — Spring Boot backend: REST API, бизнес-логика, авторизация и работа с базой данных.
- `design/` — дизайн-система System 03, спецификация и интерактивные HTML-макеты.
- `docs/` — спецификация API (`docs/openapi.yaml`), инструкции развёртывания (`docs/deployment.md`) и бизнес-план.
- `infrastructure/` — конфигурация окружения, Docker и развёртывание.
- `scripts/` — скрипты проверки и сборки проекта (`scripts/verify.sh`).
- `tests/` — описание автотестов и сценариев ручной проверки.

## Основной стек

- Flutter / Dart — клиентское приложение;
- Java 21 / Spring Boot — серверная часть;
- PostgreSQL + Flyway — основная база данных и миграции;
- SharedPreferences — локальное хранение JWT-сессии клиента.

## Быстрый запуск и проверка

Локальный запуск:

```bash
docker compose -f infrastructure/docker-compose.yml up -d
cd backend && ./mvnw spring-boot:run
cd app && flutter run -d web-server --no-web-resources-cdn --web-hostname 127.0.0.1 --web-port 8081
```

Полная автоматическая проверка (тесты бэкенда с Testcontainers + формат, анализ, тесты и web-сборка Flutter):

```bash
./scripts/verify.sh
```

## Установка на Arch Linux

Требуется установленный Flutter SDK (например, `flutter-bin` из AUR или в `PATH`):

```bash
git clone https://github.com/zxcwauuu/team_finder.git
cd team_finder
makepkg -si
```

По умолчанию клиент собирается с `API_BASE_URL=https://teamfinder.64-188-96-25.sslip.io` (можно переопределить: `API_BASE_URL=https://... makepkg -si`). Удаление пакета: `sudo pacman -R teamfinder`.
