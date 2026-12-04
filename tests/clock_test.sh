#!/usr/bin/env bash
# Day, night and seasons: more predators and fewer herbivores at night, night-only species,
# predators spot from further at night, no rain in the dry season, clock kept in the save.
# Usage: GODOT=/path/to/godot tests/clock_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$G" --headless --path . -- --map=classic --seed=7 --world=clocktest --fresh --profile=clock --godmode \
  --spawn-at=420,420 --bot=clock --host --quit-after=6 > /tmp/clock1.log 2>&1
"$G" --headless --path . -- --map=classic --world=clocktest --profile=clock --godmode --bot=clock --host --quit-after=4 > /tmp/clock2.log 2>&1
a=$(grep "^CLOCK" /tmp/clock1.log); b=$(grep "^CLOCK" /tmp/clock2.log)
echo "$a"; echo "$b"
ok=1
for want in night_predators=true night_only_species=true day_ignores=true night_spots=true no_rain_dry=true; do
  echo "$a" | grep -q "\b$want\b" || { echo "attendu : $want"; ok=0; }
done
echo "$b" | grep -q "\bsaved=true\b" || { echo "attendu : saved=true"; ok=0; }
grep -iE "script error|error:" /tmp/clock1.log /tmp/clock2.log && { echo "erreurs dans le journal"; ok=0; }
[ $ok = 1 ] && { echo "CLOCK TEST OK"; exit 0; } || { echo "CLOCK TEST FAILED"; exit 1; }
