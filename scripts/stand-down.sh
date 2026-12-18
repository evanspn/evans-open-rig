#!/usr/bin/env bash
# Stand down a rig: refuse if work is in flight, snapshot, then tear down.
#
#   scripts/stand-down.sh [RIG_NAME]          default RIG_NAME: workshop
#   FORCE=1 scripts/stand-down.sh ...         tear down even with pending/in-progress/blocked queue rows
#   STAND_DOWN_REPO=OWNER/REPO ...            also list that repo's open PRs in the summary
#
# Bring it back with: rig start   (or: rig restore <snapshotId> --rig <rigId>)
# Run it from your own terminal, not from a seat: it also stops the orchestrator seat.
set -euo pipefail

RIG_NAME="${1:-workshop}"

active=$(rig queue list 2>/dev/null | grep -cE '"state": "(pending|in-progress|blocked)"' || true)
if [ "${active:-0}" -gt 0 ] && [ "${FORCE:-0}" != "1" ]; then
  echo "Refusing: $active queue rows still pending/in-progress/blocked. Let them finish, or re-run with FORCE=1." >&2
  rig queue list >&2
  exit 1
fi

rig_id=$(rig ps --json | python3 -c "
import json, sys
name = sys.argv[1]
for r in json.load(sys.stdin):
    if r.get('name') == name or r.get('rigName') == name:
        print(r.get('rigId') or r.get('id')); break
" "$RIG_NAME")
[ -n "$rig_id" ] || { echo "Rig '$RIG_NAME' not found in rig ps --json" >&2; exit 1; }

seats=$(rig ps --nodes 2>/dev/null | awk -v r="$RIG_NAME" '$1==r {print "  " $2 "  (" $3 ")"}')
open_prs=""
if [ -n "${STAND_DOWN_REPO:-}" ]; then
  open_prs=$(gh pr list --repo "$STAND_DOWN_REPO" --state open 2>/dev/null || true)
fi

echo "Snapshotting $RIG_NAME ($rig_id)..."
snap_out=$(rig snapshot "$rig_id" 2>&1)
echo "$snap_out"
snap_list=$(rig snapshot list "$rig_id" 2>&1 | head -4)
# Prefer the id the snapshot command just printed; fall back to the newest in the list.
snap_id=$(printf '%s\n' "$snap_out" | grep -oE '[0-9A-HJKMNP-TV-Z]{26}' | head -1 || true)
[ -n "$snap_id" ] || snap_id=$(rig snapshot list "$rig_id" 2>/dev/null | awk 'NR==2 {print $1}')
restore_cmd="rig restore ${snap_id:-<snapshotId>} --rig $rig_id"
note_file="${OPENRIG_HOME:-$HOME/.openrig}/last-stand-down.txt"
{ date; echo "$restore_cmd"; } > "$note_file" 2>/dev/null || true

echo "Tearing down $RIG_NAME..."
rig down "$RIG_NAME"

cat <<EOF

================ STOOD DOWN: $RIG_NAME ================
Snapshot taken just before teardown:
$snap_out

Newest snapshots (the manual one should be at the top):
$snap_list

RESTORE COMMAND (copy this; also saved in $note_file):
  $restore_cmd

TO BRING IT BACK
  1. rig start                                  (restores rigs that were last running)
     or the restore command above
  2. rig ps --nodes                             (every seat should read run, not att)
  3. In the orchestrator: rig whoami --json, then rig queue list
  4. A seat marked att after restore: rig capture <session>; if it is live and idle,
     rig reconcile-session <session> --no-launch
  5. A Codex seat sitting on an update prompt needs a human to press Skip
     (agents cannot select prompts).
  6. A seat whose runtime keeps no resume token starts a fresh session; expect that.

SEATS THAT WERE UP
${seats:-  (none recorded)}
EOF
if [ -n "${STAND_DOWN_REPO:-}" ]; then
  printf '\nOPEN PRs (%s) at stand-down\n%s\n' "$STAND_DOWN_REPO" "${open_prs:-  none}"
fi
echo "======================================================="
