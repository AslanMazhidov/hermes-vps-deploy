#!/usr/bin/env bash
set -Eeuo pipefail

SVC_USER="${HERMES_USER:-hermes}"
SVC_BIN="${HERMES_BIN:-/home/${SVC_USER}/.local/bin/hermes}"
SMOKE_TIMEOUT="${TIMEOUT_SECONDS:-120}"
DO_BROWSER="1"
DO_WEB="1"

help_text() {
  cat <<'EOF'
Usage: check_browser_web.sh [options]

Runs the Hermes browser and web-search smoke checks.

Options:
  --browser-only       Only the browser smoke.
  --web-only           Only the web-search smoke.
  --timeout SECONDS    Per-smoke timeout. Default: 120.
  --hermes-bin PATH    Hermes binary path.
  -h, --help           Show this help.
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --browser-only) DO_BROWSER="1"; DO_WEB="0"; shift ;;
    --web-only) DO_BROWSER="0"; DO_WEB="1"; shift ;;
    --timeout) SMOKE_TIMEOUT="${2:?missing timeout}"; shift 2 ;;
    --hermes-bin) SVC_BIN="${2:?missing hermes bin}"; shift 2 ;;
    -h|--help) help_text; exit 0 ;;
    *) echo "unknown argument: $1" >&2; help_text; exit 2 ;;
  esac
done

case "$SMOKE_TIMEOUT" in
  *[!0-9]*|"") echo "Invalid timeout: $SMOKE_TIMEOUT" >&2; exit 2 ;;
esac

RC=0

say() { printf '%s %s\n' "$1" "$2"; }

as_svc_user() {
  if [ "$(id -u)" = "0" ] && id "$SVC_USER" >/dev/null 2>&1; then
    su -s /bin/bash - "$SVC_USER" -c "$*"
  else
    sh -c "$*"
  fi
}

if [ ! -x "$SVC_BIN" ]; then
  say "FAIL" "HERMES_NOT_INSTALLED"
  exit 1
fi

if [ "$DO_BROWSER" = "1" ]; then
  ask_browser='Use browser tools to open https://example.com and reply only with the page title.'
  if out_browser="$(as_svc_user "timeout '$SMOKE_TIMEOUT' '$SVC_BIN' -z '$ask_browser'" 2>&1)"; then
    if printf '%s\n' "$out_browser" | grep -qi 'Example Domain'; then
      say "OK" "BROWSER_SMOKE_OK"
    else
      say "FAIL" "BROWSER_SMOKE_UNEXPECTED_OUTPUT"
      RC=1
    fi
  else
    say "FAIL" "BROWSER_SMOKE_FAILED"
    RC=1
  fi
fi

if [ "$DO_WEB" = "1" ]; then
  ask_web='Use web search and tell me only the current stable OpenAI Codex CLI version string.'
  if out_web="$(as_svc_user "timeout '$SMOKE_TIMEOUT' '$SVC_BIN' -z '$ask_web'" 2>&1)"; then
    if printf '%s\n' "$out_web" | grep -Eq '[0-9]+\.[0-9]+\.[0-9]+'; then
      say "OK" "WEB_SMOKE_OK"
    else
      say "FAIL" "WEB_SMOKE_UNEXPECTED_OUTPUT"
      RC=1
    fi
  else
    say "FAIL" "WEB_SMOKE_FAILED"
    RC=1
  fi
fi

if [ "$RC" = "0" ]; then
  say "VERDICT" "OK"
else
  say "VERDICT" "NEED_REPAIR"
fi

exit "$RC"
