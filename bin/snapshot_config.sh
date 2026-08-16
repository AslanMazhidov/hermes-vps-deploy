#!/usr/bin/env bash
set -Eeuo pipefail

SVC_HOME="${HERMES_HOME:-/home/hermes/.hermes}"
OUT_ROOT=""

help_text() {
  cat <<'EOF'
Usage: snapshot_config.sh [--home /home/hermes/.hermes] [--out DIR]

Makes a timestamped copy of Hermes config, profile configs and SOUL.md files,
skills, memories, cron files and kanban.db when they exist.

Contents of .env are never printed.
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --home) SVC_HOME="${2:?missing home}"; shift 2 ;;
    --out) OUT_ROOT="${2:?missing output dir}"; shift 2 ;;
    -h|--help) help_text; exit 0 ;;
    *) echo "Unknown argument: $1" >&2; help_text; exit 2 ;;
  esac
done

if [ -z "$OUT_ROOT" ]; then
  OUT_ROOT="$SVC_HOME/backups"
fi

TS="$(date -u +%Y%m%d-%H%M%S)"
TARGET="$OUT_ROOT/hermes-config-$TS"
mkdir -p "$TARGET"
chmod 700 "$TARGET"

take() {
  src="$1"
  rel="$2"
  if [ -e "$src" ]; then
    mkdir -p "$TARGET/$(dirname "$rel")"
    cp -a "$src" "$TARGET/$rel"
    echo "copied $rel"
  fi
}

take "$SVC_HOME/config.yaml" "config.yaml"
take "$SVC_HOME/.env" ".env"
take "$SVC_HOME/SOUL.md" "SOUL.md"
take "$SVC_HOME/kanban.db" "kanban.db"
take "$SVC_HOME/state.db" "state.db"
take "$SVC_HOME/profiles" "profiles"
take "$SVC_HOME/skills" "skills"
take "$SVC_HOME/memories" "memories"
take "$SVC_HOME/cron" "cron"

if [ -f "$TARGET/.env" ]; then
  chmod 600 "$TARGET/.env"
fi

echo "backup_dir=$TARGET"
echo "Backup complete. No secret file contents were printed."
