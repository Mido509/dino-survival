#!/usr/bin/env bash
# Bone and leather test: drops from big dinos only, drying rack, leather armor, saddle, stew.
# Usage: GODOT=/path/to/godot tests/hide_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$G" --headless --path . -- --map=small --seed=7 --world=hidetest --fresh --profile=hidetest --godmode \
  --give=sechoir:1,feu_camp:1,fibre:10,bois:4,viande:2,fougere:1,prele:1,lingot_cuivre:2 --bot=hide --host --quit-after=16 > /tmp/hide.log 2>&1
line=$(grep "^HIDE" /tmp/hide.log); echo "$line"
ok=1
for want in small_leather=0 leather=2 bone=1 near_rack=true armor=1 damage_factor=0.85 studded_unknown=true saddle=1 stew=1 \
    sated=true hunger_held=true; do
  echo "$line" | grep -q "\b$want\b" || { echo "attendu : $want"; ok=0; }
done
grep -hiE "script error|error:" /tmp/hide.log && { echo "erreurs dans le journal"; ok=0; }
[ $ok = 1 ] && { echo "HIDE TEST OK"; exit 0; } || { echo "HIDE TEST FAILED"; exit 1; }
