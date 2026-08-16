#!/usr/bin/env bash
set -Eeuo pipefail

SVC_USER="hermes"
SVC_HOME_DIR="/home/hermes"
CONFIRMED="0"
SVC_BIN=""

help_text() {
  cat <<'EOF'
Usage: rebuild_unit.sh --yes [--user hermes] [--home /home/hermes] [--hermes-bin PATH]

Regenerates the systemd hermes-gateway.service definition inside the Hermes
user's environment, then restarts the system gateway.

Touches a system service; run as root or through sudo.
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --yes) CONFIRMED="1"; shift ;;
    --user) SVC_USER="${2:?missing user}"; shift 2 ;;
    --home) SVC_HOME_DIR="${2:?missing home}"; shift 2 ;;
    --hermes-bin) SVC_BIN="${2:?missing hermes bin}"; shift 2 ;;
    -h|--help) help_text; exit 0 ;;
    *) echo "Unknown argument: $1" >&2; help_text; exit 2 ;;
  esac
done

if [ -z "$SVC_BIN" ]; then
  SVC_BIN="$SVC_HOME_DIR/.local/bin/hermes"
fi

if [ "$CONFIRMED" != "1" ]; then
  cat >&2 <<EOF
Refusing to touch systemd without --yes.

Would run:
  HOME=$SVC_HOME_DIR USER=$SVC_USER LOGNAME=$SVC_USER HERMES_HOME=$SVC_HOME_DIR/.hermes \\
    $SVC_BIN gateway restart --system
EOF
  exit 3
fi

if [ ! -x "$SVC_BIN" ]; then
  echo "Hermes binary missing or not executable: $SVC_BIN" >&2
  exit 1
fi

if [ "$(id -u)" -ne 0 ]; then
  if command -v sudo >/dev/null 2>&1; then
    exec sudo HOME="$SVC_HOME_DIR" USER="$SVC_USER" LOGNAME="$SVC_USER" HERMES_HOME="$SVC_HOME_DIR/.hermes" \
      "$SVC_BIN" gateway restart --system
  fi
  echo "Root is required and sudo is not available." >&2
  exit 1
fi

HOME="$SVC_HOME_DIR" USER="$SVC_USER" LOGNAME="$SVC_USER" HERMES_HOME="$SVC_HOME_DIR/.hermes" \
  "$SVC_BIN" gateway restart --system

HOME="$SVC_HOME_DIR" USER="$SVC_USER" LOGNAME="$SVC_USER" HERMES_HOME="$SVC_HOME_DIR/.hermes" \
  "$SVC_BIN" gateway status
