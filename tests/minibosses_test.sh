#!/usr/bin/env bash
# Mini-bosses (#223): lairs, queen and studded armour, old Fasolasuchus, ancient Plateosaurus.
# Usage: GODOT=/path/to/godot tests/minibosses_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$G" --headless --path . -- --map=small --seed=7 --world=minitest --fresh --profile=minitest --godmode \
  --give=breuvage_herbivore:1 --bot=minibosses --host --quit-after=14 > /tmp/minibosses.log 2>&1
line=$(grep "^MINI" /tmp/minibosses.log); echo "$line"
ok=1
for want in lairs=3 lair_kinds_ok=true queen_appears=true queen_hp=true queen_pack=4 pack_returns=true studded_locked=true \
    studded_unlocked=true queen_gone=true trophy=1 dives=true untouchable_under=true surfaces=true thrown_down=true \
    ancient_heart=1 iron=4 herd=3 tameable_spared=true wary_when_threatened=true tamed=true unique_mount=true never_again=true; do
  echo "$line" | grep -q "\b$want\b" || { echo "attendu : $want"; ok=0; }
done
grep -hiE "script error|error:" /tmp/minibosses.log && { echo "erreurs dans le journal"; ok=0; }
[ $ok = 1 ] && { echo "MINI TEST OK"; exit 0; } || { echo "MINI TEST FAILED"; exit 1; }
