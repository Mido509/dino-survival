#!/usr/bin/env bash
# Trias fauna: swimmers stay in the water and fill the rivers, hidden species only at their time and place.
# Usage: GODOT=/path/to/godot tests/fauna_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$G" --headless --path . -- --map=small --seed=7 --world=faunatest --fresh --profile=fauna --godmode \
  --spawn-at=3680,3780 --bot=fauna --host --quit-after=8 > /tmp/fauna.log 2>&1
a=$(grep "^FAUNA" /tmp/fauna.log); echo "$a"
ok=1
for want in water_found=true hidden_time=true hidden_place=true plateau_spot=true no_hidden_at_noon=true hidden_at_dawn=true swimmer_in_water=true rivers_have_swimmers=true; do
  echo "$a" | grep -q "\b$want\b" || { echo "attendu : $want"; ok=0; }
done
grep -iE "script error|error:" /tmp/fauna.log && { echo "erreurs dans le journal"; ok=0; }
[ $ok = 1 ] && { echo "FAUNA TEST OK"; exit 0; } || { echo "FAUNA TEST FAILED"; exit 1; }
