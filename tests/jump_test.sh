#!/usr/bin/env bash
# Era jump test (host + voting client): Trias workbench -> vote -> Jurassic, alchemy table there
# -> vote -> back to Trias. Each era must keep its own structures, in the game and in the save file.
# Usage: GODOT=/path/to/godot tests/jump_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$G" --headless --path . -- --map=classic --seed=5 --world=jumptest --fresh --profile=host --godmode --defeated=postosuchus \
  --give=etabli:1,table_alchimie:1,charbon:4 --bot=jump --host --quit-after=70 > /tmp/jump_host.log 2>&1 &
sleep 3
"$G" --headless --path . -- --map=classic --join=127.0.0.1 --profile=voter --bot=voter --quit-after=64 > /tmp/jump_client.log 2>&1
wait
grep -hE "propose|Saut|Arrivée|refusé" /tmp/jump_host.log | head -8
echo "client :"; grep -hE "Arrivée" /tmp/jump_client.log | head -4
grep -h "^JUMP" /tmp/jump_host.log; grep -h "^ERA" /tmp/jump_host.log /tmp/jump_client.log
SAVE=$(find ~/.local/share/godot/app_userdata -name jumptest.json | head -1)
python3 - "$SAVE" <<'PY'
import json,sys
d=json.load(open(sys.argv[1]))
eras=d["eras"]
print("sauvegarde : ère courante", d["current_era"], "; ères :", {k:[s["kind"] for s in v["structures"]] for k,v in eras.items()})
ok = d["version"]==2 and d["current_era"]=="trias" and [s["kind"] for s in eras["trias"]["structures"]]==["etabli"] \
     and [s["kind"] for s in eras["jurassique"]["structures"]]==["alchimie"] and eras["trias"]["seed"]!=eras["jurassique"]["seed"]
sys.exit(0 if ok else 1)
PY
save_ok=$?
ok=1
grep -q "^JUMP trias:\[etabli\] jurassique:\[\] jurassique:\[alchimie\] trias:\[etabli\]" /tmp/jump_host.log || { echo "les structures ne suivent pas les ères"; ok=0; }
grep -q "Arrivée : Jurassique" /tmp/jump_client.log || { echo "le client n'a pas reçu la carte du Jurassique"; ok=0; }
grep -q "^ERA current=trias" /tmp/jump_client.log || { echo "le client n'est pas revenu au Trias"; ok=0; }
[ $save_ok = 0 ] || { echo "sauvegarde incorrecte"; ok=0; }
grep -qi "error" /tmp/jump_host.log /tmp/jump_client.log && { echo "erreurs dans les journaux"; grep -i -A2 error /tmp/jump_host.log /tmp/jump_client.log | head -8; ok=0; }
[ $ok = 1 ] && { echo "JUMP TEST OK"; exit 0; } || { echo "JUMP TEST FAILED"; exit 1; }
