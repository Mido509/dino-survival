#!/usr/bin/env bash
# Structured map with a client: resources by chunks on both sides, harvest synced,
# water blocks, wildlife around players, harvested resources saved.
# Usage: GODOT=/path/to/godot tests/struct_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$G" --headless --path . -- --map=small --seed=7 --world=structtest --fresh --profile=shost --godmode --bot=struct --host --quit-after=30 > /tmp/struct_host.log 2>&1 &
sleep 6
"$G" --headless --path . -- --join=127.0.0.1 --profile=sclient --godmode --bot=struct --quit-after=24 > /tmp/struct_client.log 2>&1
wait
h=$(grep "^STRUCT" /tmp/struct_host.log); c=$(grep "^STRUCT" /tmp/struct_client.log)
echo "hôte   : $h"; echo "client : $c"
ok=1
uid=$(echo "$h" | sed -n 's/.*harvested_uid=\([0-9]*\).*/\1/p')
for want in host_depleted=true water_blocks=true wild_far=0 saved_depleted=true saved_nodes=0; do
  echo "$h" | grep -q "\b$want\b" || { echo "hôte, attendu : $want"; ok=0; }
done
echo "$h" | grep -qE "wild=([1-9][0-9]*)" || { echo "aucun dino sauvage autour des joueurs"; ok=0; }
n=$(echo "$h" | sed -n 's/.*host_nodes=\([0-9]*\).*/\1/p'); t=$(echo "$h" | sed -n 's/.*total_resources=\([0-9]*\).*/\1/p')
[ -n "$n" ] && [ "$n" -gt 0 ] && [ "$n" -lt $((t / 4)) ] || { echo "l'hôte charge trop ou pas de ressources ($n sur $t)"; ok=0; }
echo "$c" | grep -qE "client_nodes=[1-9]" || { echo "le client n'a chargé aucune ressource"; ok=0; }
echo "$c" | grep -qE "client_depleted=([0-9,]*,)?$uid(,|\s|$)" || { echo "le client n'a pas reçu la récolte (uid $uid)"; ok=0; }
grep -hiE "script error|error:" /tmp/struct_host.log /tmp/struct_client.log && { echo "erreurs dans les journaux"; ok=0; }
[ $ok = 1 ] && { echo "STRUCT TEST OK"; exit 0; } || { echo "STRUCT TEST FAILED"; exit 1; }
