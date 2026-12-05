#!/usr/bin/env bash
# Iron tier test: copper pickaxe needed, iron ingots, iron spear and armor, composite bow, lab module.
# Usage: GODOT=/path/to/godot tests/iron_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$G" --headless --path . -- --map=small --seed=7 --world=irontest --fresh --profile=fetest \
  --give=fonderie:1,etabli:1,pioche_silex:1,charbon:30,bois:10,cuir:12,os:3,arc:1 --bot=iron --host --quit-after=28 > /tmp/iron.log 2>&1
line=$(grep "^IRON" /tmp/iron.log); echo "$line"
ok=1
for want in ore_flint=0 ore_copper_pick=2 ingots=11 iron_spear=1 composite_bow=1 iron_armor=1 damage_factor=0.6 \
    lab_module=1 equipped=arc_composite; do
  echo "$line" | grep -q "\b$want\b" || { echo "attendu : $want"; ok=0; }
done
grep -q "Il faut une pioche plus solide" /tmp/iron.log || { echo "attendu : message « pioche plus solide »"; ok=0; }
grep -hiE "script error|error:" /tmp/iron.log && { echo "erreurs dans le journal"; ok=0; }
[ $ok = 1 ] && { echo "IRON TEST OK"; exit 0; } || { echo "IRON TEST FAILED"; exit 1; }
