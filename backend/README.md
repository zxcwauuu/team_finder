# Backend

Серверная часть TeamFinder на Java 21 и Spring Boot.

## Первый endpoint

Доступны следующие endpoints:

- `POST /api/auth/register` — регистрация (`email`, `password` от 8 символов, `displayName`);
- `POST /api/auth/login` — вход (`email`, `password`), возвращает JWT и пользователя;
- `GET /api/users/me` — текущий профиль пользователя;
- `PUT /api/users/me` — обновление имени, описания и навыков профиля;
- `GET /api/projects` — список проектов;
- `POST /api/projects` — создание проекта;
- `POST /api/projects/{projectId}/applications` — подача заявки;
- `GET /api/applications` — список заявок;
- `PATCH /api/applications/{applicationId}/status` — принятие (`ACCEPTED`) или отклонение (`REJECTED`) заявки.

Пользователи и данные сохраняются в PostgreSQL через JPA/Flyway. Для защищённых запросов клиент передаёт токен в заголовке `Authorization: Bearer <token>`. Отсутствующий или недействительный токен даёт `401`, а попытка изменить чужую заявку — `403`.

## Запуск

Для PostgreSQL можно запустить локальный контейнер:

```bash
docker compose -f ../infrastructure/docker-compose.yml up -d
```

При установленном Maven:

```bash
cd backend
mvn spring-boot:run
```

Позже Maven Wrapper будет добавлен в репозиторий, чтобы запуск не зависел от глобальной установки Maven.

Параметры подключения можно переопределить переменными `DATABASE_URL`, `DATABASE_USERNAME`, `DATABASE_PASSWORD` и `JWT_SECRET`.
Пример значений находится в `.env.example`. Spring Boot не загружает этот файл автоматически — перед запуском нужно экспортировать переменные в shell или использовать менеджер секретов.

Схема базы управляется Flyway. Для уже существующей локальной базы включён baseline, поэтому данные не удаляются при переходе с `ddl-auto: update`.
