#!/usr/bin/env bash
# Boss test: walk to the arid plain, place the offering, kill the Postosuchus with a spear (godmode),
# check the victory is recorded and survives a reload.
# Usage: GODOT=/path/to/godot tests/boss_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$G" --headless --path . -- --map=classic --seed=11 --world=bosstest --fresh --profile=btest --godmode \
  --give=offrande_postosuchus:1,lance:1 --bot=boss --host --quit-after=90 > /tmp/boss.log 2>&1
"$G" --headless --path . -- --map=classic --world=bosstest --profile=btest --host --quit-after=3 > /tmp/boss2.log 2>&1
grep -hE "surgit|rugit|vaincu|retourne|Cœur|Il faut" /tmp/boss.log | head
b1=$(grep BOSSES /tmp/boss.log); b2=$(grep BOSSES /tmp/boss2.log); echo "$b1"; echo "après rechargement : $b2"
ok=1
grep -q "surgit" /tmp/boss.log || { echo "le boss n'a pas été invoqué"; ok=0; }
grep -q "rugit" /tmp/boss.log || { echo "pas de phase 2"; ok=0; }
echo "$b1" | grep -q "defeated=postosuchus" || { echo "boss non vaincu"; ok=0; }
grep -q "Cœur de Postosuchus" /tmp/boss.log || { echo "pas de récompense"; ok=0; }
echo "$b2" | grep -q "defeated=postosuchus" || { echo "victoire non sauvegardée"; ok=0; }
grep -qi "error" /tmp/boss.log /tmp/boss2.log && { echo "erreurs dans les journaux"; ok=0; }
[ $ok = 1 ] && { echo "BOSS TEST OK"; exit 0; } || { echo "BOSS TEST FAILED"; exit 1; }
