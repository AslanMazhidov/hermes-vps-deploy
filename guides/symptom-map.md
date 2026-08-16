# Карта симптомов

Применяй после `bin/quick_triage.sh` или когда пользователь описал симптом. Бери наименьший подходящий фикс и останавливайся после проверки.

| Симптом или вердикт | Вероятная причина | Проверка | Минимальный фикс | Как убедиться |
| --- | --- | --- | --- | --- |
| `HERMES_NOT_INSTALLED` | Чистый VPS или не тот пользователь | `id hermes; ls -l /home/hermes/.local/bin/hermes` | После согласования — `provision_hostmode.sh --yes` | `quick_triage.sh` показывает `HERMES_OK` |
| `GATEWAY_DOWN` | Сервис остановлен или юнит протух | `systemctl status hermes-gateway --no-pager -l` | `rebuild_unit.sh --yes`, затем перезапуск сервиса | `systemctl is-active hermes-gateway` |
| `OPENAI_CODEX_AUTH_MISSING` | Вход в Codex не доведён под пользователем `hermes` | `sudo -iu hermes codex login status` | Читать `codex-login.md`, device auth от `hermes` | Минимальный smoke Hermes отвечает `OK` |
| `TELEGRAM_ENV_MISSING` | В `.env` нет токена или allowlist | `check_telegram.sh` | Записать `.env` с токеном и разрешённым пользователем, `chmod 600`, перезапустить шлюз | `TELEGRAM_TOKEN_OK` |
| `TELEGRAM_TOKEN_INVALID` | Битый токен или отозванный бот | `check_telegram.sh` | Запросить свежий токен, обновить `.env`, перезапустить шлюз | `TELEGRAM_TOKEN_OK` |
| `BROWSER_NOT_READY` | Нет `agent-browser` или Chromium | `check_browser_web.sh --browser-only` | После согласования установки — прогнать post-setup браузера | `BROWSER_SMOKE_OK` |
| `WEB_NOT_READY` | Toolset веба выключен или инструмента нет в рантайме | `check_browser_web.sh --web-only` | Включить `web` в toolset нужной платформы, при необходимости перезапустить шлюз | `WEB_SMOKE_OK` |
| `DASHBOARD_DOWN` | Процесс панели не запущен | `sudo -iu hermes hermes dashboard --status` | `launch_dashboard.sh --yes-build` на loopback | `curl 127.0.0.1:9119` отдаёт HTML |
| `DESKTOP_BRIDGE_DOWN` | Туннель не поднят или порт не тот | `curl http://127.0.0.1:9119/` на локальной машине | `open_tunnel.sh --host HOST` | Локальный curl отдаёт HTML |
| `HOME_ROOT_MISMATCH` | Сервис сгенерирован или запущен в root-окружении | `systemctl cat hermes-gateway` | Пересобрать юнит с `HOME=/home/hermes HERMES_HOME=/home/hermes/.hermes` | Терминальный инструмент показывает ожидаемый workspace |
| `KANBAN_TIMEOUT` | Воркер ждёт approvals или задача зависла | Смотреть лог задачи в `~/.hermes/kanban/logs` | Чинить, только если Kanban был в запросе; иначе доложить как вне scope | Назначенная smoke-задача завершилась |

## Правила

- Не запускай полный bootstrap ради одного вердикта ремонта.
- Не публикуй панель или API наружу ради локального доступа.
- Не переключай провайдера модели, чтобы обойти OAuth OpenAI Codex.
- Не проси у пользователя дополнительные данные, если фикс из таблицы не требует его собственного токена или действия с device auth.
