# Фрагменты конфига Hermes

## Терминал в host-режиме, без Docker

Правь YAML структурно, а не заменами строк. Секреты живут только в `.env`.

Перед изменением живого конфига сделай бэкап:

```bash
ssh hermes@HOST 'bash -s' < bin/snapshot_config.sh
```

Рекомендуемые фрагменты `~/.hermes/config.yaml`:

```yaml
terminal:
  backend: local
  cwd: /srv/hermes-workspace
  timeout: 180
  env_passthrough: []
  persistent_shell: true
  lifetime_seconds: 300

approvals:
  mode: smart
  cron_mode: deny
  timeout: 60

kanban:
  dispatch_in_gateway: true
  dispatch_interval_seconds: 60
  failure_limit: 2
  worker_log_rotate_bytes: 2097152
  worker_log_backup_count: 1
  auto_decompose: true
  auto_decompose_per_tick: 3
  dispatch_stale_timeout_seconds: 14400
```

## Опциональный Docker-backend

Только если пользователь явно просит контейнерное исполнение:

```yaml
terminal:
  backend: docker
  cwd: /srv/hermes-workspace
  timeout: 180
  env_passthrough: []
  docker_forward_env: []
  docker_env: {}
  docker_mount_cwd_to_workspace: false
  docker_volumes:
    - /home/hermes/.hermes/cache/documents:/output
  container_cpu: 1
  container_memory: 2048
  container_persistent: true
  persistent_shell: true
  lifetime_seconds: 300
```

## Allowlist шлюза

Явный список разрешённых пользователей:

```dotenv
TELEGRAM_BOT_TOKEN=...
TELEGRAM_ALLOWED_USERS=123456789
GATEWAY_ALLOW_ALL_USERS=false
```

Содержимое `.env` не печатать. Проверять только наличие:

```bash
python3 - <<'PY'
from pathlib import Path
p=Path('/home/hermes/.hermes/.env')
print('env_exists=', p.exists())
print('mode=', oct(p.stat().st_mode & 0o777) if p.exists() else 'missing')
PY
```

## Маршрутизация топик → профиль

Если версия Hermes умеет маршрутизацию топиков через `platforms.telegram.extra.group_topics`, форма такая:

```yaml
platforms:
  telegram:
    enabled: true
    extra:
      group_topics:
        - chat_id: -1003972922634
          topics:
            - thread_id: 2
              name: Ассистент
              profile: default
            - thread_id: 3
              name: Планирование
              profile: planner
            - thread_id: 4
              name: Код / DevOps
              profile: coder
            - thread_id: 5
              name: Контент
              profile: editor
            - thread_id: 6
              name: Мониторинг
              profile: monitor
            - thread_id: 7
              name: Логи / Ошибки
              profile: monitor
```

Если установленная версия Hermes этого не поддерживает — не угадывай. Найди в коде существующую поддержку маршрутов и добавь тесты до патча.

## Панель

Панель — отдельный процесс, не шлюз. Стартует только на loopback.

Когда доступен `bin/launch_dashboard.sh` — используй его: он отказывается вешаться на не-loopback адрес и требует `--yes-build`, если веб-интерфейс ещё не собран.

```bash
export PATH="/home/hermes/.hermes/node/bin:$PATH"
nohup /home/hermes/.local/bin/hermes dashboard --host 127.0.0.1 --port 9119 --no-open \
  > /home/hermes/.hermes/logs/dashboard.log 2>&1 &
```

Проверка:

```bash
/home/hermes/.local/bin/hermes dashboard --status
ss -ltnp | grep ':9119'
curl -sS http://127.0.0.1:9119/ | head
curl -sS http://127.0.0.1:9119/api/dashboard/plugins
```

Туннель с Mac:

```sshconfig
Host hermes-dashboard
  HostName SERVER_IP
  User hermes
  LocalForward 9119 127.0.0.1:9119
  ServerAliveInterval 30
  ServerAliveCountMax 3
```

Запуск:

```bash
ssh -N hermes-dashboard
```

Открыть: `http://127.0.0.1:9119`.
