#!/usr/bin/env bash
set -Eeuo pipefail

HOME_DIR="${HERMES_HOME:-/home/hermes/.hermes}"
USER_LIMIT=1375
MEMORY_LIMIT=2200

help_text() {
  cat <<'EOF'
Usage: check_owner_profile.sh [--home /home/hermes/.hermes]

Reports whether Hermes owner memory is in place: the memory subsystem flags in
config.yaml, memories/USER.md and memories/MEMORY.md in the default profile with
their fill against the built-in char limits, and whether the role profiles got a
copy. Prints sizes only — never the contents.
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --home) HOME_DIR="${2:?missing path}"; shift 2 ;;
    -h|--help) help_text; exit 0 ;;
    *) echo "Unknown argument: $1" >&2; help_text; exit 2 ;;
  esac
done

# Both flags default to true in Hermes; only an explicit false turns them off.
CONFIG="$HOME_DIR/config.yaml"
if [ -f "$CONFIG" ] && grep -qE '^[[:space:]]+(memory_enabled|user_profile_enabled):[[:space:]]*(false|no|0)' "$CONFIG"; then
  printf 'memory subsystem: disabled in config.yaml — memory will not reach the prompt\n'
else
  printf 'memory subsystem: enabled\n'
fi

report_sized() {
  label="$1"; path="$2"; limit="$3"
  if [ ! -f "$path" ]; then
    printf '%s: missing\n' "$label"
    return
  fi
  chars="$(wc -m < "$path" | tr -d ' ')"
  if [ "$chars" -lt 40 ]; then
    printf '%s: present but nearly empty (%s chars)\n' "$label" "$chars"
  elif [ "$chars" -gt "$limit" ]; then
    printf '%s: OVER LIMIT (%s/%s chars) — writes will be rejected\n' "$label" "$chars" "$limit"
  else
    printf '%s: present (%s/%s chars)\n' "$label" "$chars" "$limit"
  fi
}

report_sized "default USER.md" "$HOME_DIR/memories/USER.md" "$USER_LIMIT"
report_sized "default MEMORY.md" "$HOME_DIR/memories/MEMORY.md" "$MEMORY_LIMIT"

for profile in planner coder editor monitor; do
  prof_dir="$HOME_DIR/profiles/$profile"
  [ -d "$prof_dir" ] || continue
  if [ -f "$prof_dir/memories/USER.md" ]; then
    printf '%s USER.md: present\n' "$profile"
  else
    printf '%s USER.md: missing — copy it from the default profile\n' "$profile"
  fi
done
