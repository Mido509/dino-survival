#!/usr/bin/env bash
# Work posts: workers produce live, stock collected, release/reassign, workers saved with the era,
# production during the absence on reload (guarded post: part lost).
# Usage: GODOT=/path/to/godot tests/work_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$G" --headless --path . -- --map=classic --seed=7 --world=worktest --fresh --profile=work --godmode \
  --give=poste_travail:1 --spawn-at=420,420 --work-speed=60 --bot=work --host --quit-after=8 > /tmp/work1.log 2>&1
"$G" --headless --path . -- --map=classic --world=worktest --profile=work --godmode \
  --offline-skew=3600 --bot=work --host --quit-after=5 > /tmp/work2.log 2>&1
a=$(grep "^WORK" /tmp/work1.log); b=$(grep "^WORK" /tmp/work2.log)
echo "partie 1 : $a"; echo "partie 2 : $b"
ok=1
for want in workers=3 stock_live=true collected=true stock_after_take=0 workers_after_release=0 workers_again=3 field_mode=veille; do
  echo "$a" | grep -q "\b$want\b" || { echo "partie 1, attendu : $want"; ok=0; }
done
for want in workers_back=3 report=guarded; do
  echo "$b" | grep -q "\b$want\b" || { echo "partie 2, attendu : $want"; ok=0; }
done
echo "$b" | grep -qE "stock_offline=[1-9]" || { echo "rien produit pendant l'absence"; ok=0; }
grep -iE "script error|error:" /tmp/work1.log /tmp/work2.log && { echo "erreurs dans les journaux"; ok=0; }
[ $ok = 1 ] && { echo "WORK TEST OK"; exit 0; } || { echo "WORK TEST FAILED"; exit 1; }
