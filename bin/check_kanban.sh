#!/usr/bin/env bash
set -Eeuo pipefail

TARGET_PROFILE="planner"
WAIT_FOR="90"
TASK_TITLE="test: kanban handshake"
TASK_BODY="Ответь коротко: Kanban worker работает. Ничего не меняй."
IDEM_KEY="codex-kanban-handshake"
SVC_BIN="${HERMES_BIN:-/home/hermes/.local/bin/hermes}"

help_text() {
  cat <<'EOF'
Usage: check_kanban.sh [--assignee planner] [--wait 90]

Creates an idempotent Kanban smoke task, waits for the embedded dispatcher,
then checks that the task reached done/completed.
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --assignee) TARGET_PROFILE="${2:?missing assignee}"; shift 2 ;;
    --wait) WAIT_FOR="${2:?missing seconds}"; shift 2 ;;
    -h|--help) help_text; exit 0 ;;
    *) echo "Unknown argument: $1" >&2; help_text; exit 2 ;;
  esac
done

if [ ! -x "$SVC_BIN" ]; then
  echo "Hermes binary not found at $SVC_BIN" >&2
  exit 1
fi

CREATED="$("$SVC_BIN" kanban create "$TASK_TITLE" \
  --assignee "$TARGET_PROFILE" \
  --body "$TASK_BODY" \
  --idempotency-key "$IDEM_KEY-$TARGET_PROFILE" \
  --max-runtime 5m \
  --json)"

TASK_ID="$(TASK_JSON="$CREATED" python3 - <<'PY'
import json
import os
print(json.loads(os.environ["TASK_JSON"])["id"])
PY
)"

echo "task_id=$TASK_ID"
"$SVC_BIN" kanban show "$TASK_ID" | sed -n '1,120p'

echo "waiting_seconds=$WAIT_FOR"
sleep "$WAIT_FOR"

FINAL="$("$SVC_BIN" kanban show "$TASK_ID")"
printf '%s\n' "$FINAL" | sed -n '1,180p'

if printf '%s\n' "$FINAL" | grep -q 'status:    done'; then
  echo "kanban_smoke=ok"
  "$SVC_BIN" kanban runs "$TASK_ID" | sed -n '1,120p' || true
  exit 0
fi

echo "kanban_smoke=failed" >&2
"$SVC_BIN" kanban runs "$TASK_ID" | sed -n '1,120p' >&2 || true
"$SVC_BIN" kanban log "$TASK_ID" 2>&1 | tail -120 >&2 || true
exit 1
