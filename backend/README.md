# Backend

Серверная часть TeamFinder на Java 21 и Spring Boot. Полная спецификация API описана в [`docs/openapi.yaml`](../docs/openapi.yaml).

## Доступные endpoints

- `POST /api/auth/register` — первый шаг регистрации (`email` до 320, `password` 8–72, `displayName` до 255), отправляет 6-значный код на email (`202`);
- `POST /api/auth/register/verify` — подтверждение email 6-значным кодом (`email`, `code`), создаёт пользователя и возвращает JWT (`201`);
- `POST /api/auth/register/resend` — повторная отправка кода подтверждения с кулдауном (`email`, `202`);
- `POST /api/auth/login` — вход (`email`, `password`), возвращает JWT и профиль пользователя;
- `GET /api/users/me` — текущий профиль пользователя;
- `PUT /api/users/me` — обновление имени, описания, навыков и контактов профиля;
- `GET /api/projects` — список проектов от новых к старым (для авторизованного пользователя включает `myApplicationId` и `myApplicationStatus`);
- `GET /api/projects/{projectId}` — детали проекта по ID;
- `POST /api/projects` — создание проекта;
- `PUT /api/projects/{projectId}` — редактирование проекта (только владелец; размер команды не ниже текущего числа участников);
- `PATCH /api/projects/{projectId}/status` — переключение набора `OPEN` / `CLOSED` (только владелец);
- `DELETE /api/projects/{projectId}` — удаление проекта с удалением заявок и уведомлением принятых участников (только владелец);
- `GET /api/users/me/projects` — проекты текущего пользователя;
- `GET /api/users/me/applications` — исходящие заявки текущего пользователя (`ownerContacts` возвращается только при статусе `ACCEPTED`);
- `POST /api/projects/{projectId}/applications` — подача заявки с обязательными `about`, `skills`, `contacts`;
- `DELETE /api/applications/{applicationId}` — отзыв собственной заявки на рассмотрении (`PENDING`);
- `GET /api/applications` — входящие заявки на проекты текущего владельца;
- `PATCH /api/applications/{applicationId}/status` — принятие (`ACCEPTED`) или отклонение (`REJECTED`) заявки владельцем проекта;
- `GET /api/projects/{projectId}/members` — состав команды (доступен владельцу и принятым участникам; `contacts` возвращаются только владельцу и самому отправителю заявки);
- `POST /api/applications/{applicationId}/remove` — исключение принятого участника владельцем с указанием причины (`reason`);
- `POST /api/applications/{applicationId}/leave` — выход принятого участника из команды с указанием причины (`reason`);
- `GET /api/users/me/notifications` — уведомления текущего пользователя (со статусами `read` и `forSelf`);
- `GET /api/users/me/notifications/unread-count` — количество непрочитанных уведомлений (`{"count": N}`);
- `POST /api/users/me/notifications/read` — отметка всех уведомлений пользователя прочитанными.

Пользователи и данные сохраняются в PostgreSQL через JPA и миграции Flyway (`V1`–`V10`). Для защищённых запросов клиент передаёт токен в заголовке `Authorization: Bearer <token>`. Отсутствующий или недействительный токен даёт `401`, попытка чужого действия — `403`, ошибки валидации и конфликты возвращают JSON `{"message": "..."}`. Неизвестные маршруты вне `/api/**` запрещены (default-deny); на `/api/auth/login` и `/api/auth/register*` действует rate-limiting (`429` при превышении), а на отправку писем — суточная квота (`MAIL_DAILY_LIMIT`, по умолчанию 100/день).

Заявка на собственный проект или проект без владельца запрещена (`403`). Пользователь может подать одну заявку на проект (пока она не отозвана). Повторная подача, заявка в закрытый или заполненный проект и попытка принять кандидата при заполненной команде возвращают `409`. Принятие занимает место; смена принятого статуса напрямую на `REJECTED` запрещена (`409`) — для завершения участия используются `/remove` или `/leave`, которые освобождают место и отправляют уведомления команде.

Лимиты проекта: 80 символов для названия, фиксированный тип (`Хакатон`, `Pet-проект`, `Учебный проект`, `Коммерческий проект`), 2000 символов для описания, 100 для места, 50 для отдельного навыка и 255 для дедлайна. В заявке допустимы 150 символов для навыков и 255 для текста о себе и контактов. Длина считается в кодовых точках Unicode. Превышение лимита возвращает `400`.

## Запуск

Для PostgreSQL запустите локальный контейнер с паролем из окружения:

```bash
docker compose -f ../infrastructure/docker-compose.yml up -d
```

Сгенерируйте ключ JWT и запустите бэкенд через Maven Wrapper:

```bash
cd backend
export DATABASE_PASSWORD="<пароль_postgres>"
export JWT_SECRET="$(openssl rand -hex 32)"
./mvnw spring-boot:run
```

Переменные окружения задокументированы в `.env.example` (`DATABASE_URL`, `DATABASE_USERNAME`, `DATABASE_PASSWORD`, `JWT_SECRET`, `CORS_ALLOWED_ORIGINS`, `AUTH_RATE_LIMIT_MAX`, `AUTH_RATE_LIMIT_WINDOW_SECONDS`, `MAIL_MODE`, `SMTP_HOST`, `SMTP_PORT`, `SMTP_USERNAME`, `SMTP_PASSWORD`, `MAIL_FROM`, `MAIL_DAILY_LIMIT`). Для локального запуска без SMTP задайте `MAIL_MODE=log` — код подтверждения будет выводиться в лог. Spring Boot не загружает `.env` автоматически.

Для прогона unit- и PostgreSQL-интеграционных тестов:

```bash
cd backend
./mvnw -Dapi.version=1.40 test
```

[Публичное развёртывание и восстановление БД](../docs/deployment.md)
