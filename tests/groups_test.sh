#!/usr/bin/env bash
# Herds and packs (#186).
# Usage: GODOT=/path/to/godot tests/groups_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$G" --headless --path . -- --map=small --seed=7 --world=groupstest --fresh --profile=groupstest --godmode \
  --bot=groups --host --quit-after=10 > /tmp/groups.log 2>&1
line=$(grep "^GROUPS" /tmp/groups.log); echo "$line"
ok=1
for want in herd_size_ok=true no_pack_near_ship=true herd_together=true herd_flees_together=true pack_size_ok=true pack_hunts_together=true; do
  echo "$line" | grep -q "\b$want\b" || { echo "attendu : $want"; ok=0; }
done
grep -hiE "script error|error:" /tmp/groups.log && { echo "erreurs dans le journal"; ok=0; }
[ $ok = 1 ] && { echo "GROUPS TEST OK"; exit 0; } || { echo "GROUPS TEST FAILED"; exit 1; }
