# AGENTS.md

Инструкции для Codex при работе с этим пакетом.

## Точка входа

Порядок чтения:

1. `SKILL.md`
2. нужный файл из `guides/`
3. нужный скрипт из `bin/`

Все guides подряд не читать.

## Режим

Один режим до первой команды:

- `provision-timeweb`
- `full-bootstrap`
- `telegram-only`
- `browser-web-only`
- `desktop-link`
- `codex-login`
- `triage`
- `repair`

Слова `только`, `просто`, `быстро`, `just`, `only` означают: сбросить лишний scope немедленно.

## Правила правок

- `SKILL.md` короткий: маршрутизация, безопасность, перечень скриптов и guides.
- Длинные инструкции — в `guides/`.
- Повторяемые команды — в `bin/`.
- Новые режимы не добавлять, если хватает `repair` или `triage`.
- Одно и то же не дублировать между README, SKILL и guides.

## Безопасность

- Не печатать `.env`, токены, пароли, приватные ключи, cookies.
- Не вешать панель и API на `0.0.0.0`.
- Docker по умолчанию не включать.
- Firewall, SSH и systemd не менять без явного scope.
- Если сервер уже есть — спрашивать только `server_ip` и `server_password`. Если сервера нет — сначала вести по заказу VPS на TimeWeb.

## Проверки после правок

```bash
for f in bin/*.sh; do bash -n "$f" || exit 1; done
python3 -B -c 'import pathlib; [compile(p.read_text(), str(p), "exec") for p in pathlib.Path("bin").glob("*.py")]'
ruby -e 'require "yaml"; YAML.load_file("agents/openai.yaml")'
rg -n '[[:blank:]]$' .
rg -n '^(<<<<<<<|=======|>>>>>>>)' .
```

Если установлен `shellcheck` — прогнать его по `bin/*.sh`.
