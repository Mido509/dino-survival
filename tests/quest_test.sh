#!/usr/bin/env bash
# Quests: accept and hand in at the villager, bring / hunt objectives, reputation needed, quest costing
# reputation with another people, hint in the journal, all kept in the save.
# Usage: GODOT=/path/to/godot tests/quest_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$G" --headless --path . -- --map=small --seed=7 --world=questtest --fresh --profile=quest --godmode \
  --give=pierre:10,fibre:6 --bot=quest --host --quit-after=9 > /tmp/quest1.log 2>&1
"$G" --headless --path . -- --map=small --world=questtest --profile=quest --godmode --bot=quest --host --quit-after=5 > /tmp/quest2.log 2>&1
a=$(grep "^QUEST" /tmp/quest1.log); b=$(grep "^QUEST" /tmp/quest2.log)
echo "$a"; echo "$b"
ok=1
for want in accepted=true bring_done=true needs_reputation=true needs_presence=true hunt_not_yet=true hunt_done=true rivalry=true hint=true; do
  echo "$a" | grep -q "\b$want\b" || { echo "attendu : $want"; ok=0; }
done
echo "$b" | grep -q "\bsaved=true\b" || { echo "attendu : saved=true"; ok=0; }
grep -iE "script error|error:" /tmp/quest1.log /tmp/quest2.log && { echo "erreurs dans le journal"; ok=0; }
[ $ok = 1 ] && { echo "QUEST TEST OK"; exit 0; } || { echo "QUEST TEST FAILED"; exit 1; }
