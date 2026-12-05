#!/usr/bin/env bash
# Journal and lab: observation, flora, taming, kill sample, lab analysis (energy, one at a time),
# boss sample refused until the lab is upgraded, boss analysis finished during the absence.
# Usage: GODOT=/path/to/godot tests/codex_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$G" --headless --path . -- --map=classic --seed=7 --world=codextest --fresh --profile=codex --godmode \
  --give=echantillon_coelophysis:1,echantillon_eoraptor:1,echantillon_postosuchus:1,module_labo:1 \
  --bot=codex --host --quit-after=9 > /tmp/codex1.log 2>&1
"$G" --headless --path . -- --map=classic --world=codextest --profile=codex --godmode \
  --offline-skew=400 --bot=codex --host --quit-after=4 > /tmp/codex2.log 2>&1
a=$(grep "^CODEX" /tmp/codex1.log); b=$(grep "^CODEX" /tmp/codex2.log)
echo "$a"; echo "$b"
ok=1
for want in lab_busy=true energy_paid=true sample_used=true one_at_a_time=true lab_complete=true boss_needs_module=true \
            lab_upgraded=true flora=true tamed_complete=true observed=true kill_sample=true boss_lab_started=true; do
  echo "$a" | grep -q "\b$want\b" || { echo "attendu : $want"; ok=0; }
done
echo "$b" | grep -q "\bboss_done_offline=true\b" || { echo "attendu : boss_done_offline=true"; ok=0; }
echo "$b" | grep -q "\bmodule_saved=true\b" || { echo "attendu : module_saved=true"; ok=0; }
grep -iE "script error|error:" /tmp/codex1.log /tmp/codex2.log && { echo "erreurs dans le journal"; ok=0; }
[ $ok = 1 ] && { echo "CODEX TEST OK"; exit 0; } || { echo "CODEX TEST FAILED"; exit 1; }
