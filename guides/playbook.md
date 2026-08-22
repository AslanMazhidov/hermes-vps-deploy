# Плейбук установки Hermes на VPS

## Быстрый выбор режима

До первой команды классифицируй запрос:

```text
provision-timeweb   сервера ещё нет, нужно заказать VPS
full-bootstrap      полная установка боевого сервера
telegram-only       настройка или ремонт Telegram-шлюза
browser-web-only    настройка или ремонт браузера и веб-поиска
desktop-link        локальный Hermes подключается к серверному
repair              одна конкретная поломка
```

Во всех режимах кроме `full-bootstrap` пропускай профили, Kanban, сборку панели и широкие health-проверки, если они не нужны прямо для симптома.

Если сервера нет — сначала `guides/timeweb-provisioning.md`.

Для установки пользователю сначала прочитай `intake.md`. Дефолтный набор вопросов — только:

```text
server_ip
server_password
```

Не спрашивай заранее SSH-пользователя, ключ, ОС и предпочтения по настройке. Определяй это после подключения, дефолтный SSH-пользователь — `root`, пока пользователь не сказал иначе.

По обращениям в поддержку сначала быстрый прогон:

```bash
ssh root@HOST 'bash -s' < bin/quick_triage.sh
```

Дальше через `symptom-map.md` переводи вердикт или симптом в минимальный ремонт.

## Чек-лист scope

Пиши до изменений:

```text
Режим:
Что можно менять:
Что нельзя менять:
Чем проверяю:
Когда останавливаюсь:
```

## Готовые рецепты

Бери рецепт целиком, не пересобирай workflow заново.

### browser-web-only

Цель: включить или починить только браузер и веб-поиск.

```bash
ssh hermes@HOST '/home/hermes/.local/bin/hermes tools post-setup agent_browser || true'
ssh hermes@HOST 'bash -s' < bin/check_browser_web.sh
```

Можно менять: браузерный рантайм, toolset браузера и веба, зависимости Chromium.

Нельзя менять: Telegram, Kanban, профили, firewall, публикацию панели.

Останов: оба smoke прошли либо назван точный сбойный слой.

### telegram-only

Цель: включить или починить только Telegram-шлюз.

```bash
ssh root@HOST 'bash -s' < bin/check_telegram.sh
ssh hermes@HOST '/home/hermes/.local/bin/hermes gateway status || true'
ssh hermes@HOST 'systemctl status hermes-gateway --no-pager -l || true'
ssh hermes@HOST 'journalctl -u hermes-gateway -n 120 --no-pager || true'
```

Можно менять: Telegram-поля `.env`, конфиг шлюза, перезапуск systemd-сервиса.

Нельзя менять: модельный рантайм, браузер и веб, Kanban, профили, сборку панели.

Останов: `/status` отвечает в Telegram либо изолирована ошибка Bot API или шлюза.

### desktop-link

Цель: подключить локальный Hermes к серверной панели/API через SSH.

```bash
bin/open_tunnel.sh --host HOST
curl -sS http://127.0.0.1:9119/ | head
```

Можно менять: только локальный процесс SSH-туннеля.

Нельзя менять: переустановка Hermes, Telegram, Kanban, firewall, публичные адреса привязки.

Останов: локальный URL туннеля отдаёт HTML или health-ответ Hermes, либо назван отсутствующий слушатель на сервере.

### codex-login

Цель: залогинить пользователя `hermes` в OpenAI Codex через device auth.

```bash
ssh root@HOST 'sudo -iu hermes bash -lc "codex login --device-auth"'
ssh root@HOST 'sudo -iu hermes bash -lc "codex login status"'
ssh root@HOST 'sudo -iu hermes bash -lc "/home/hermes/.local/bin/hermes -z \"Ответь только OK\""'
```

Можно менять: файлы авторизации OpenAI/Codex пользователя `hermes`.

Нельзя менять: Telegram, Kanban, панель, firewall, миграцию модели или провайдера — если только сбой авторизации этого не требует и пользователь не согласился.

Останов: `codex login status` показывает вход, минимальный smoke Hermes отвечает `OK`.

### full-bootstrap

Цель: полная установка боевого сервера.

```bash
ssh root@HOST 'bash -s' < bin/survey_host.sh
ssh root@HOST 'bash -s -- --yes' < bin/provision_hostmode.sh
ssh root@HOST 'bash -s -- --yes' < bin/rebuild_unit.sh
ssh hermes@HOST 'bash -s' < bin/health_report.sh
```

Можно менять: пользователя и workspace, установку Hermes, host/no-Docker конфиг, шлюз, профили, Telegram, привязку панели к localhost.

Нельзя менять: публичную публикацию панели и API, широкий env passthrough, деструктивную чистку через shell, Docker без явного запроса.

Останов: установка проверена, оставшиеся предупреждения названы.

## Фаза 0: безопасная инвентаризация

Запускается от root или пользователя с sudo, но firewall пока не трогаем.

Через скрипт пакета:

```bash
ssh hermes@HOST 'bash -s' < bin/survey_host.sh
```

Руками то же самое:

```bash
lsb_release -a || cat /etc/os-release
uname -a
free -h
df -h
ss -tulpn
systemctl list-units '*wg*' '*openvpn*' '*vpn*' --no-pager
wg show || true
ufw status verbose || true
iptables-save | sed -n '1,160p' || true
nft list ruleset | sed -n '1,200p' || true
systemctl list-units 'hermes*' --no-pager || true
```

Состояние Hermes:

```bash
whoami
command -v hermes || true
/home/hermes/.local/bin/hermes --version || true
/home/hermes/.local/bin/hermes config check || true
/home/hermes/.local/bin/hermes doctor || true
/home/hermes/.local/bin/hermes gateway status || true
/home/hermes/.local/bin/hermes profile list || true
```

## Фаза 1: пользователь, workspace, host-исполнение

Целевая раскладка:

```text
пользователь:  hermes
дом:           /home/hermes/.hermes
workspace:     /srv/hermes-workspace
сервис:        hermes-gateway.service от имени hermes
```

Каталоги и владение:

```bash
sudo mkdir -p /srv/hermes-workspace /home/hermes/.hermes/cache/documents
sudo chown -R hermes:hermes /srv/hermes-workspace /home/hermes/.hermes
```

Для host/no-Docker держи исполнение команд Hermes внутри выделенного workspace и не прокидывай переменные окружения в агентские шеллы. Настраивается после установки:

```bash
/home/hermes/.local/bin/hermes config set terminal.backend local
/home/hermes/.local/bin/hermes config set terminal.cwd /srv/hermes-workspace
/home/hermes/.local/bin/hermes config set terminal.env_passthrough '[]'
```

## Фаза 2: установка без root-хранилища

Не запускай `curl | bash` от root для основной установки. Скачай скрипт, просмотри, выполни от `hermes`:

```bash
sudo -iu hermes
curl -fsSL https://hermes-agent.nousresearch.com/install.sh -o /tmp/hermes-install.sh
sed -n '1,180p' /tmp/hermes-install.sh
bash /tmp/hermes-install.sh --skip-browser
~/.local/bin/hermes doctor
~/.local/bin/hermes setup
```

Если Hermes уже стоит — не переустанавливай вслепую, сначала осмотри:

```bash
/home/hermes/.local/bin/hermes --version
/home/hermes/.local/bin/hermes doctor
```

## Фаза 3: сервис шлюза

Ставь или обновляй системный шлюз от root, но с принудительным окружением пользователя Hermes:

```bash
sudo HOME=/home/hermes USER=hermes LOGNAME=hermes HERMES_HOME=/home/hermes/.hermes \
  /home/hermes/.local/bin/hermes gateway restart --system
```

Либо скриптом после явного подтверждения:

```bash
ssh root@HOST 'bash -s -- --yes' < bin/rebuild_unit.sh
```

Проверка:

```bash
/home/hermes/.local/bin/hermes gateway status
systemctl cat hermes-gateway
systemctl status hermes-gateway --no-pager -l
journalctl -u hermes-gateway -n 120 --no-pager
```

Если статус говорит, что юнит устарел — сравни сгенерированный и установленный юнит и обнови с тем же `HOME`/`HERMES_HOME`.

## Фаза 4: профили

```bash
/home/hermes/.local/bin/hermes profile create planner --clone default || true
/home/hermes/.local/bin/hermes profile create coder --clone default || true
/home/hermes/.local/bin/hermes profile create editor --clone default || true
/home/hermes/.local/bin/hermes profile create monitor --clone default || true
/home/hermes/.local/bin/hermes profile list
```

Файлы `SOUL.md` бери из `role-files.md` или пиши скриптом:

```bash
ssh hermes@HOST 'python3 - --dry-run' < bin/apply_role_files.py
ssh hermes@HOST 'python3 - --workspace-agents /srv/hermes-workspace/AGENTS.md' < bin/apply_role_files.py
```

Сначала `--dry-run`, если пользователь ещё не согласовал запись ролевых файлов.

## Фаза 4b: топики Telegram

Если нужна маршрутизация топик → профиль, остановись и попроси пользователя создать группу и топики руками. Точный пользовательский чек-лист, сбор ID, маппинг в конфиге, перезапуск и валидация — в `telegram-rooms.md`.

## Фаза 4d: профиль владельца

Только когда Telegram уже отвечает и профили созданы. Фаза необязательная.

Интервью проводит сам Hermes, не ты. Выдай пользователю промпт из
`owner-profile.md`, попроси вставить его боту и вернуться со словом «готово»
или «пропустить». Сам ничего личного не спрашивай.

Hermes сохраняет ответы в свою встроенную память: `memories/USER.md` и
`memories/MEMORY.md`. Оба файла попадают в системный промпт сами. Имена
фиксированы, другие файлы Hermes не читает.

После «готово» разложи память по ролевым профилям (команда — в `owner-profile.md`,
клон их не подхватил, потому что профили созданы раньше) и проверь:

```bash
ssh hermes@HOST 'bash -s' < bin/check_owner_profile.sh
```

Содержимое памяти не читай и в чат не выводи — скрипт печатает только заполнение
против лимитов. Живая проверка и разбор `missing` — в `owner-profile.md`.

Если пользователь пропустил, добавь в финальный отчёт строку
`Профиль владельца: не заполнен, промпт — guides/owner-profile.md`.

## Фаза 4c: мост на десктоп

Только для режима `desktop-link`. Читай `laptop-link.md` и держи работу узкой:

```bash
ssh hermes@HOST '/home/hermes/.local/bin/hermes dashboard --status || true'
ssh hermes@HOST "ss -ltnp | grep -E ':(9119|9120|3000|8000)' || true"
bin/open_tunnel.sh --host HOST
curl -sS http://127.0.0.1:9119/ | head
```

Telegram, Kanban, модельный рантайм и firewall в этом режиме не трогаются.

## Фаза 5: проверка

Минимальный финальный набор через скрипт:

```bash
ssh hermes@HOST 'bash -s' < bin/health_report.sh
```

Опциональный smoke Kanban-диспетчера:

```bash
ssh hermes@HOST 'bash -s -- --assignee planner' < bin/check_kanban.sh
```

Руками то же самое:

```bash
/home/hermes/.local/bin/hermes config check
/home/hermes/.local/bin/hermes doctor
/home/hermes/.local/bin/hermes gateway status
/home/hermes/.local/bin/hermes profile list
/home/hermes/.local/bin/hermes kanban stats || true
```

Для узких режимов проверяй только сам режим:

```text
telegram-only:    /status в Telegram либо статус шлюза плюс проверка Bot API
browser-web-only: один браузерный smoke плюс один веб-smoke
desktop-link:     локальный curl или браузер через SSH-туннель
repair:           ровно та команда или симптом, что упали
```

В топиках Telegram команды отправляются по одной на сообщение:

```text
/profile
/status
```

Ожидаемая карта профилей:

```text
Ассистент      -> default
Планирование  -> planner
Код / DevOps  -> coder
Контент       -> editor
Мониторинг    -> monitor
Логи / Ошибки -> monitor
```
