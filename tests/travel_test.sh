#!/usr/bin/env bash
# Getting around the big map: sprint and stamina, passage stones (switched on by walking up,
# travel to the ship and back for ship energy, asleep stones refused, saved), riding a big tamed herbivore.
# Usage: GODOT=/path/to/godot tests/travel_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$G" --headless --path . -- --map=small --seed=7 --world=traveltest --fresh --profile=travel --godmode \
  --give=charbon:10 --bot=travel --host --quit-after=24 > /tmp/travel.log 2>&1
line=$(grep "^TRAVEL" /tmp/travel.log); echo "$line"
ok=1
for want in sprint_faster=true stamina_used=true stones=4 asleep=true switched_on=true at_ship=true energy_paid=true \
            back_at_stone=true asleep_refused=true saved_stone=true coelophysis_no_saddle=true needs_saddle=true riding=true ride_faster=true \
            mount_carries=true thrown_off=true back_in_saddle=true got_off=true; do
  echo "$line" | grep -q "\b$want\b" || { echo "attendu : $want"; ok=0; }
done
grep -iE "script error|error:" /tmp/travel.log && { echo "erreurs dans le journal"; ok=0; }
[ $ok = 1 ] && { echo "TRAVEL TEST OK"; exit 0; } || { echo "TRAVEL TEST FAILED"; exit 1; }
