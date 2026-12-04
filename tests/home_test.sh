#!/usr/bin/env bash
# Ship hold and return anchor: beacon sends resources, T needs an anchor, the 20 s teleport is
# interrupted by a hit or a step, then succeeds, uses the anchor and costs ship energy; taking from the hold; hold saved.
# Usage: GODOT=/path/to/godot tests/home_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$G" --headless --path . -- --map=classic --seed=7 --world=hometest --fresh --profile=home \
  --give=bois:5,fibre:2,lance:1,balise_renvoi:1,ancre_retour:1 --spawn-at=300,300 --bot=home --godmode --host --quit-after=26 > /tmp/home.log 2>&1
line=$(grep "^HOME" /tmp/home.log); echo "$line"
ok=1
for want in hold_bois=5 kept_lance=1 beacon_used=true hold_bois_after_refusal=5 needs_anchor=true hit_cancels=true move_cancels=true \
            not_yet=true at_ship=true anchor_used=true energy_paid=true took_bois=5 hold_bois_left=0 saved_hold_fibre=2; do
  echo "$line" | grep -q "\b$want\b" || { echo "attendu : $want"; ok=0; }
done
grep -iE "script error|error:" /tmp/home.log && { echo "erreurs dans le journal"; ok=0; }
[ $ok = 1 ] && { echo "HOME TEST OK"; exit 0; } || { echo "HOME TEST FAILED"; exit 1; }
