#!/usr/bin/env bash
# Build zone test: stations only near the ship (or an outpost), palisades anywhere.
# Usage: GODOT=/path/to/godot tests/zone_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$G" --headless --path . -- --map=small --seed=7 --world=zonetest --fresh --profile=ztest --godmode \
  --give=etabli:2,palissade:1 --bot=zone --host --quit-after=14 > /tmp/zone.log 2>&1
line=$(grep "^ZONE" /tmp/zone.log); echo "$line"
grep -h "zone de construction" /tmp/zone.log | head -2
ok=1
for want in carries_zoned=true zone_ship=true zone_far=false far_etabli=0 far_palissade=1 still_carried=2 near_etabli=1; do
  echo "$line" | grep -q "\b$want\b" || { echo "attendu : $want"; ok=0; }
done
grep -hiE "script error|error:" /tmp/zone.log && { echo "erreurs dans le journal"; ok=0; }
[ $ok = 1 ] && { echo "ZONE TEST OK"; exit 0; } || { echo "ZONE TEST FAILED"; exit 1; }
