#!/usr/bin/env bash
# Elites (#222): attributes, ancient heart, loot, a tamed elite keeps its attribute.
# Usage: GODOT=/path/to/godot tests/elites_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$G" --headless --path . -- --map=small --seed=7 --world=elitestest --fresh --profile=elitestest --godmode \
  --bot=elites --host --quit-after=8 > /tmp/elites.log 2>&1
line=$(grep "^ELITES" /tmp/elites.log); echo "$line"
ok=1
for want in ancient_hp_x3=true shown_name=Coelophysis_cuirass armor_halves=true spear_pierces=true alpha_calls=true alpha_pack_fights=true arrow_pierces=true \
    enraged_fights_back=true ancient_heart=1 trophy=1 ore_near=2 trait_kept=true respawn_elite=true; do
  echo "$line" | grep -q "\b$want\b" || { echo "attendu : $want"; ok=0; }
done
grep -hiE "script error|error:" /tmp/elites.log && { echo "erreurs dans le journal"; ok=0; }
[ $ok = 1 ] && { echo "ELITES TEST OK"; exit 0; } || { echo "ELITES TEST FAILED"; exit 1; }
