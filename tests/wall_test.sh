#!/usr/bin/env bash
# Palisade test: grid placement, enclosure detection, gate filtering wild/tamed, dismantling.
# Usage: GODOT=/path/to/godot tests/wall_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$G" --headless --path . -- --map=classic --seed=7 --world=walltest --fresh --profile=wtest --godmode --give=palissade:4 \
  --bot=wall --host --quit-after=12 > /tmp/wall.log 2>&1
line=$(grep "^WALL" /tmp/wall.log); echo "$line"
ok=1
for want in placed=2 on_grid=true rots=1,0 left=2 enclosed=true cells=9 wild_blocked_by_gate=true wild_blocked_by_wall=true \
            tame_passes_gate=true tame_blocked_by_wall=true player_passes_gate=true wild_stays_inside=true given_back=1 open_after=true; do
  echo "$line" | grep -q "\b$want\b" || { echo "attendu : $want"; ok=0; }
done
grep -iE "script error|error:" /tmp/wall.log && { echo "erreurs dans le journal"; ok=0; }
[ $ok = 1 ] && { echo "WALL TEST OK"; exit 0; } || { echo "WALL TEST FAILED"; exit 1; }
