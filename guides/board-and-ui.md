# Kanban и панель

## Инициализация Kanban

```bash
/home/hermes/.local/bin/hermes kanban init
/home/hermes/.local/bin/hermes kanban boards list
/home/hermes/.local/bin/hermes kanban stats
/home/hermes/.local/bin/hermes kanban assignees
```

Диспетчер должен быть встроен в шлюз:

```bash
/home/hermes/.local/bin/hermes config set kanban.dispatch_in_gateway true
/home/hermes/.local/bin/hermes gateway restart
/home/hermes/.local/bin/hermes gateway status
```

Если перезапуск системного шлюза требует root:

```bash
sudo HOME=/home/hermes USER=hermes LOGNAME=hermes HERMES_HOME=/home/hermes/.hermes \
  /home/hermes/.local/bin/hermes gateway restart --system
```

## Smoke-задача

Через скрипт пакета:

```bash
ssh hermes@HOST 'bash -s -- --assignee planner' < bin/check_kanban.sh
```

Руками то же самое — детерминированная тестовая задача:

```bash
/home/hermes/.local/bin/hermes kanban create "test: planner handshake" \
  --assignee planner \
  --body "Ответь коротко: Kanban planner worker работает. Ничего не меняй." \
  --idempotency-key codex-kanban-planner-handshake \
  --max-runtime 5m \
  --json
```

Подожди один интервал диспетчера, затем:

```bash
/home/hermes/.local/bin/hermes kanban show <task_id>
/home/hermes/.local/bin/hermes kanban runs <task_id>
/home/hermes/.local/bin/hermes kanban log <task_id> | tail -120
```

Ожидаемо: статус `done`, запуск `completed`, профиль `planner`.

## Повседневные команды

```bash
hermes kanban list
hermes kanban stats
hermes kanban show <task_id>
hermes kanban tail <task_id>
hermes kanban log <task_id>
hermes kanban create "title" --assignee coder --body "..."
```

## Панель

Панель — отдельный веб-процесс, а не шлюз.

Через скрипт пакета:

```bash
ssh hermes@HOST 'bash -s -- --yes-build' < bin/launch_dashboard.sh
```

Скрипт отказывается от публичных адресов привязки и требует `--yes-build` до первой установки зависимостей и сборки.

Безопасный ручной старт:

```bash
export PATH="/home/hermes/.hermes/node/bin:$PATH"
nohup /home/hermes/.local/bin/hermes dashboard --host 127.0.0.1 --port 9119 --no-open \
  > /home/hermes/.hermes/logs/dashboard.log 2>&1 &
```

Проверка:

```bash
/home/hermes/.local/bin/hermes dashboard --status
ss -ltnp | grep ':9119'
python3 - <<'PY'
from urllib.request import urlopen
for url in ['http://127.0.0.1:9119/', 'http://127.0.0.1:9119/api/dashboard/plugins']:
    with urlopen(url, timeout=5) as r:
        print(url, r.status, r.headers.get('content-type'))
PY
```

В списке плагинов должен быть `kanban`.

## Проверять UI, а не только бэкенд

API Kanban может быть здоровым, а страница в браузере — пустой, потому что развалился фронтенд-бандл панели. Проверяй по порядку:

1. SSH-туннель слушает на локальной машине.
2. Удалённая панель отвечает на `/api/status`.
3. `/api/dashboard/plugins` содержит плагин `kanban`.
4. `/dashboard-plugins/kanban/dist/index.js` и `style.css` отдают 200.
5. В консоли браузера нет ошибок разрешения модулей.
6. В DOM есть `.hermes-kanban` с колонками и карточками.

Для API-проб используй внедрённый в страницу токен сессии. Токен не печатать:

```bash
python3 - <<'PY'
import re, urllib.request
base = "http://127.0.0.1:9119"
html = urllib.request.urlopen(base + "/kanban", timeout=10).read().decode()
token = re.search(r'__HERMES_SESSION_TOKEN__="([^"]+)"', html).group(1)
headers = {"X-Hermes-Session-Token": token}
for path in ["/api/dashboard/plugins", "/api/plugins/kanban/boards", "/api/plugins/kanban/board"]:
    req = urllib.request.Request(base + path, headers=headers)
    with urllib.request.urlopen(req, timeout=10) as r:
        print(path, r.status, r.headers.get("content-type"))
PY
```

Если панель поднимает сторож с флагом `--skip-build`, считай `web_dist` артефактом, который может протухнуть. Сторож удержит процесс живым, но не починит сломанный бандл: сначала пересобери `web_dist`, потом перезапусти сторожа или панель. Перед пересборкой сделай бэкап `web_dist`. Если нужен `npm install`, спрашивай явное разрешение и для ремонта только панели предпочитай `npm install --ignore-scripts` — иначе нативные пакеты вроде `node-pty` упадут при отсутствии `make`.

Туннель с Mac:

```bash
ssh -N -L 9119:127.0.0.1:9119 hermes@HOST
```

Опционально в `~/.ssh/config`:

```sshconfig
Host hermes-dashboard
  HostName HOST
  User hermes
  LocalForward 9119 127.0.0.1:9119
  ServerAliveInterval 30
  ServerAliveCountMax 3
```

Затем:

```bash
ssh -N hermes-dashboard
```

Открыть `http://127.0.0.1:9119`.

Остановка:

```bash
/home/hermes/.local/bin/hermes dashboard --stop
```
