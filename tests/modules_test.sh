#!/usr/bin/env bash
# Ship modules of tiers 2 and 3: made at the foundry, prerequisites, effects.
# Usage: GODOT=/path/to/godot tests/modules_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$G" --headless --path . -- --map=small --seed=7 --world=modtest --fresh --profile=modtest --godmode \
  --give=fonderie:1,lingot_cuivre:16,lingot_fer:8,pierre:8,cuir:6,charbon:4,bois:4,os:2,piece_epave:1 --bot=modules --host --quit-after=10 > /tmp/modules.log 2>&1
line=$(grep "^MODULES" /tmp/modules.log); echo "$line"
ok=1
for want in crafted=5 gen2_waits=true installed=5 max_energy=250 gen_per_min=2 max_level=4 heal_factor=2; do
  echo "$line" | grep -q "\b$want\b" || { echo "attendu : $want"; ok=0; }
done
grep -hiE "script error|error:" /tmp/modules.log && { echo "erreurs dans le journal"; ok=0; }
[ $ok = 1 ] && { echo "MODULES TEST OK"; exit 0; } || { echo "MODULES TEST FAILED"; exit 1; }
