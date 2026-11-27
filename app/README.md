# Flutter-приложение

Клиент TeamFinder на Flutter. Реализованы авторизация с сохранением JWT, лента проектов, поиск, фильтры, детали проекта, создание проекта и форма заявки. При недоступном backend лента использует demo fallback, а ошибки авторизации очищают сессию и возвращают пользователя на экран входа.

## Запуск

```bash
cd app
flutter pub get
flutter run
```

Клиент регистрирует и авторизует пользователя через `/api/auth/register` и `/api/auth/login`, сохраняет JWT в `SharedPreferences` и добавляет его к API-запросам. Проекты запрашиваются через `GET /api/projects`, создаются через `POST /api/projects`, заявки отправляются через `POST /api/projects/{projectId}/applications` и загружаются через `GET /api/applications`.
