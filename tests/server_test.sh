#!/usr/bin/env bash
# Dedicated server: map_mode "explored" by default (server.cfg), no player of its own, wrong password refused, right password joins,
# pauses when the last player leaves (clock frozen), commands file (save, stop),
# and with --pause-when-empty=false the world keeps running while empty.
# Usage: GODOT=/path/to/godot tests/server_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
D=/tmp/servertest; rm -rf "$D"; mkdir -p "$D"
ok=1
clock() { python3 -c "import json;print(json.load(open('$1/saves/serveur.json'))['clock']['t'])"; }
cmd() { echo "$2" > "$1/server_commands.txt"; sleep 2; }
# 1. pause when empty
"$G" --headless --path . -- --server --data-dir="$D/a" --port=24700 --map=small --seed=5 --password=pw --quit-after=70 > /tmp/server_a.log 2>&1 &
SA=$!
sleep 6
"$G" --headless --path . -- --join=127.0.0.1:24700 --join-password=faux --profile=srvbad --quit-after=6 > /tmp/server_bad.log 2>&1
grep -q "mot de passe incorrect" /tmp/server_bad.log || { echo "mauvais mot de passe pas refusé"; ok=0; }
"$G" --headless --path . -- --join=127.0.0.1:24700 --join-password=pw --profile=srvgood --quit-after=8 > /tmp/server_good.log 2>&1
grep -q "REPORT role=client players=1" /tmp/server_good.log || { echo "le bon mot de passe n'a pas permis de jouer"; ok=0; }
sleep 2
grep -q "Monde en pause" /tmp/server_a.log || { echo "pas de pause"; ok=0; }
grep -q "Carte des joueurs : explored" /tmp/server_a.log || { echo "carte : le serveur n'est pas en mode exploré par défaut"; ok=0; }
grep -q "map_mode" "$D/a/server.cfg" || { echo "map_mode absent de server.cfg"; ok=0; }
grep -q "Monde relancé" /tmp/server_a.log || { echo "pas de reprise à l'arrivée du joueur"; ok=0; }
cmd "$D/a" save; t1=$(clock "$D/a"); sleep 4; cmd "$D/a" save; t2=$(clock "$D/a")
[ "$t1" = "$t2" ] || { echo "l'horloge tourne en pause ($t1 -> $t2)"; ok=0; }
cmd "$D/a" stop; sleep 2
kill -0 $SA 2>/dev/null && { echo "le serveur ne s'est pas arrêté"; ok=0; kill $SA; }
grep -q "Arrêt : sauvegarde" /tmp/server_a.log || { echo "pas d'arrêt propre"; ok=0; }
# 2. keeps running when empty
"$G" --headless --path . -- --server --data-dir="$D/b" --port=24701 --map=small --seed=5 --pause-when-empty=false --quit-after=40 > /tmp/server_b.log 2>&1 &
SB=$!
sleep 6
cmd "$D/b" save; t1=$(clock "$D/b"); sleep 4; cmd "$D/b" save; t2=$(clock "$D/b")
python3 -c "import sys; sys.exit(0 if float('$t2') > float('$t1') + 2 else 1)" || { echo "le monde ne tourne pas sans joueur ($t1 -> $t2)"; ok=0; }
grep -q "Monde en pause" /tmp/server_b.log && { echo "pause alors qu'elle est désactivée"; ok=0; }
cmd "$D/b" stop; sleep 1; kill $SB 2>/dev/null
grep -hiE "script error" /tmp/server_a.log /tmp/server_b.log /tmp/server_good.log && { echo "erreurs dans les journaux"; ok=0; }
[ $ok = 1 ] && { echo "SERVER TEST OK"; exit 0; } || { echo "SERVER TEST FAILED"; exit 1; }
