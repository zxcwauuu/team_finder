# Развёртывание TeamFinder

Конфигурация рассчитана на один сервер с Docker Engine и плагином Docker Compose. Caddy принимает HTTP и HTTPS на портах 80 и 443, выдаёт сертификат для публичного домена и направляет `/api/*` в Spring Boot. Flutter Web обслуживается на том же домене. PostgreSQL и Spring Boot доступны контейнерам через сети Compose. [Автоматический HTTPS в Caddy](https://caddyserver.com/docs/automatic-https)

## Первый запуск

1. Укажите публичный IP сервера в DNS и разрешите входящие TCP-подключения на 80 и 443. Если у домена есть AAAA-запись, она тоже должна указывать на доступный сервер. Разместите репозиторий на сервере.
2. Из корня репозитория соберите JAR и Flutter Web. Для web-сборки на том же домене клиент использует `/api`.

   ```bash
   (cd backend && mvn package -DskipTests)
   (cd app && flutter build web --no-web-resources-cdn)
   ```

   Сборку можно выполнить на отдельной машине и перенести `backend/target/teamfinder-backend-0.0.1-SNAPSHOT.jar` и `app/build/web/` на сервер в те же пути.

3. Подготовьте файл окружения с правами владельца. Укажите имя домена без схемы и порта. Для каждого из трёх секретов сгенерируйте отдельное значение через `openssl rand -hex 32`. Сохраните файл и резервную копию секретов в защищённом хранилище. Сохраняйте ключ JWT между запусками, чтобы выданные сессии оставались действительными.

   ```bash
   install -m 600 infrastructure/.env.production.example infrastructure/.env.production
   ```

4. Запустите стек и проверьте публичные маршруты. Здесь и далее команды выполняются из корня репозитория. Функцию `compose` определите в каждой рабочей оболочке. Переменные, экспортированные в оболочке, имеют приоритет над файлом окружения Compose. Используйте чистую оболочку для запуска.

   ```bash
   compose() {
     docker compose --project-name teamfinder-production \
       --env-file infrastructure/.env.production \
       -f infrastructure/docker-compose.production.yml "$@"
   }

   compose config -q
   compose up -d
   compose ps
   curl --fail --retry 12 --retry-all-errors --retry-delay 5 https://teamfinder.example.com/
   curl --fail --retry 12 --retry-all-errors --retry-delay 5 https://teamfinder.example.com/api/projects
   ```

   Подставьте свой домен в команды `curl`. Для мобильной сборки задайте тот же HTTPS-адрес через [`API_BASE_URL`](../app/README.md).

PostgreSQL хранит данные в отдельном томе production-стека. При создании тома PostgreSQL создаёт администратора `postgres` и владельца базы `teamfinder_app` с отдельным паролем. Приложение подключается как `teamfinder_app` и применяет миграции Flyway. После смены пароля в уже инициализированной базе синхронизируйте его с файлом окружения. Для применения новой сборки пересоздайте `backend` и `caddy` командой `compose up -d --no-deps --force-recreate backend caddy`.

## Резервная копия PostgreSQL

Создавайте логические архивы регулярно и перед обновлениями. Архив содержит персональные данные, поэтому храните его с ограниченным доступом и держите зашифрованную копию вне сервера. Если задан `TEAMFINDER_DATABASE`, используйте его значение вместо `teamfinder`.

```bash
umask 077
mkdir -p "$HOME/teamfinder-backups"
active_db=teamfinder
partial=$(mktemp "$HOME/teamfinder-backups/teamfinder-$(date -u +%Y%m%dT%H%M%SZ).partial.XXXXXX")
compose exec -T postgres pg_dump -U teamfinder_app --format=custom --dbname="$active_db" > "$partial" &&
  compose exec -T postgres pg_restore --list < "$partial" > /dev/null &&
  mv "$partial" "$partial.dump"
```

Готовый архив имеет расширение `.dump`. Проверка списка объектов подтверждает формат архива. Проверяйте пригодность копии тестовым восстановлением.

## Восстановление и переключение

1. При восстановлении на новом сервере подготовьте окружение и запустите только PostgreSQL командой `compose up -d --wait postgres`. На работающем сервере сначала сделайте свежую копию текущей базы. Выберите новое имя для восстановленной базы и укажите путь к архиву.

   ```bash
   restore_db=teamfinder_restore_20261201
   archive=/path/to/teamfinder-backup.dump

   compose exec -T postgres createdb -U postgres --owner=teamfinder_app --template=template0 "$restore_db" &&
     compose exec -T postgres pg_restore -U teamfinder_app --dbname="$restore_db" \
       --single-transaction --no-owner --no-privileges < "$archive"
   ```

2. Проверьте восстановленную схему и сверяйте количество записей с ожидаемым для копии. Продолжайте после успешного завершения обеих команд восстановления.

   ```bash
   compose exec -T postgres psql -X -v ON_ERROR_STOP=1 -U teamfinder_app -d "$restore_db" \
     -c 'SELECT version, success FROM flyway_schema_history ORDER BY installed_rank;' \
     -c 'SELECT (SELECT count(*) FROM users) AS users, (SELECT count(*) FROM projects) AS projects, (SELECT count(*) FROM applications) AS applications;'
   ```

3. Остановите бэкенд командой `compose stop backend`. В `infrastructure/.env.production` установите `TEAMFINDER_DATABASE` равным имени восстановленной базы и выполните `compose up -d`. Проверьте `/api/projects` и вход с тестовой учётной записью. Для возврата укажите имя предыдущей базы в `TEAMFINDER_DATABASE` и снова выполните `compose up -d`. При возврате перенос записей, появившихся после переключения, выполняется отдельно.
