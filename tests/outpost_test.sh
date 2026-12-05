#!/usr/bin/env bash
# Outposts: placement rules, own field and charcoal, build zone, chest, travel, dismantling.
# Usage: GODOT=/path/to/godot tests/outpost_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$G" --headless --path . -- --map=small --seed=7 --world=optest --fresh --profile=optest --godmode \
  --give=balise_avant_poste:3,charbon:10,bois:5 --bot=outpost --host --quit-after=30 > /tmp/outpost.log 2>&1
line=$(grep "^OUTPOST" /tmp/outpost.log); echo "$line"
ok=1
for want in near_ship_refused=true placed=1 zone_here=true zone_beyond=false unfuelled_unsafe=true energy=true charcoal_left=5 \
    safe=true unsafe_beyond=true chest_wood=5 bag_wood=0 taken_back=5 too_close_refused=true second=2 third_refused=true \
    dest_listed=true travelled=true rest_no_drain=true beacon_back=true chest_back=true; do
  echo "$line" | grep -q "\b$want\b" || { echo "attendu : $want"; ok=0; }
done
grep -hiE "script error|error:" /tmp/outpost.log && { echo "erreurs dans le journal"; ok=0; }
[ $ok = 1 ] && { echo "OUTPOST TEST OK"; exit 0; } || { echo "OUTPOST TEST FAILED"; exit 1; }
