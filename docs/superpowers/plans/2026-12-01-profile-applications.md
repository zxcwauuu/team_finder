# Профиль и права на заявки

> Execution: inline with superpowers:executing-plans; preserve the current working tree and existing UI.

**Goal:** Закрыть пять замечаний ручной проверки: запрет собственной заявки, рабочее принятие входящих, свои проекты, приватные исходящие заявки со статусом и обязательные контакты.

**Architecture:** Spring Boot фильтрует входящие заявки по владельцу проекта и исходящие по отправителю. Flutter использует отдельные `/api/users/me/projects` и `/api/users/me/applications`; `/api/applications` возвращает только входящие. PostgreSQL получает nullable-колонку contacts для старых заявок; новые заявки требуют непустого contacts. ProjectResponse получает ownerId, ApplicationResponse — contacts и projectTitle.

**Tech Stack:** Existing Flutter/Dart, Java 21/Spring Boot, Flyway/PostgreSQL.

**Decisions:** Пользователь подтвердил «Мои проекты» без публичного профиля. Контакты — свободный текст (Telegram, телефон, email); видны отправителю и владельцу проекта. Приватность обеспечивается серверными запросами, не клиентским скрытием. Существующие заявки сохраняются, для старых контакты могут отсутствовать. Профиль обновляет списки при открытии и по кнопке обновления.

## Review focus

- Заявка на свой проект отклоняется API, даже если обойти UI.
- Третий пользователь не получает чужие заявки или контакты.
- Принятие владельцем сохраняется и видно отправителю; отправитель не может менять статус.
- Пустые/пробельные контакты отклоняются; отсутствие старых contacts не ломает экран.
- Узкий экран, повторное открытие профиля и ошибки загрузки остаются рабочими.

## Tasks

- [x] Добавить PostgreSQL-регрессии в TeamFinderIntegrationTest: собственная заявка 403, чужие списки пусты, свои проекты, обязательные контакты, принятие/отклонение и видимость статуса. Запустить и подтвердить падение до правок.
- [x] Изменить application DTO/entity/repository/store/controller, project DTO/repository/store/controller; добавить V5__add_application_contacts.sql. Сохранить авторизацию и CORS. Обновить controller fixtures; запустить `mvn -Dapi.version=1.40 test`.
- [x] Добавить Flutter-регрессии на скрытие собственной заявки, contacts-валидацию и профиль. Изменить models/services/screens, сохранив тему и навигацию. Обновлять профиль/входящие при переходе на вкладку.
- [x] Выполнить dart format, flutter analyze, flutter test, flutter build web; проверить diff, перезапустить backend и клиент, пройти сценарий владельца/отправителя/третьего пользователя на локальном API.

## Verification

- Before implementation: 4 integration regressions failed (self-application 201, missing contacts 201, absent personal endpoints/response fields); Flutter owner/contact regressions failed.
- `mvn -Dapi.version=1.40 test`: 23 passed, including 6 PostgreSQL integration tests.
- `dart format .`, `flutter analyze`: clean; `flutter test`: 10 passed; `flutter build web`: succeeded.
- Independent source review: no significant findings.
- Live API smoke: 3 users, own application 403, blank contacts 400, private lists, owner decision and outgoing ACCEPTED, authenticated personal endpoints and CORS; web HTTP 200.
- Local Flyway V5 applied, backend/web restarted. A test project «Проверка заявок и профиля» remains for manual inspection.

## Follow-up: перерисовка и размер команды

- [x] Воспроизведена ошибка Flutter `setState() callback argument returned a Future` при открытии входящих и после смены статуса.
- [x] `reload` использует синхронный block callback; успешные решения вызывают этот общий обработчик.
- [x] Форма создания получила количество участников: целое число от 2, включая автора, начальное значение 4; значение передаётся в существующий maxMembers API.
- [x] Проверены остальные обработчики состояния: загрузка профиля возвращает void, обновление ленты/профиля и отправка заявки не повторяют ошибку.
- [x] Шесть новых widget-тестов проверяют принятие/отклонение без перезапуска, ошибку API с возможностью повторить, размер команды и обновление публикации, имя профиля в приветствии, появление отправленной заявки в профиле.
- Проверки: Flutter analysis clean, 16 Flutter tests passed, 23 backend tests passed. Независимое ревью функциональных ошибок не выявило.
