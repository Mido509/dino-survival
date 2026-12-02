#!/usr/bin/env bash
# Force-field test: kiln -> charcoal -> refuel the ship -> level 3 -> energy drains, radius grows.
# Usage: GODOT=/path/to/godot tests/field_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$G" --headless --path . -- --map=classic --seed=7 --world=fieldtest --fresh --profile=ftest --give=four:1,bois:6 \
  --bot=field --host --quit-after=40 > /tmp/field.log 2>&1
grep -hE "recharge|règle|éteint" /tmp/field.log | head
line=$(grep "^FIELD" /tmp/field.log); echo "$line"
num() { echo "$line" | sed -n "s/.*$1=\([0-9.]*\)\/r\([0-9]*\).*/\\$2/p"; }
before=$(num avant_depot 1); after=$(num apres_depot 1); later=$(num niveau3_10s 1); r_after=$(num apres_depot 2); r_l3=$(num niveau3_10s 2)
ok=1
awk "BEGIN{exit !($after >= $before + 39)}" || { echo "le dépôt n'a pas ajouté 4 charbons d'énergie"; ok=0; }
# 10 s at level 3 = 2 energy, plus resistance (carnivores pushed back) : allow up to 8
awk "BEGIN{exit !($later <= $after - 1.9 && $later > $after - 8)}" || { echo "la consommation niveau 3 est incorrecte"; ok=0; }
[ "$r_l3" -gt "$r_after" ] || { echo "le rayon n'a pas grandi au niveau 3"; ok=0; }
grep -qi "error" /tmp/field.log && { echo "erreurs dans le journal"; ok=0; }
[ $ok = 1 ] && { echo "FIELD TEST OK"; exit 0; } || { echo "FIELD TEST FAILED"; exit 1; }
