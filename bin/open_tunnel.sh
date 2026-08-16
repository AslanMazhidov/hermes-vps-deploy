#!/usr/bin/env bash
set -Eeuo pipefail

SSH_LOGIN="hermes"
REMOTE_HOST=""
PORT_LOCAL="9119"
PORT_REMOTE="9119"
PID_PATH=""
IN_FOREGROUND="0"
NO_REMOTE_CHECK="0"

help_text() {
  cat <<'EOF'
Usage: open_tunnel.sh --host HOST [options]

Opens a local SSH tunnel from the desktop to a loopback-only Hermes dashboard/API.
Changes no remote files, firewall rules, Telegram, Kanban or Hermes config.

Options:
  --host HOST              Remote host or IP. Required.
  --user USER              SSH user. Default: hermes.
  --local-port PORT        Local port. Default: 9119.
  --remote-port PORT       Remote loopback port. Default: 9119.
  --pid-file PATH          PID file. Default: /tmp/hermes-desktop-bridge-PORT.pid.
  --foreground             Keep the ssh tunnel in the foreground after checks.
  --skip-remote-check      Skip the read-only remote listener checks.
  -h, --help               Show this help.

Examples:
  open_tunnel.sh --host 203.0.113.10
  open_tunnel.sh --host 203.0.113.10 --local-port 19119
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --host) REMOTE_HOST="${2:?missing host}"; shift 2 ;;
    --user) SSH_LOGIN="${2:?missing user}"; shift 2 ;;
    --local-port) PORT_LOCAL="${2:?missing local port}"; shift 2 ;;
    --remote-port) PORT_REMOTE="${2:?missing remote port}"; shift 2 ;;
    --pid-file) PID_PATH="${2:?missing pid file}"; shift 2 ;;
    --foreground) IN_FOREGROUND="1"; shift ;;
    --skip-remote-check) NO_REMOTE_CHECK="1"; shift ;;
    -h|--help) help_text; exit 0 ;;
    *) echo "Unknown argument: $1" >&2; help_text; exit 2 ;;
  esac
done

if [ -z "$REMOTE_HOST" ]; then
  echo "--host is required" >&2
  help_text
  exit 2
fi

case "$PORT_LOCAL" in
  *[!0-9]*|"") echo "Invalid --local-port: $PORT_LOCAL" >&2; exit 2 ;;
esac

case "$PORT_REMOTE" in
  *[!0-9]*|"") echo "Invalid --remote-port: $PORT_REMOTE" >&2; exit 2 ;;
esac

if [ -z "$PID_PATH" ]; then
  PID_PATH="/tmp/hermes-desktop-bridge-${PORT_LOCAL}.pid"
fi

SSH_TARGET="${SSH_LOGIN}@${REMOTE_HOST}"
TUNNEL_URL="http://127.0.0.1:${PORT_LOCAL}/"

if [ "$NO_REMOTE_CHECK" != "1" ]; then
  echo "remote_check=$SSH_TARGET"
  ssh "$SSH_TARGET" "ss -ltn 2>/dev/null | grep -E '127\\.0\\.0\\.1:${PORT_REMOTE}|\\[::1\\]:${PORT_REMOTE}|localhost:${PORT_REMOTE}' || ss -ltn 2>/dev/null | grep ':${PORT_REMOTE}' || true"
fi

if command -v curl >/dev/null 2>&1; then
  if curl -fsS --max-time 2 "$TUNNEL_URL" >/dev/null 2>&1; then
    echo "already_available=$TUNNEL_URL"
    exit 0
  fi
fi

if command -v lsof >/dev/null 2>&1; then
  if lsof -nP -iTCP:"$PORT_LOCAL" -sTCP:LISTEN >/dev/null 2>&1; then
    echo "Local port $PORT_LOCAL is already in use." >&2
    echo "Pass --local-port 19119 or stop the existing listener." >&2
    exit 3
  fi
fi

FORWARD_ARGS=(
  -L "${PORT_LOCAL}:127.0.0.1:${PORT_REMOTE}"
  "$SSH_TARGET"
)

if [ "$IN_FOREGROUND" = "1" ]; then
  echo "open=$TUNNEL_URL"
  exec ssh -N "${FORWARD_ARGS[@]}"
fi

ssh -fN "${FORWARD_ARGS[@]}"

TUNNEL_PID=""
if command -v pgrep >/dev/null 2>&1; then
  TUNNEL_PID="$(pgrep -f "ssh .*${PORT_LOCAL}:127.0.0.1:${PORT_REMOTE}.*${SSH_TARGET}" | tail -1 || true)"
fi

if [ -n "$TUNNEL_PID" ]; then
  echo "$TUNNEL_PID" > "$PID_PATH"
  echo "pid=$TUNNEL_PID"
  echo "pid_file=$PID_PATH"
fi

if command -v curl >/dev/null 2>&1; then
  tries=0
  while [ "$tries" -lt 10 ]; do
    if curl -fsS --max-time 3 "$TUNNEL_URL" >/dev/null 2>&1; then
      echo "ready=$TUNNEL_URL"
      exit 0
    fi
    tries=$((tries + 1))
    sleep 1
  done
  echo "Tunnel started, but $TUNNEL_URL did not answer within 10s." >&2
  echo "Check the remote listener on 127.0.0.1:$PORT_REMOTE." >&2
  exit 1
fi

echo "started=$TUNNEL_URL"
