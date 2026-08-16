#!/usr/bin/env bash
set -Eeuo pipefail

WITH_DOCKER=0
while [ "$#" -gt 0 ]; do
  case "$1" in
    --include-docker) WITH_DOCKER=1; shift ;;
    -h|--help)
      cat <<'EOF'
Usage: survey_host.sh [--include-docker]

Read-only inventory of a VPS before any Hermes change.
Prints no .env contents, API keys, bot tokens or private keys.
EOF
      exit 0
      ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done

banner() {
  printf '\n=== %s ===\n' "$1"
}

show() {
  printf '$ %s\n' "$*"
  "$@" 2>&1 || true
}

show_shell() {
  printf '$ %s\n' "$*"
  sh -c "$*" 2>&1 || true
}

banner "identity"
show whoami
show id
show pwd

banner "os and resources"
show_shell 'lsb_release -a 2>/dev/null || cat /etc/os-release'
show uname -a
show free -h
show df -h

banner "network listeners"
show ss -tulpn

banner "vpn services"
show_shell "systemctl list-units '*wg*' '*openvpn*' '*vpn*' --no-pager"
show wg show

banner "firewall snapshot"
show ufw status verbose
if command -v sudo >/dev/null 2>&1 && sudo -n true 2>/dev/null; then
  show_shell 'sudo iptables-save | sed -n "1,180p"'
  show_shell 'sudo nft list ruleset | sed -n "1,220p"'
else
  echo "passwordless sudo unavailable; iptables-save/nft ruleset skipped"
fi

if [ "$WITH_DOCKER" = "1" ]; then
  banner "docker"
  show docker info
  show docker ps
  show docker network ls
fi

banner "hermes"
HERMES_BIN="${HERMES_BIN:-/home/hermes/.local/bin/hermes}"
if [ -x "$HERMES_BIN" ]; then
  show "$HERMES_BIN" --version
  show "$HERMES_BIN" profile list
  show "$HERMES_BIN" gateway status
else
  echo "Hermes binary not found at $HERMES_BIN"
  show_shell 'command -v hermes || true'
fi

banner "systemd unit"
show systemctl status hermes-gateway --no-pager -l
show systemctl cat hermes-gateway

banner "notes"
echo "Read-only inspection complete."
echo "Nothing secret was printed."
