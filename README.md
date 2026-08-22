# Hermes VPS Deploy

Пакет для заказа сервера, установки, ремонта и поддержки Hermes Agent на VPS.

Базовый сценарий: пользователь либо заказывает сервер на TimeWeb по инструкции, либо сразу даёт IP и пароль. Дальше агент подключается сам, диагностирует состояние, выбирает узкий режим и не лезет в лишние подсистемы.

## Что умеет

- Провести пользователя через заказ VPS на TimeWeb под нужную конфигурацию.
- Установить Hermes на чистый VPS без Docker.
- Настроить systemd-шлюз.
- Подключить Telegram.
- Подключить OpenAI Codex OAuth.
- Проверить браузер и веб-инструменты.
- Открыть панель через SSH-туннель.
- Связать локальный Hermes с серверным.
- Быстро диагностировать проблемы у пользователей.

## Быстрый старт

Если сервера нет — `guides/timeweb-provisioning.md`: тариф от 2 vCPU / 4 ГБ / 40 ГБ NVMe, Ubuntu 24.04, публичный IPv4, root-пароль.

Когда сервер есть, спрашивать только:

```text
server_ip
server_password
```

Дальше по умолчанию:

```bash
ssh root@SERVER_IP
```

SSH-пользователя, ключ, ОС, Docker, firewall, панель и настройки Telegram заранее не спрашивать. Сначала подключиться и определить состояние.

## Режимы

| Режим | Когда | Первый шаг |
| --- | --- | --- |
| `provision-timeweb` | «сервера ещё нет» | `guides/timeweb-provisioning.md` |
| `triage` | «что-то не работает» | `bin/quick_triage.sh` |
| `full-bootstrap` | чистый VPS, установка с нуля | `bin/provision_hostmode.sh --yes` |
| `telegram-only` | не работает Telegram | `bin/check_telegram.sh` |
| `browser-web-only` | не работает браузер или веб-поиск | `bin/check_browser_web.sh` |
| `codex-login` | нужно залогинить OpenAI Codex | `guides/codex-login.md` |
| `desktop-link` | локальный Hermes должен открыть серверный | `bin/open_tunnel.sh --host HOST` |
| `repair` | один конкретный симптом | `guides/symptom-map.md` |

Перед изменениями агент фиксирует:

```text
Режим:
Что можно менять:
Что нельзя менять:
Чем проверяю:
Когда останавливаюсь:
```

## Скрипты

| Скрипт | Назначение | Меняет сервер |
| --- | --- | --- |
| `survey_host.sh` | read-only инвентаризация VPS | Нет |
| `quick_triage.sh` | быстрый вердикт для поддержки | Нет |
| `health_report.sh` | подробная проверка Hermes | Нет |
| `provision_hostmode.sh` | установка Hermes без Docker | Да, только с `--yes` |
| `rebuild_unit.sh` | обновить `hermes-gateway.service` | Да, только с `--yes` |
| `check_telegram.sh` | проверить токен бота через Bot API | Нет |
| `check_browser_web.sh` | проверить браузер и веб-инструменты | Нет |
| `launch_dashboard.sh` | поднять панель на loopback | Да |
| `open_tunnel.sh` | локальный SSH-туннель к серверу | Только локальный туннель |
| `fetch_topic_ids.py` | собрать `chat_id/thread_id` Telegram | Нет |
| `apply_role_files.py` | записать `SOUL.md` профилей | Да, кроме `--dry-run` |
| `check_owner_profile.sh` | проверить память владельца (`USER.md`, `MEMORY.md`) | Нет |
| `check_kanban.sh` | проверить Kanban-диспетчер | Да, создаёт smoke-задачу |
| `snapshot_config.sh` | бэкап конфигов | Да, пишет бэкап |

## Типовой поток

Диагностика:

```bash
ssh root@HOST 'bash -s' < bin/quick_triage.sh
```

Установка без Docker:

```bash
ssh root@HOST 'bash -s -- --yes' < bin/provision_hostmode.sh
```

Telegram:

```bash
ssh root@HOST 'bash -s' < bin/check_telegram.sh
```

Браузер и веб:

```bash
ssh hermes@HOST 'bash -s' < bin/check_browser_web.sh
```

Мост на десктоп:

```bash
bin/open_tunnel.sh --host HOST
```

## Для Claude Code

Начинай с [CLAUDE.md](./CLAUDE.md), затем [SKILL.md](./SKILL.md). Правило то же: выбрать один режим, выполнить только его, проверить только его scope.

## Для Codex

Основной вход — [SKILL.md](./SKILL.md). При работе с этой папкой как с проектом дополнительно читай [AGENTS.md](./AGENTS.md): не раздувать `SKILL.md`, сценарии держать в `guides/`, повторяемые команды — в `bin/`, секреты не печатать.

## Guides

- `timeweb-provisioning.md` — заказ сервера на TimeWeb.
- `playbook.md` — рецепты и фазы установки.
- `intake.md` — что спрашивать у пользователя.
- `owner-profile.md` — встроенная память Hermes и промпт-интервью для профиля владельца.
- `symptom-map.md` — симптом → причина → проверка → фикс.
- `codex-login.md` — device auth OpenAI Codex.
- `laptop-link.md` — локальный десктоп к серверному Hermes.
- `telegram-rooms.md` — топики Telegram и маршрутизация.
- `config-recipes.md` — безопасные фрагменты конфига.
- `board-and-ui.md` — Kanban и панель.
- `diagnostics.md` — подробные разборы поломок.

## Безопасность

- Не печатать `.env`, токены, пароли, приватные ключи, cookies.
- Панель и API наружу не открывать: только `127.0.0.1` и SSH-туннель.
- Docker по умолчанию не использовать.
- Для пользователей по умолчанию просить только IP и пароль сервера.
- Установка пакетов, изменения systemd и bootstrap требуют явного подтверждения.
- Никогда не запрашивать доступ к аккаунту TimeWeb, данные карты и коды подтверждения.

## Проверка пакета

```bash
for f in bin/*.sh; do bash -n "$f" || exit 1; done
python3 -B -c 'import pathlib; [compile(p.read_text(), str(p), "exec") for p in pathlib.Path("bin").glob("*.py")]'
ruby -e 'require "yaml"; YAML.load_file("agents/openai.yaml")'
rg -n '[[:blank:]]$' .
rg -n '^(<<<<<<<|=======|>>>>>>>)' .
```

`shellcheck` полезен, но не обязателен.
