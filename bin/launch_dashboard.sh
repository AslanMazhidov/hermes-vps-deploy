#!/usr/bin/env bash
set -Eeuo pipefail

BIND_HOST="127.0.0.1"
BIND_PORT="9119"
ALLOW_BUILD="0"
SVC_BIN="${HERMES_BIN:-/home/hermes/.local/bin/hermes}"
SVC_HOME="${HERMES_HOME:-/home/hermes/.hermes}"
LOG_PATH="$SVC_HOME/logs/dashboard.log"
PID_PATH="$SVC_HOME/dashboard.pid"

help_text() {
  cat <<'EOF'
Usage: launch_dashboard.sh [--host 127.0.0.1] [--port 9119] [--yes-build]

Starts the Hermes dashboard safely on loopback.

Options:
  --host HOST      Bind host. Default: 127.0.0.1. Public hosts are rejected.
  --port PORT      Bind port. Default: 9119.
  --yes-build      Allow the first-run web UI dependency install and build.

Reach the dashboard through an SSH tunnel:
  ssh -N -L 9119:127.0.0.1:9119 hermes@HOST
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --host) BIND_HOST="${2:?missing host}"; shift 2 ;;
    --port) BIND_PORT="${2:?missing port}"; shift 2 ;;
    --yes-build) ALLOW_BUILD="1"; shift ;;
    -h|--help) help_text; exit 0 ;;
    *) echo "Unknown argument: $1" >&2; help_text; exit 2 ;;
  esac
done

case "$BIND_HOST" in
  127.0.0.1|localhost|::1) ;;
  *)
    echo "Refusing to bind the dashboard to a non-loopback host: $BIND_HOST" >&2
    echo "Use an SSH tunnel instead of exposing the dashboard." >&2
    exit 2
    ;;
esac

if [ ! -x "$SVC_BIN" ]; then
  echo "Hermes binary not found at $SVC_BIN" >&2
  exit 1
fi

APP_ROOT="$SVC_HOME/hermes-agent"
DIST_ENTRY="$APP_ROOT/hermes_cli/web_dist/index.html"
if [ ! -f "$DIST_ENTRY" ] && [ "$ALLOW_BUILD" != "1" ]; then
  cat >&2 <<EOF
Web UI dist is missing: $DIST_ENTRY
The first dashboard start may run npm ci and npm run build.
Re-run with --yes-build once that is confirmed to be allowed.
EOF
  exit 3
fi

mkdir -p "$SVC_HOME/logs"
export PATH="$SVC_HOME/node/bin:$PATH"

if "$SVC_BIN" dashboard --status 2>/dev/null | grep -q "dashboard process"; then
  echo "The Hermes dashboard already looks like it is running:"
  "$SVC_BIN" dashboard --status
  exit 0
fi

: > "$LOG_PATH"
nohup "$SVC_BIN" dashboard --host "$BIND_HOST" --port "$BIND_PORT" --no-open > "$LOG_PATH" 2>&1 &
echo "$!" > "$PID_PATH"

echo "started_pid=$(cat "$PID_PATH")"
echo "log=$LOG_PATH"

attempt=0
while [ "$attempt" -lt 12 ]; do
  if ss -ltn 2>/dev/null | grep -q ":$BIND_PORT"; then
    echo "dashboard_listening=$BIND_HOST:$BIND_PORT"
    exit 0
  fi
  attempt=$((attempt + 1))
  sleep 5
done

echo "Dashboard process started, but the port did not open within 60s." >&2
echo "Recent log:" >&2
tail -80 "$LOG_PATH" >&2 || true
exit 1
