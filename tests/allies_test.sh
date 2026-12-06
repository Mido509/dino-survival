#!/usr/bin/env bash
# Allies: health on taming (#185), knocked-out allies recover in the ship (faster with the infirmary).
# Usage: GODOT=/path/to/godot tests/allies_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$G" --headless --path . -- --map=small --seed=7 --world=alliestest --fresh --profile=alliestest \
  --bot=allies --host --quit-after=12 > /tmp/allies.log 2>&1
line=$(grep "^ALLIES" /tmp/allies.log); echo "$line"
ok=1
for want in tame_ratio=0.6 fights_at_once=true ko_time=300 infirmary_halves=true in_ship=true not_back_yet=true \
    back=1 back_full=true back_at_ship=true waits=true storage_empty=true away_waits=true save_keeps_timer=true; do
  echo "$line" | grep -q "\b$want\b" || { echo "attendu : $want"; ok=0; }
done
grep -hiE "script error|error:" /tmp/allies.log && { echo "erreurs dans le journal"; ok=0; }
[ $ok = 1 ] && { echo "ALLIES TEST OK"; exit 0; } || { echo "ALLIES TEST FAILED"; exit 1; }
