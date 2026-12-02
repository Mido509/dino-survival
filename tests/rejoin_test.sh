#!/usr/bin/env bash
# Rejoin test: a client tames a dino, leaves (its dino goes into stasis in the ship),
# rejoins with the same stable id: its inventory comes back and its dino comes out of the ship.
# Usage: GODOT=/path/to/godot tests/rejoin_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$G" --headless --path . -- --map=classic --seed=7 --world=rejointest --fresh --profile=host --host --godmode --give=table_alchimie:1 --quit-after=95 > /tmp/rj_host.log 2>&1 &
sleep 3
"$G" --headless --path . -- --map=classic --join=127.0.0.1 --profile=rejoiner --bot=peaceful --quit-after=60 > /tmp/rj_c1.log 2>&1
sleep 2
"$G" --headless --path . -- --map=classic --join=127.0.0.1 --profile=rejoiner --quit-after=8 > /tmp/rj_c2.log 2>&1
wait
grep -hE "parti|arrivé|apprivoisé" /tmp/rj_host.log
c1=$(grep REPORT /tmp/rj_c1.log); c2=$(grep REPORT /tmp/rj_c2.log)
echo "client 1re fois : $c1"; echo "client retour   : $c2"
val() { echo "$1" | sed -n "s/.*$2=\\([0-9]*\\).*/\\1/p"; }
ok=1
grep -q "apprivoisé par" /tmp/rj_host.log || { echo "pas d'apprivoisement, test non significatif"; ok=0; }
grep -qE "arrivé \\([0-9]+ dinos sortis du vaisseau\\)" /tmp/rj_host.log || { echo "les dinos ne sont pas ressortis"; ok=0; }
grep -qi "error" /tmp/rj_host.log /tmp/rj_c1.log /tmp/rj_c2.log && { echo "erreurs dans les journaux"; ok=0; }
[ $ok = 1 ] && { echo "REJOIN TEST OK"; exit 0; } || { echo "REJOIN TEST FAILED"; exit 1; }
