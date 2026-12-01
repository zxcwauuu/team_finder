``# Repository Guidelines

## Project Structure & Module Organization

TeamFinder uses Flutter and Spring Boot:

- `app/` — Flutter/Dart client and API integration.
- `backend/` — Java 21/Spring Boot API, business logic, security, and persistence.
- `design/` — Figma exports, UI guidelines, and user flows.
- `docs/` — project documentation; the business plan is in `docs/business-plan/`.
- `infrastructure/` — Docker, environment, database, and deployment files.
- `scripts/` — development and maintenance scripts.
- `tests/` — integration scenarios.

Keep client and server changes in their respective directories; place reusable documentation in `docs/`.

## Codebase Memory MCP

Use `codebase-memory-mcp` when it materially helps with architecture, dependencies, data flows, call chains, impact analysis, multi-module changes, or complex debugging; do not invoke it for simple local tasks. Prefer the smallest necessary set of tools, such as `get_architecture`, `search_graph`, `search_code`, `trace_path`, `get_file_outline`, `get_code_snippet`, `index_status`, `check_index_coverage`, and `detect_changes`.

- Check index freshness and coverage when relying on graph results; treat the index as auxiliary and verify current source files directly.
- Account for stale, partial, skipped, or ignored coverage; do not fully re-index before every request. After substantial changes, assess whether the index needs updating.
- Do not perform destructive MCP operations without explicit user approval.

## Current Project Status

The project is at a stabilized working MVP stage with PostgreSQL persistence. The design and planning phase is complete, the main client/server flows are implemented, and the first MVP-hardening pass is finished. Continue from the existing implementation; do not restart the project or redesign the UI.

Implemented:

- Flutter app in `app/` with the approved TeamFinder visual style;
- feed with search field, working project filters, project cards, and bottom navigation;
- project details screen and validated application form;
- project creation screen connected to the backend;
- applications screen connected to the backend with status actions;
- Flutter code split into models, services, screens, and the main application library;
- Spring Boot backend in `backend/`;
- PostgreSQL persistence through Spring Data JPA repositories;
- Flyway schema migration in `backend/src/main/resources/db/migration/`;
- working endpoints for projects and applications;
- Docker Compose PostgreSQL setup in `infrastructure/docker-compose.yml`;
- backend controller tests for project and application flows;
- auth endpoints for registration and login with BCrypt password hashing;
- JWT issuance, validation, seven-day session lifetime, and Flutter session persistence;
- Flutter login, registration, logout, and current-user profile display;
- authenticated project/application creation and Bearer-token API requests;
- user ownership relations for projects and applications through Flyway migrations `V2` and `V3`;
- authorization check allowing only a project owner to change application status;
- backend auth controller tests and Flutter widget test for the feed and search behavior.
- profile editing for authenticated users: `GET/PUT /api/users/me`, PostgreSQL fields `about` and `skills` through Flyway migration `V4__add_profile_fields.sql`;
- Flutter profile form with local JWT-session refresh after a successful update;
- backend profile controller test; backend suite currently contains 13 passing tests.
- explicit backend `401` responses for missing/invalid authentication and `403` for forbidden access;
- validation restricting application status updates to `ACCEPTED` or `REJECTED`;
- Flutter API handling that clears the session on `401` and returns to login;
- visible client errors for failed project/application/status operations;
- retry actions for failed project/application loading;
- automatic feed refresh after successful project creation;
- preserved demo-project fallback when the backend is unavailable;
- documentation synchronized with the actual SharedPreferences/PostgreSQL architecture.
- PostgreSQL-backed integration tests through Testcontainers for authentication, profile, projects, and applications;
- integration coverage for duplicate registration, login/profile persistence, missing and invalid authentication, application ownership, forbidden status changes, and invalid status validation;
- Testcontainers dependency alignment at version `1.21.3` for the current Docker environment.

Current limitations:

- profile editing is implemented for display name, about text, and comma-separated skills; profile fields remain intentionally MVP-sized;
- expired or invalid JWTs are treated as anonymous requests by the backend; the client-side session recovery is implemented, but backend integration coverage for this path is still limited;
- legacy demo projects created before authentication may have a null owner and cannot be used for owner-only application status changes;
- production deployment configuration is not implemented yet;
- `ddl-auto: validate` is used with Flyway; the existing local database is baselined with `baseline-on-migrate`;
- the database schema remains intentionally MVP-sized and does not yet include team membership, chat, or notifications.

The authentication milestone, client error handling, Docker first-run flow, profile editing, basic web build validation, and PostgreSQL-backed integration testing are complete. The backend suite now contains 16 passing tests, including 3 Testcontainers/PostgreSQL integration tests. The next planned step is broader manual web/mobile UI validation, followed by production deployment configuration. Do not redesign the existing UI direction. When a listed block is finished, explicitly report that the block is complete to the user.

The development environment is CachyOS/Arch Linux. The required tools are Flutter SDK, Java 21, and Maven. Chromium is optional because the Flutter web app can be run with `flutter run -d web-server` and opened in Firefox.

## Manual validation follow-up — 2026-12-01

The five application/profile fixes are complete: owners cannot apply to their own projects (UI and API); `/api/applications` lists only incoming applications to the current owner's projects; `/api/users/me/applications` lists only the current applicant's outgoing applications and decisions; `/api/users/me/projects` supplies the profile's own projects. New applications require `contacts` (nonblank, max 255); Flyway `V5__add_application_contacts.sql` preserves existing applications with nullable contacts. Contacts are visible only to the sender and project owner. Profile and incoming lists refresh when their tab opens; profile also offers manual refresh. Public profiles are not part of this change.

Verified: 23 backend tests, including 6 PostgreSQL integration tests; 16 Flutter tests; clean Flutter analysis; successful web build; live three-user API smoke for permissions, private lists, contacts and owner acceptance. Broader manual UI validation is still in progress; production deployment remains the subsequent step. The follow-up fixes the Future-returning setState callbacks for incoming-list refresh and status changes; the create-project form now accepts an integer maxMembers >= 2 (including the author), default 4. Widget regressions cover decisions without an app reload, API errors, publication refresh, profile-name refresh and outgoing-application refresh.

## Design Status

The MVP design is complete and approved. The visual rule is 90% black/white/gray with 10% lime `#C8F169` for primary actions and important states. The editable Figma source is [TeamFinder — MVP Design](https://www.figma.com/design/mzZEn4rowc1LECOwYYMlwt). Local references are `design/design-spec.md`, `design/teamfinder-prototype.html`, and `design/teamfinder-screens.html`. Do not replace this direction without discussing it first; continue from the existing screens and components when implementing Flutter UI.

## Build, Test, and Development Commands

Use these commands once modules are initialized:

- `cd app && flutter pub get` — install Flutter dependencies.
- `cd app && flutter run` — run the client on a connected device or emulator.
- `cd app && flutter test` — run Dart and Flutter tests.
- `cd backend && mvn spring-boot:run` — start the backend locally. Maven Wrapper is not yet committed.
- `cd backend && mvn test` — run backend tests.
- `cd backend && mvn -Dapi.version=1.40 test` — run the full backend suite with PostgreSQL Testcontainers on the current Docker daemon.
- `cd backend && mvn verify` — compile and verify the backend.

For a local first run, use three terminals (or start Docker separately first):

```bash
docker compose -f infrastructure/docker-compose.yml up -d
cd backend && mvn spring-boot:run
cd app && flutter run -d web-server --web-hostname 127.0.0.1 --web-port 8081
```

Open the client at `http://127.0.0.1:8081`. Check the API with `curl http://localhost:8080/api/projects`.

On systems where the current shell has not refreshed Docker group membership, run Docker commands through `newgrp docker -c '...'` or start a new login session. The development user must belong to the `docker` group; `sudo` may require the user's password.

The backend uses `DATABASE_URL`, `DATABASE_USERNAME`, `DATABASE_PASSWORD`, and `JWT_SECRET`; see `backend/.env.example`. Existing local databases are preserved by Flyway baseline configuration.

Stop the stack with `docker compose -f infrastructure/docker-compose.yml down`; this removes the container and network but preserves the PostgreSQL volume.

Prefer project wrappers over globally installed versions.

Last verified on 2026-11-27: Flutter analysis/tests passed, `flutter build web` succeeded, all 16 backend tests passed (13 controller tests and 3 PostgreSQL/Testcontainers integration tests), Flyway applied all four migrations in a clean PostgreSQL 16 container, Docker Compose configuration was valid, and the local PostgreSQL/backend/web smoke launch returned `200 OK` from `/api/projects`. Profile editing, authentication, project creation, application creation, owner-only status changes, and invalid status rejection were verified end to end. The integration command requires `-Dapi.version=1.40` because the current Docker daemon requires API 1.40 or newer.

## Coding Style & Naming Conventions

Use 2-space indentation for Dart and 4-space indentation for Java. Follow `dart format` and standard Java/Spring conventions. Dart files use `snake_case.dart`; types use `PascalCase`; methods and variables use `camelCase`. Keep DTOs, services, repositories, and controllers separate.

Before submitting, run `dart format .`, `flutter analyze`, `flutter test`, `mvn test`, and, for web changes, `flutter build web`. The current Flutter SDK reports `material.dart` as deprecated in favor of `material_ui`; this warning is intentionally suppressed until a dedicated Material API migration. Do not reintroduce the old template test or imports such as `material_ui` without checking the current dependency setup.

## Testing Guidelines

Name Flutter tests `_test.dart` and Java tests `*Test.java`. Cover business logic, client behavior, and integration flows for registration, projects, applications, and team membership. Do not commit credentials or depend on a developer-specific database.

## Commit & Pull Request Guidelines

No commit convention is established yet. Use concise imperative messages scoped by module, such as `app: add project feed`. Pull requests should describe the change, list verification commands, link an issue when applicable, and include screenshots for UI changes.

## Security & Configuration

Store secrets in environment files or a secret manager, never in Git. Document variables with an example file. Use HTTPS, hash passwords through backend security, and never log tokens, passwords, or personal data.
