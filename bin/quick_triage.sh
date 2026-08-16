#!/usr/bin/env bash
set -Eeuo pipefail

SVC_USER="${HERMES_USER:-hermes}"
SVC_HOME="${HERMES_HOME:-/home/${SVC_USER}/.hermes}"
SVC_BIN="${HERMES_BIN:-/home/${SVC_USER}/.local/bin/hermes}"
SVC_WORKSPACE="${WORKSPACE:-/srv/hermes-workspace}"
DEEP_MODE="0"

help_text() {
  cat <<'EOF'
Usage: quick_triage.sh [--deep]

Fast Hermes support diagnostic with redacted output.
Prints short verdict codes; never prints secrets.

Options:
  --deep     Also run the slower model smoke check.
  -h, --help Show this help.
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --deep) DEEP_MODE="1"; shift ;;
    -h|--help) help_text; exit 0 ;;
    *) echo "unknown argument: $1" >&2; help_text; exit 2 ;;
  esac
done

RC=0

say() { printf '%s %s\n' "$1" "$2"; }
ok()   { say "OK" "$1"; }
warn() { say "WARN" "$1"; }
bad()  { say "FAIL" "$1"; RC=1; }

as_svc_user() {
  if [ "$(id -u)" = "0" ] && id "$SVC_USER" >/dev/null 2>&1; then
    su -s /bin/bash - "$SVC_USER" -c "$*"
  else
    sh -c "$*"
  fi
}

echo "FAST_DOCTOR_START"

if id "$SVC_USER" >/dev/null 2>&1; then
  ok "USER_PRESENT"
else
  bad "USER_MISSING"
fi

if [ -x "$SVC_BIN" ]; then
  ok "HERMES_OK"
  "$SVC_BIN" --version 2>/dev/null | sed 's/^/INFO HERMES_VERSION /' || true
else
  bad "HERMES_NOT_INSTALLED"
fi

if [ -d "$SVC_WORKSPACE" ]; then
  ok "WORKSPACE_PRESENT"
else
  warn "WORKSPACE_MISSING"
fi

if command -v systemctl >/dev/null 2>&1; then
  if systemctl is-active --quiet hermes-gateway 2>/dev/null; then
    ok "GATEWAY_ACTIVE"
  else
    bad "GATEWAY_DOWN"
  fi
else
  warn "SYSTEMD_UNAVAILABLE"
fi

if [ -x "$SVC_BIN" ]; then
  if "$SVC_BIN" config check >/dev/null 2>&1; then
    ok "CONFIG_OK"
  else
    bad "CONFIG_INVALID"
  fi
fi

DOTENV="$SVC_HOME/.env"
if [ -f "$DOTENV" ]; then
  ok "ENV_PRESENT"
  if grep -q '^TELEGRAM_BOT_TOKEN=' "$DOTENV" 2>/dev/null; then
    ok "TELEGRAM_ENV_PRESENT"
  else
    warn "TELEGRAM_ENV_MISSING"
  fi
  if grep -q '^TELEGRAM_ALLOWED_USERS=' "$DOTENV" 2>/dev/null; then
    ok "TELEGRAM_ALLOWLIST_PRESENT"
  else
    warn "TELEGRAM_ALLOWLIST_MISSING"
  fi
else
  warn "ENV_MISSING"
  warn "TELEGRAM_ENV_MISSING"
fi

if command -v codex >/dev/null 2>&1 || as_svc_user 'command -v codex >/dev/null 2>&1'; then
  if as_svc_user 'codex login status >/dev/null 2>&1'; then
    ok "OPENAI_CODEX_AUTH_OK"
  else
    bad "OPENAI_CODEX_AUTH_MISSING"
  fi
else
  warn "CODEX_CLI_MISSING"
fi

if as_svc_user 'command -v agent-browser >/dev/null 2>&1'; then
  ok "AGENT_BROWSER_PRESENT"
else
  warn "BROWSER_NOT_READY"
fi

if [ -x "$SVC_BIN" ]; then
  dash_out="$("$SVC_BIN" dashboard --status 2>&1 || true)"
  if [ -n "$dash_out" ] && printf '%s\n' "$dash_out" | grep -qi 'running\|process\|http'; then
    ok "DASHBOARD_STATUS_AVAILABLE"
  else
    warn "DASHBOARD_DOWN"
  fi
fi

if ss -ltn 2>/dev/null | grep -q ':9119'; then
  ok "DASHBOARD_PORT_LISTENING"
else
  warn "DASHBOARD_PORT_CLOSED"
fi

if [ "$DEEP_MODE" = "1" ] && [ -x "$SVC_BIN" ]; then
  if as_svc_user "timeout 45 '$SVC_BIN' -z 'Ответь только OK' >/dev/null 2>&1"; then
    ok "MODEL_SMOKE_OK"
  else
    bad "MODEL_SMOKE_FAILED"
  fi
fi

if [ "$RC" = "0" ]; then
  echo "VERDICT OK"
else
  echo "VERDICT NEED_REPAIR"
fi

echo "FAST_DOCTOR_DONE"
exit "$RC"
