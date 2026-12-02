#!/usr/bin/env bash
# Save/load test: play 40 s as host with the bot, quit (autosave), reload the same world,
# check that wildlife, the player's inventory and the tamed dinos (field + ship) came back.
# Usage: GODOT=/path/to/godot tests/save_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$G" --headless --path . -- --map=classic --seed=7 --world=savetest --fresh --profile=saver --give=table_alchimie:1 --bot --host --quit-after=40 > /tmp/save1.log 2>&1
"$G" --headless --path . -- --map=classic --world=savetest --profile=saver --host --quit-after=4 > /tmp/save2.log 2>&1
r1=$(grep REPORT /tmp/save1.log); r2=$(grep REPORT /tmp/save2.log)
echo "avant : $r1"; echo "après : $r2"
val() { echo "$1" | sed -n "s/.*$2=\\([0-9]*\\).*/\\1/p"; }
ok=1
[ "$(val "$r1" wild)" = "$(val "$r2" wild)" ] || { echo "dinos sauvages différents"; ok=0; }
[ "$(val "$r1" my_items)" = "$(val "$r2" my_items)" ] || { echo "inventaire différent"; ok=0; }
[ "$(( $(val "$r1" tamed) + $(val "$r1" ship) ))" = "$(( $(val "$r2" tamed) + $(val "$r2" ship) ))" ] || { echo "dinos apprivoisés différents"; ok=0; }
[ "$(( $(val "$r1" my_items) + $(val "$r1" tamed) + $(val "$r1" ship) ))" -ge 1 ] || { echo "rien à sauvegarder, test non significatif"; ok=0; }
grep -q "Monde « savetest » chargé" /tmp/save2.log || { echo "le monde n'a pas été rechargé"; ok=0; }
grep -qi "error" /tmp/save1.log /tmp/save2.log && { echo "erreurs dans les journaux"; ok=0; }
[ $ok = 1 ] && { echo "SAVE TEST OK"; exit 0; } || { echo "SAVE TEST FAILED"; exit 1; }
