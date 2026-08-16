#!/usr/bin/env bash
set -Eeuo pipefail

SVC_USER="${HERMES_USER:-hermes}"
SVC_HOME="${HERMES_HOME:-/home/${SVC_USER}/.hermes}"
DOTENV="${ENV_FILE:-$SVC_HOME/.env}"
HTTP_TIMEOUT="${TIMEOUT_SECONDS:-15}"

help_text() {
  cat <<'EOF'
Usage: check_telegram.sh [--env-file PATH] [--timeout SECONDS]

Validates the Telegram bot configuration without printing the bot token.
Reads TELEGRAM_BOT_TOKEN and TELEGRAM_ALLOWED_USERS from the Hermes .env file.

Options:
  --env-file PATH      .env path. Default: /home/hermes/.hermes/.env.
  --timeout SECONDS    HTTP timeout. Default: 15.
  -h, --help           Show this help.
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --env-file) DOTENV="${2:?missing env file}"; shift 2 ;;
    --timeout) HTTP_TIMEOUT="${2:?missing timeout}"; shift 2 ;;
    -h|--help) help_text; exit 0 ;;
    *) echo "unknown argument: $1" >&2; help_text; exit 2 ;;
  esac
done

case "$HTTP_TIMEOUT" in
  *[!0-9]*|"") echo "Invalid timeout: $HTTP_TIMEOUT" >&2; exit 2 ;;
esac

if [ ! -f "$DOTENV" ]; then
  echo "FAIL TELEGRAM_ENV_MISSING"
  exit 1
fi

python3 - "$DOTENV" "$HTTP_TIMEOUT" <<'PY'
import json
import sys
from pathlib import Path
from urllib import error, request

env_file = Path(sys.argv[1])
http_timeout = int(sys.argv[2])

settings = {}
for raw in env_file.read_text(encoding="utf-8", errors="replace").splitlines():
    entry = raw.strip()
    if not entry or entry.startswith("#") or "=" not in entry:
        continue
    name, val = entry.split("=", 1)
    settings[name.strip()] = val.strip().strip('"').strip("'")

bot_token = settings.get("TELEGRAM_BOT_TOKEN", "")
allowlist = settings.get("TELEGRAM_ALLOWED_USERS", "")

if not bot_token:
    print("FAIL TELEGRAM_TOKEN_MISSING")
    sys.exit(1)

if allowlist:
    print("OK TELEGRAM_ALLOWLIST_PRESENT")
else:
    print("WARN TELEGRAM_ALLOWLIST_MISSING")

endpoint = f"https://api.telegram.org/bot{bot_token}/getMe"
try:
    with request.urlopen(endpoint, timeout=http_timeout) as resp:
        body = json.loads(resp.read().decode("utf-8", errors="replace"))
except error.HTTPError as exc:
    if exc.code in {401, 404}:
        print("FAIL TELEGRAM_TOKEN_INVALID")
    else:
        print(f"FAIL TELEGRAM_API_HTTP_{exc.code}")
    sys.exit(1)
except Exception as exc:
    print(f"FAIL TELEGRAM_API_UNAVAILABLE {exc.__class__.__name__}")
    sys.exit(1)

if body.get("ok") is True:
    bot = body.get("result") or {}
    print("OK TELEGRAM_TOKEN_OK")
    print(f"INFO TELEGRAM_BOT_USERNAME @{bot.get('username') or 'unknown'}")
    sys.exit(0)

print("FAIL TELEGRAM_TOKEN_INVALID")
sys.exit(1)
PY
