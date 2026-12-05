#!/usr/bin/env bash
# Hunger and camp fire test: fire placed anywhere, cooking, eating, raw meat, starvation.
# Usage: GODOT=/path/to/godot tests/survival_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$G" --headless --path . -- --map=small --seed=7 --world=survivaltest --fresh --profile=survtest \
  --give=feu_camp:1,viande:4,prele:2 --bot=survival --host --quit-after=16 > /tmp/survival.log 2>&1
line=$(grep "^SURVIVAL" /tmp/survival.log); echo "$line"
ok=1
for want in hunger_start=100 zone_here=false fire_placed=1 near_fire=true grilled=1 skewer=1 best_eaten=true hunger_after_meal=65 \
    raw_hurts=true raw_left=1 starving_hurts=true; do
  echo "$line" | grep -q "\b$want\b" || { echo "attendu : $want"; ok=0; }
done
grep -hiE "script error|error:" /tmp/survival.log && { echo "erreurs dans le journal"; ok=0; }
[ $ok = 1 ] && { echo "SURVIVAL TEST OK"; exit 0; } || { echo "SURVIVAL TEST FAILED"; exit 1; }
