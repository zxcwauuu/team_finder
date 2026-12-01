# TeamFinder · System 03

Чёрная основа, белый текст, до 10% лаймового акцента `#C8F169`. Manrope подключён локально с лицензией OFL.

- [system.html](system.html) — дизайн-система по процессу taste-skill: композиция split, реальный UI, компоненты и анимационный момент.
- [teamfinder-screens.html](teamfinder-screens.html) — адаптивный интерактивный стенд всех 11 экранов.
- [teamfinder-prototype.html](teamfinder-prototype.html) — вход в ленту с теми же экранами и обработчиками.
- [teamfinder-theme.css](teamfinder-theme.css) — общие токены и оформление HTML.
- [design-spec.md](design-spec.md) — спецификация системы.
- [redesign-plan.md](redesign-plan.md) — план, результаты подбора taste-skill и ограничения сценариев.
- [design-review.md](design-review.md) — результаты проверок и оставшиеся ограничения.
- [figma-import](figma-import/README.md) — подготовленный пакет нативных Figma-слоёв: прямая синхронизация остановлена лимитом MCP на Starter-плане.

Flutter использует ту же палитру, локальный Manrope и общую тему в `app/lib/theme.dart`. На широких экранах — боковая навигация и сетка проектов, на мобильных — нижняя навигация и одна колонка.

Для просмотра запустите из корня репозитория `python3 -m http.server 8090 --bind 127.0.0.1`, откройте `http://127.0.0.1:8090/design/system.html`. HTML — демонстрационный стенд; реальные API-сценарии реализованы во Flutter.

[Figma-источник](https://www.figma.com/design/mzZEn4rowc1LECOwYYMlwt). Редакция 03 подготовлена локально, но ещё не записана в файл из-за лимита сервиса.
