#!/usr/bin/env bash
# Weapons test: club a carnivore without killing it, tame it with the meat brew, then use the bow.
# Usage: GODOT=/path/to/godot tests/weapons_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$G" --headless --path . -- --map=classic --seed=${SEED:-3} --world=weapontest --fresh --profile=wtest \
  --give=gourdin:1,arc:1,fleche:12,viande:6,cycas:3,table_alchimie:1 --bot=weapons --host --quit-after=110 > /tmp/weapons.log 2>&1
grep -hE "apprivoisé|En main|recrache|vigoureux" /tmp/weapons.log | head -12
w=$(grep WEAPONS /tmp/weapons.log); r=$(grep REPORT /tmp/weapons.log); echo "$w"; echo "$r"
val() { echo "$1" | sed -n "s/.*$2=\\([0-9]*\\).*/\\1/p"; }
ok=1
grep -qE "(Coelophysis|Herrerasaurus) apprivoisé" /tmp/weapons.log || { echo "aucun carnivore apprivoisé"; ok=0; }
[ "$(val "$w" club_kills)" = 0 ] || { echo "le gourdin a tué un dino"; ok=0; }
[ "$(val "$w" phase)" = 3 ] && [ "$(val "$w" arrows_fired)" -ge 1 ] || { echo "l'arc n'a pas été utilisé"; ok=0; }
[ "$(val "$r" ally_hits)" -ge 1 ] || { echo "l'allié n'a pas combattu"; ok=0; }
grep -qi "error" /tmp/weapons.log && { echo "erreurs dans le journal"; ok=0; }
[ $ok = 1 ] && { echo "WEAPONS TEST OK"; exit 0; } || { echo "WEAPONS TEST FAILED"; exit 1; }
