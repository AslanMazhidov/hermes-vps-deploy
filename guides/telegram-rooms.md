# Группа и топики Telegram

Эта фаза требует участия пользователя в Telegram. Не делай вид, что её можно закрыть целиком с сервера.

## Что сказать пользователю

Попроси выполнить в клиенте Telegram:

1. Создать новую группу или взять существующую рабочую.
2. Согласиться на превращение в супергруппу, если Telegram спросит.
3. Включить топики: `Информация о группе -> Изменить -> Темы -> Вкл`.
4. Добавить бота Hermes в группу.
5. Выдать боту админа или как минимум право читать и писать в темах.
6. Создать топики:
   - `Ассистент`
   - `Планирование`
   - `Код / DevOps`
   - `Контент`
   - `Мониторинг`
   - `Логи / Ошибки`
7. В каждом топике отправить:
   ```text
   ping
   /status
   /title Hermes Control / <название топика>
   ```
8. После настройки маршрутизации отправить `/profile` и `/status` в каждом топике — отдельными сообщениями.

Важно: в группах командам может требоваться упоминание бота:

```text
/status@your_bot_username
/profile@your_bot_username
```

Если в одном сообщении идут две команды подряд (`/profile` и `/status`), Hermes может обработать только первую. Проси отправлять их раздельно.

## Как получить chat_id и thread_id

Бери самый безопасный доступный способ.

### Вариант A: логи Hermes

После того как пользователь отправил `ping` во все топики:

```bash
journalctl -u hermes-gateway -n 300 --no-pager | grep -Ei 'telegram|chat|thread|topic|message' || true
tail -300 /home/hermes/.hermes/logs/gateway.log | grep -Ei 'telegram|chat|thread|topic|message' || true
```

Ищи:

```text
chat_id=-100...
thread_id=...
```

### Вариант B: Bot API getUpdates

Только если это можно сделать, не печатая токен. В чат токен не вставлять. Запускать на сервере, читая `.env`.

Через скрипт пакета:

```bash
ssh hermes@HOST 'python3 -' < bin/fetch_topic_ids.py
```

Руками то же самое:

```bash
python3 - <<'PY'
from pathlib import Path
from urllib.request import urlopen
from urllib.parse import quote
import json

env = Path('/home/hermes/.hermes/.env').read_text(encoding='utf-8')
token = None
for line in env.splitlines():
    if line.startswith('TELEGRAM_BOT_TOKEN='):
        token = line.split('=', 1)[1].strip().strip('"').strip("'")
        break
if not token:
    raise SystemExit('TELEGRAM_BOT_TOKEN not found')
url = f'https://api.telegram.org/bot{quote(token)}/getUpdates'
data = json.load(urlopen(url, timeout=10))
for item in data.get('result', []):
    msg = item.get('message') or item.get('edited_message') or {}
    chat = msg.get('chat') or {}
    print({
        'chat_id': chat.get('id'),
        'chat_title': chat.get('title'),
        'thread_id': msg.get('message_thread_id'),
        'text': (msg.get('text') or '')[:80],
    })
PY
```

Печатаются ID и обрывки сообщений, но не токен.

## Маппинг топиков на профили

Ожидаемое соответствие:

```text
Ассистент      -> default
Планирование  -> planner
Код / DevOps  -> coder
Контент       -> editor
Мониторинг    -> monitor
Логи / Ошибки -> monitor
```

Форма конфига:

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

Правь YAML парсером. Сначала бэкап конфига:

```bash
cp /home/hermes/.hermes/config.yaml /home/hermes/.hermes/config.yaml.before-telegram-topics-$(date -u +%Y%m%d-%H%M%S)
```

## Перезапуск и валидация

Перезапуск шлюза:

```bash
/home/hermes/.local/bin/hermes gateway restart
```

Если шлюз системный и нужен root:

```bash
sudo HOME=/home/hermes USER=hermes LOGNAME=hermes HERMES_HOME=/home/hermes/.hermes \
  /home/hermes/.local/bin/hermes gateway restart --system
```

Попроси пользователя отправить в каждом топике, по одной команде на сообщение:

```text
/profile
/status
```

Ожидаемо:

```text
Ассистент      -> Profile: default
Планирование  -> Profile: planner
Код / DevOps  -> Profile: coder
Контент       -> Profile: editor
Мониторинг    -> Profile: monitor
Логи / Ошибки -> Profile: monitor
```

Если на обычных текстовых запросах видно `HOME=/root` или пустой `HERMES_HOME` — проверяй окружение systemd и терминальный backend. Источник истины по маршруту и профилю — именно `/profile` и `/status`.
