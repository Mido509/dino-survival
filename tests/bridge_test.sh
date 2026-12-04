#!/usr/bin/env bash
# Bridges: a main crossing has a bridge, the player walks over it and cannot step off the deck into the water.
# Usage: GODOT=/path/to/godot tests/bridge_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$G" --headless --path . -- --map=small --seed=7 --world=bridgetest --fresh --profile=bridge --bot=bridge --host --quit-after=9 > /tmp/bridge.log 2>&1
line=$(grep "^BRIDGE" /tmp/bridge.log); echo "$line"
ok=1
for want in crossed=true stays_on_deck=true; do
  echo "$line" | grep -q "\b$want\b" || { echo "attendu : $want"; ok=0; }
done
grep -iE "script error|error:" /tmp/bridge.log && { echo "erreurs dans le journal"; ok=0; }
[ $ok = 1 ] && { echo "BRIDGE TEST OK"; exit 0; } || { echo "BRIDGE TEST FAILED"; exit 1; }
