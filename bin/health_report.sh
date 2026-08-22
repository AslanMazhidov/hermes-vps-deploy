#!/usr/bin/env bash
set -Eeuo pipefail

HERMES_BIN="${HERMES_BIN:-/home/hermes/.local/bin/hermes}"
HERMES_HOME_DIR="${HERMES_HOME:-/home/hermes/.hermes}"

banner() {
  printf '\n=== %s ===\n' "$1"
}

scrub() {
  sed -E \
    -e 's/(token=|access_token=|session=)[^[:space:]]+/\1[redacted]/g' \
    -e 's/(TELEGRAM_BOT_TOKEN=).+/\1[redacted]/g' \
    -e 's/(API_SERVER_KEY=).+/\1[redacted]/g' \
    -e 's/([A-Za-z0-9_]*(API_KEY|TOKEN|SECRET|PASSWORD)[A-Za-z0-9_]*: )[A-Za-z0-9._~+\/=-]+/\1[redacted]/g'
}

show() {
  printf '$ %s\n' "$*"
  "$@" 2>&1 | scrub || true
}

show_shell() {
  printf '$ %s\n' "$*"
  sh -c "$*" 2>&1 | scrub || true
}

banner "binary"
if [ ! -x "$HERMES_BIN" ]; then
  echo "Hermes binary not found at $HERMES_BIN"
  exit 1
fi
show "$HERMES_BIN" --version

banner "config"
show "$HERMES_BIN" config check

banner "doctor"
show "$HERMES_BIN" doctor

banner "gateway"
show "$HERMES_BIN" gateway status
show_shell 'systemctl is-active hermes-gateway || true'

banner "profiles"
show "$HERMES_BIN" profile list
for profile in default planner coder editor monitor; do
  if [ "$profile" = "default" ]; then
    soul_path="$HERMES_HOME_DIR/SOUL.md"
  else
    soul_path="$HERMES_HOME_DIR/profiles/$profile/SOUL.md"
  fi
  if [ -f "$soul_path" ]; then
    printf '%s SOUL.md: present\n' "$profile"
  else
    printf '%s SOUL.md: missing\n' "$profile"
  fi
done

banner "owner profile"
for entry in "USER.md:$HERMES_HOME_DIR/memories/USER.md:1375" "MEMORY.md:$HERMES_HOME_DIR/memories/MEMORY.md:2200"; do
  label="${entry%%:*}"
  rest="${entry#*:}"
  owner_path="${rest%:*}"
  owner_limit="${rest##*:}"
  if [ -f "$owner_path" ]; then
    printf '%s: present (%s/%s chars)\n' "$label" "$(wc -m < "$owner_path" | tr -d ' ')" "$owner_limit"
  else
    printf '%s: missing\n' "$label"
  fi
done

banner "kanban"
show "$HERMES_BIN" kanban boards list
show "$HERMES_BIN" kanban stats
show "$HERMES_BIN" kanban assignees

banner "dashboard"
show "$HERMES_BIN" dashboard --status
show_shell "ss -ltnp 2>/dev/null | grep ':9119' || true"
show_shell "python3 - <<'PY'
from urllib.request import urlopen
for url in ['http://127.0.0.1:9119/', 'http://127.0.0.1:9119/api/dashboard/plugins']:
    try:
        with urlopen(url, timeout=5) as r:
            print(url, r.status, r.headers.get('content-type'))
    except Exception as e:
        print(url, 'unavailable:', e)
PY"

banner "recent gateway logs"
show_shell "journalctl -u hermes-gateway -n 80 --no-pager | grep -Ei 'telegram connected|kanban dispatcher|error|warning' || true"

banner "result"
echo "Health report complete. Review the warnings above before calling the server ready."
