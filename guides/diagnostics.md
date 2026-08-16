# Разбор поломок

Читай до того, как менять больше одной вещи. Возьми точный симптом, определи слой, сделай одну минимальную проверку.

Для обращений в поддержку начинай с:

```bash
bin/quick_triage.sh
```

Затем через `symptom-map.md` подбери наименьший подходящий фикс.

Для узких проверок бери отдельные smoke-скрипты:

```bash
bin/check_telegram.sh
bin/check_browser_web.sh
```

## `hermes: command not found` внутри терминального инструмента Hermes

Вероятная причина: в PATH сервиса нет `/home/hermes/.local/bin`, либо терминальный backend работает не в том окружении.

Проверка из самого инструмента:

```bash
pwd
whoami
echo "$HOME"
command -v hermes || true
```

Ожидаемая база для host/no-Docker:

```text
HOME=/home/hermes
PWD=/srv/hermes-workspace
hermes доступен как /home/hermes/.local/bin/hermes
```

Проверка хоста через SSH:

```bash
ssh hermes@HOST '/home/hermes/.local/bin/hermes --version && /home/hermes/.local/bin/hermes gateway status'
```

## `/profile` отвечает верно, а обычные запросы — нет

Если `/profile` говорит `planner`, но текстовый запрос сообщает `HOME=/root` или пустой `HERMES_HOME`, скорее всего сервис стартовал в чужом окружении или юнит протух.

Источник истины:

```text
/profile
/status
```

Не используй `HOME` из терминала как доказательство маршрутизации профиля. `User`, `HOME` и `HERMES_HOME` в systemd проверяй отдельно.

## `Installed gateway service definition is outdated`

Вероятная причина: системный юнит сгенерирован из окружения root либо изменились пути установки Hermes.

Обновление от root в окружении пользователя Hermes:

```bash
sudo HOME=/home/hermes USER=hermes LOGNAME=hermes HERMES_HOME=/home/hermes/.hermes \
  /home/hermes/.local/bin/hermes gateway restart --system
```

Или:

```bash
sudo bin/rebuild_unit.sh --yes
```

Проверка:

```bash
/home/hermes/.local/bin/hermes gateway status
python3 - <<'PY'
import hermes_cli.gateway as g
print(g.systemd_unit_is_current(system=True))
PY
```

Ожидаемо: предупреждения об устаревании нет, печатается `True`.

## Панель не открывается

Разведи слои:

```bash
/home/hermes/.local/bin/hermes dashboard --status
ss -ltnp | grep ':9119' || true
curl -sS http://127.0.0.1:9119/ | head
tail -120 /home/hermes/.hermes/logs/dashboard.log
```

Частые причины:

- процесс панели не запущен;
- первую сборку веб-интерфейса ни разу не разрешали;
- на локальной машине не поднят туннель;
- порт `9119` локально занят другим процессом;
- панель привязана к localhost сервера, а браузер стучится с локальной машины без SSH-туннеля.

Безопасный старт:

```bash
bin/launch_dashboard.sh --yes-build
```

Туннель с Mac:

```bash
ssh -N -L 9119:127.0.0.1:9119 hermes@HOST
```

Открыть: `http://127.0.0.1:9119`.

## Панель пустая или Kanban не рисуется

Не считай, что сломан Kanban. Докажи сбойный слой:

```bash
# Локальная машина: слушает ли SSH-туннель?
lsof -nP -iTCP:9119 -sTCP:LISTEN || true
curl -sS -I http://127.0.0.1:9119/

# Сервер: жива ли панель?
ssh hermes@HOST '/home/hermes/.local/bin/hermes dashboard --status'
ssh hermes@HOST 'curl -fsS http://127.0.0.1:9119/api/status >/dev/null && echo dashboard_ok'
```

Если `/` отдаёт HTML, а `/api/*` — `Unauthorized`, для голого curl это нормально. Достань внедрённый токен сессии, не печатая его:

```bash
python3 - <<'PY'
import re, urllib.request
base = "http://127.0.0.1:9119"
html = urllib.request.urlopen(base + "/kanban", timeout=10).read().decode()
token = re.search(r'__HERMES_SESSION_TOKEN__="([^"]+)"', html).group(1)
req = urllib.request.Request(
    base + "/api/plugins/kanban/board",
    headers={"X-Hermes-Session-Token": token},
)
data = urllib.request.urlopen(req, timeout=10).read().decode()
print("html_ok", "assets/index-" in html)
print("board_ok", '"columns"' in data, len(data))
PY
```

Если консоль браузера пишет `Failed to resolve module specifier "lucide-react"` или `three`, бандл панели сломан. Частые причины:

- панель запущена с `--skip-build` и отдаёт протухший `hermes_cli/web_dist`;
- `node_modules` неполный: например, в `lucide-react` остались только `.map`-файлы, или нет `three/build/`;
- предыдущая упавшая сборка успела записать битый `index-*.js`.

Порядок ремонта:

```bash
ssh hermes@HOST 'bash -s' <<'SH'
set -euo pipefail
export PATH="/home/hermes/.hermes/node/bin:/home/hermes/.local/bin:/usr/local/bin:/usr/bin:/bin:$PATH"
cd /home/hermes/.hermes/hermes-agent
backup="/home/hermes/.hermes/backups/web_dist_$(date -u +%Y%m%d%H%M%S)"
mkdir -p /home/hermes/.hermes/backups
cp -a hermes_cli/web_dist "$backup"

# Требует явного согласия пользователя: npm install качает и выполняет код пакетов.
npm install --ignore-scripts

if [ ! -f node_modules/lucide-react/dist/esm/lucide-react.js ] || [ ! -f node_modules/three/build/three.module.js ]; then
  rm -rf node_modules/lucide-react node_modules/three web/node_modules/lucide-react web/node_modules/three
  npm cache clean --force
  npm install --ignore-scripts --no-save lucide-react@0.577.0 three@0.180.0
fi

cd web
npm run build
if [ -x /home/hermes/.hermes/scripts/ensure-dashboard.sh ]; then
  /home/hermes/.hermes/scripts/ensure-dashboard.sh --restart
else
  /home/hermes/.local/bin/hermes dashboard --stop || true
  nohup /home/hermes/.local/bin/hermes dashboard --host 127.0.0.1 --port 9119 --no-open \
    >> /home/hermes/.hermes/logs/dashboard.log 2>&1 &
fi
SH
```

Дальше проверяй в браузере, а не только curl:

- на странице есть текст `Kanban`;
- существует `.hermes-kanban`;
- JS и CSS плагина загрузились из `/dashboard-plugins/kanban/`;
- новых ошибок в консоли нет;
- `hermes kanban diagnostics` чистый.

## Локальный десктоп не достучится до серверного Hermes

Это `desktop-link`, а не полный ремонт сервера.

Сервис на сервере:

```bash
ssh hermes@HOST '/home/hermes/.local/bin/hermes dashboard --status || true'
ssh hermes@HOST "ss -ltnp | grep -E ':(9119|9120|3000|8000)' || true"
```

Локальный туннель:

```bash
curl -sS http://127.0.0.1:9119/ | head
```

Частые причины:

- туннель не запущен;
- локальный порт не совпадает с URL в конфиге десктопа;
- удалённая панель или API не работают;
- сервис привязан публично вместо localhost;
- десктоп-приложение не поддерживает удалённый URL и должно ходить в панель через туннель.

Публиковать удалённые порты наружу ради этого нельзя.

## Команды в топиках Telegram молчат

Проверь:

1. Бот в группе.
2. У бота есть право читать и писать в темах.
3. Топики включены.
4. Команда отправлена внутри топика, а не в общий чат группы.
5. В группах команде может требоваться упоминание бота:

```text
/status@bot_username
/profile@bot_username
```

Сбор ID без печати токена:

```bash
bin/fetch_topic_ids.py
```

## Задача Kanban висит в `ready`

Проверь шлюз и диспетчер:

```bash
/home/hermes/.local/bin/hermes gateway status
/home/hermes/.local/bin/hermes kanban stats
journalctl -u hermes-gateway -n 120 --no-pager | grep -Ei 'kanban|dispatch|error|warning' || true
```

Ожидаемая строка в логе:

```text
kanban dispatcher: embedded in gateway
```

Smoke:

```bash
bin/check_kanban.sh --assignee planner
```

## Предупреждение о дисковой квоте Docker

Предупреждение:

```text
Docker storage driver does not support per-container disk limits
```

Означает, что на этом storage driver Docker не может применить `container_disk`. Лимиты CPU и памяти при этом работают. Сбоем шлюза это не считается.

## Перед рискованным ремонтом

Сначала бэкап:

```bash
bin/snapshot_config.sh
```

Потом один фикс, при необходимости перезапуск и:

```bash
bin/health_report.sh
```
