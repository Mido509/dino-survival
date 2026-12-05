#!/usr/bin/env bash
# Copper tier test: vein needs a pickaxe, foundry ingots, copper spear, copper arrows first.
# Usage: GODOT=/path/to/godot tests/copper_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$G" --headless --path . -- --map=small --seed=7 --world=coppertest --fresh --profile=cutest --godmode \
  --give=etabli:1,fonderie:1,charbon:4,bois:10,fibre:10,lance:1,fleche:2 --bot=copper --host --quit-after=24 > /tmp/copper.log 2>&1
line=$(grep "^COPPER" /tmp/copper.log); echo "$line"
ok=1
for want in vein_far=true ore_bare_hands=0 ore_pickaxe=2 near_foundry=true ingots=3 copper_spear=1 equipped=lance_cuivre \
    copper_arrows_left=1 plain_arrows_left=2; do
  echo "$line" | grep -q "\b$want\b" || { echo "attendu : $want"; ok=0; }
done
grep -q "Il faut une pioche" /tmp/copper.log || { echo "attendu : message « Il faut une pioche »"; ok=0; }
grep -hiE "script error|error:" /tmp/copper.log && { echo "erreurs dans le journal"; ok=0; }
[ $ok = 1 ] && { echo "COPPER TEST OK"; exit 0; } || { echo "COPPER TEST FAILED"; exit 1; }
