#!/usr/bin/env bash
# Set up and check the Pi + OpenRouter overflow worker. Never prints the key.
#
#   pi-overflow.sh check [--allow-uncapped]   key file, mode, Pi install, OpenRouter spend cap
#   pi-overflow.sh seed SESSION [--force]      give one Pi seat the key by reference (no secret written)
#   pi-overflow.sh usage                       spent / limit / remaining on the key
#   pi-overflow.sh set-key                     read the key silently (not echoed, not in shell history) into the key file
#
# The key lives in one file (mode 0600), default ~/.openrig/secrets/openrouter.key.
# `seed` writes the seat's auth.json with a COMMAND that reads that file ("!cat ..."),
# so the key is not put in an environment variable, the rig spec, or any repo.
set -euo pipefail

KEY_FILE="${OPENROUTER_KEY_FILE:-$HOME/.openrig/secrets/openrouter.key}"
STATE_ROOT="${OPENRIG_HOME:-$HOME/.openrig}/state/pi"
API="https://openrouter.ai/api/v1/key"

die() { echo "pi-overflow: $*" >&2; exit 1; }
ok() { echo "ok   $*"; }
warn() { echo "warn $*"; }

mode_of() { stat -f '%Lp' "$1" 2>/dev/null || stat -c '%a' "$1"; }

need_key_file() {
  [ -f "$KEY_FILE" ] || die "no key file at $KEY_FILE. Create the key in OpenRouter (with a hard credit limit), then run: $0 set-key"
  [ "$(mode_of "$KEY_FILE")" = 600 ] || die "$KEY_FILE must be mode 600 (run: chmod 600 '$KEY_FILE')"
  [ -s "$KEY_FILE" ] || die "$KEY_FILE is empty"
}

# Ask OpenRouter about the key. Prints "limit usage remaining" (numbers or null). The key goes
# to curl on stdin as a config file, never on a command line.
key_info() {
  local out
  out=$(printf 'header = "Authorization: Bearer %s"\n' "$(tr -d '\r\n' < "$KEY_FILE")" |
    curl -sS --max-time 20 --proto '=https' -K - "$API" 2>/dev/null) || die "could not reach OpenRouter"
  printf '%s' "$out" | python3 -c '
import json, sys
try:
    d = json.load(sys.stdin)["data"]
except Exception:
    print("REJECTED"); sys.exit(0)
print(d.get("limit"), d.get("usage"), d.get("limit_remaining"))'
}

cmd_check() {
  local allow=0
  [ "${1:-}" = "--allow-uncapped" ] && allow=1
  command -v pi >/dev/null 2>&1 && ok "pi installed: $(pi --version 2>&1 | head -1)" || die "pi not on PATH (see docs/pi-overflow.md)"
  need_key_file; ok "key file present, mode 600 (value not shown)"
  local info; info=$(key_info)
  [ "$info" = REJECTED ] && die "OpenRouter rejected the key (wrong key, revoked, or no credit)"
  set -- $info
  if [ "$1" = None ]; then
    [ $allow -eq 1 ] && warn "this key has NO spend limit (allowed by --allow-uncapped)" \
      || die "this key has no spend limit. In the OpenRouter dashboard set a credit limit on the key, then re-run (or pass --allow-uncapped to accept the risk)"
  else
    ok "key has a hard limit of \$$1; used \$$2; remaining \$$3"
  fi
}

cmd_usage() {
  need_key_file
  local info; info=$(key_info)
  [ "$info" = REJECTED ] && die "OpenRouter rejected the key"
  set -- $info
  echo "limit=\$$1 used=\$$2 remaining=\$$3"
}

cmd_seed() {
  local session="${1:-}" force="${2:-}"
  [[ "$session" =~ ^[A-Za-z0-9._@-]+$ ]] || die "usage: seed SESSION  (e.g. implementation-overflow@workshop)"
  need_key_file
  local dir="$STATE_ROOT/$session/agent" file
  file="$dir/auth.json"
  mkdir -p "$dir"; chmod 700 "$STATE_ROOT/$session" "$dir" 2>/dev/null || true
  if [ -e "$file" ] && [ "$force" != "--force" ]; then die "$file exists (use --force to replace it)"; fi
  # The only thing written is a command that reads the key file at request time.
  python3 - "$file" "$KEY_FILE" <<'PY'
import json, os, sys
path, keyfile = sys.argv[1], sys.argv[2]
cmd = "!cat '" + keyfile.replace("'", "'\\''") + "'"
fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
with os.fdopen(fd, "w") as fh:
    json.dump({"openrouter": {"type": "api_key", "key": cmd}}, fh, indent=2)
PY
  ok "wrote $file (a reference to the key file, not the key)"
  # Prove Pi resolves it with no key in the environment.
  if env -u OPENROUTER_API_KEY PI_OFFLINE=1 PI_CODING_AGENT_DIR="$dir" pi --list-models kimi-k2.7 2>/dev/null | grep -q openrouter; then
    ok "pi resolves the OpenRouter key for this seat"
  else
    warn "pi did not list OpenRouter models for this seat; check the key file"
  fi
}

cmd_set_key() {
  [ -t 0 ] || die "set-key needs a terminal (it reads the key without echoing it)"
  [ ! -e "$KEY_FILE" ] || die "$KEY_FILE already exists; remove it first if you mean to replace the key"
  mkdir -p "$(dirname "$KEY_FILE")"
  local k
  printf 'OpenRouter key (input hidden): ' >&2
  trap 'stty echo' EXIT INT TERM
  stty -echo; IFS= read -r k; stty echo; echo >&2
  trap - EXIT INT TERM
  [ -n "$k" ] || die "empty key; nothing written"
  ( umask 077; printf '%s' "$k" > "$KEY_FILE" )
  k=""
  chmod 600 "$KEY_FILE"
  ok "wrote $KEY_FILE (mode 600; value not shown). Now run: $0 check"
}

case "${1:-}" in
  set-key) cmd_set_key ;;
  check) shift; cmd_check "$@" ;;
  seed) shift; cmd_seed "$@" ;;
  usage) cmd_usage ;;
  *) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac
