# Вход в OpenAI Codex

Применяй, когда Hermes нужен логин в OpenAI/Codex. Пользователю задача формулируется так:

```text
подключить OpenAI Codex OAuth
```

## Цель

Авторизовать того Linux-пользователя, от которого работает Hermes — обычно `hermes`.

## Предусловия

Проверь пользователя и наличие CLI:

```bash
ssh root@HOST 'id hermes'
ssh root@HOST 'sudo -iu hermes bash -lc "command -v codex || true"'
ssh root@HOST 'sudo -iu hermes bash -lc "codex login status || true"'
```

Если `codex` отсутствует и установка согласована — поставь его пользователю `hermes` или системно, по уже принятой на сервере схеме.

## Device auth

Запускай от имени `hermes`:

```bash
ssh root@HOST 'sudo -iu hermes bash -lc "codex login --device-auth"'
```

Передай пользователю только URL и код, которые напечатала команда. Пароль от OpenAI и API-ключ не запрашивай.

## Проверка

```bash
ssh root@HOST 'sudo -iu hermes bash -lc "codex login status"'
ssh root@HOST 'sudo -iu hermes bash -lc "/home/hermes/.local/bin/hermes -z \"Ответь только OK\""'
```

Ожидаемо:

```text
codex login status: logged in
Hermes smoke: OK
```

## Типовые сбои

Не тот пользователь:

```text
OAuth прошёл под root, а systemd запускает Hermes от hermes.
```

Фикс: повторить device auth через `sudo -iu hermes`.

Нет Codex CLI:

```text
codex: command not found
```

Фикс только после согласования установки. Не меняй провайдера модели, чтобы обойти OAuth.

Протухший код устройства:

```text
device code expired
```

Фикс: перезапустить device auth и попросить пользователя пройти его сразу.

## Условие остановки

Останавливайся, когда `codex login status` показывает вход, а минимальный smoke Hermes отвечает `OK`. Telegram, Kanban, панель, браузер и firewall в этом режиме не перенастраиваются.
