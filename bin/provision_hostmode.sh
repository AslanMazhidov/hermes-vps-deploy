#!/usr/bin/env bash
set -Eeuo pipefail

CONFIRMED="0"
SVC_USER="hermes"
SVC_HOME=""
SVC_WORKSPACE="/srv/hermes-workspace"
INSTALLER_URL="https://hermes-agent.nousresearch.com/install.sh"
NO_INSTALL="0"
NO_SYSTEMD="0"

help_text() {
  cat <<'EOF'
Usage: provision_hostmode.sh --yes [options]

Idempotent bootstrap of Hermes on a clean VPS without Docker.
Run as root. Prints no secrets and configures no Telegram tokens.

Options:
  --yes                  Required. Confirms that the server will be changed.
  --user USER            Hermes Linux user. Default: hermes.
  --workspace PATH       Workspace path. Default: /srv/hermes-workspace.
  --home PATH            Hermes home/config path. Default: /home/USER/.hermes.
  --install-url URL      Hermes installer URL.
  --skip-install         Do not run the Hermes installer.
  --skip-systemd         Do not install or refresh hermes-gateway.service.
  -h, --help             Show this help.
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --yes) CONFIRMED="1"; shift ;;
    --user) SVC_USER="${2:?missing user}"; shift 2 ;;
    --workspace) SVC_WORKSPACE="${2:?missing workspace}"; shift 2 ;;
    --home) SVC_HOME="${2:?missing home}"; shift 2 ;;
    --install-url) INSTALLER_URL="${2:?missing install url}"; shift 2 ;;
    --skip-install) NO_INSTALL="1"; shift ;;
    --skip-systemd) NO_SYSTEMD="1"; shift ;;
    -h|--help) help_text; exit 0 ;;
    *) echo "unknown argument: $1" >&2; help_text; exit 2 ;;
  esac
done

if [ "$CONFIRMED" != "1" ]; then
  echo "Refusing to change the server without --yes." >&2
  help_text
  exit 3
fi

if [ "$(id -u)" != "0" ]; then
  echo "Run as root." >&2
  exit 1
fi

if [ -z "$SVC_HOME" ]; then
  SVC_HOME="/home/${SVC_USER}/.hermes"
fi

case "$SVC_WORKSPACE" in
  /srv/*) ;;
  *) echo "Refusing a workspace outside /srv by default: $SVC_WORKSPACE" >&2; exit 2 ;;
esac

SVC_BIN="/home/${SVC_USER}/.local/bin/hermes"

trace() {
  printf '$ %s\n' "$*"
  "$@"
}

as_svc_user() {
  su -s /bin/bash - "$SVC_USER" -c "$*"
}

echo "BOOTSTRAP_NO_DOCKER_START"

if ! id "$SVC_USER" >/dev/null 2>&1; then
  trace useradd --create-home --shell /bin/bash "$SVC_USER"
fi

trace mkdir -p "$SVC_HOME" "$SVC_WORKSPACE" "$SVC_HOME/cache/documents"
trace chown -R "$SVC_USER:$SVC_USER" "$SVC_HOME" "$SVC_WORKSPACE"
trace chmod 700 "$SVC_HOME"

if command -v apt-get >/dev/null 2>&1; then
  export DEBIAN_FRONTEND=noninteractive
  trace apt-get update
  trace apt-get install -y ca-certificates curl git python3 python3-venv sudo xz-utils
else
  echo "WARN APT_UNAVAILABLE install prerequisites manually if the installer fails"
fi

if [ "$NO_INSTALL" != "1" ]; then
  if [ -x "$SVC_BIN" ]; then
    echo "OK HERMES_ALREADY_INSTALLED"
  else
    as_svc_user "curl -fsSL '$INSTALLER_URL' -o /tmp/hermes-install.sh"
    as_svc_user "bash /tmp/hermes-install.sh --skip-browser"
  fi
fi

if [ ! -x "$SVC_BIN" ]; then
  echo "FAIL HERMES_NOT_INSTALLED_AFTER_BOOTSTRAP" >&2
  exit 1
fi

as_svc_user "'$SVC_BIN' config set terminal.backend local"
as_svc_user "'$SVC_BIN' config set terminal.cwd '$SVC_WORKSPACE'"
as_svc_user "'$SVC_BIN' config set terminal.env_passthrough '[]'"
as_svc_user "'$SVC_BIN' config set approvals.mode smart"
as_svc_user "'$SVC_BIN' config set approvals.cron_mode deny"

if [ ! -f "$SVC_HOME/.env.example" ]; then
  cat > "$SVC_HOME/.env.example" <<'EOF'
TELEGRAM_BOT_TOKEN=
TELEGRAM_ALLOWED_USERS=
GATEWAY_ALLOW_ALL_USERS=false
EOF
  trace chown "$SVC_USER:$SVC_USER" "$SVC_HOME/.env.example"
  trace chmod 600 "$SVC_HOME/.env.example"
fi

if [ "$NO_SYSTEMD" != "1" ]; then
  HOME="/home/$SVC_USER" USER="$SVC_USER" LOGNAME="$SVC_USER" HERMES_HOME="$SVC_HOME" \
    "$SVC_BIN" gateway restart --system
fi

"$SVC_BIN" --version || true
"$SVC_BIN" config check || true
systemctl is-active hermes-gateway || true

cat <<EOF
BOOTSTRAP_NO_DOCKER_DONE
NEXT:
- finish OpenAI Codex OAuth as user $SVC_USER
- add the Telegram token and user allowlist only if the Telegram gateway is needed
- run bin/quick_triage.sh
EOF
