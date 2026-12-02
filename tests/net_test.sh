#!/usr/bin/env bash
# Headless co-op test: one host + one scripted client (--bot).
# The bot captures a peaceful dino, orders its allies to attack, then fights an aggressive dino.
# Pass criteria: at least one taming, host and client agree on the field state, no error in the logs.
# Usage: GODOT=/path/to/godot tests/net_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$G" --headless --path . -- --map=classic --seed=${SEED:-7} --world=nettest --fresh --host --profile=host --godmode --give=table_alchimie:1 --quit-after=65 > /tmp/host.log 2>&1 &
sleep 3
"$G" --headless --path . -- --map=classic --join=127.0.0.1 --profile=client --bot --quit-after=60 > /tmp/client.log 2>&1
wait
host=$(grep REPORT /tmp/host.log); client=$(grep REPORT /tmp/client.log)
echo "$host"; echo "$client"
val() { echo "$1" | sed -n "s/.*$2=\([0-9]*\).*/\1/p"; }
captures=$(grep -c "apprivoisé par" /tmp/host.log)
hits=$(val "$host" ally_hits)
# the client leaves first: by the time the host reports, the client's dinos are in the ship (stasis)
same_field=$([ "$(val "$host" wild)" = "$(val "$client" wild)" ] && [ "$(( $(val "$host" tamed) + $(val "$host" ship) ))" -ge "$(val "$client" tamed)" ] && echo 1 || echo 0)
errors=$(grep -ci "error" /tmp/host.log /tmp/client.log | awk -F: '{s+=$2} END {print s}')
echo "captures=$captures ally_hits=$hits same_field=$same_field errors=$errors"
# ally combat is checked in weapons_test (deterministic); here: taming, sync, no errors
if [ "$captures" -ge 1 ] && [ "$same_field" = 1 ] && [ "$errors" = 0 ]; then
  echo "NET TEST OK"; exit 0
fi
echo "NET TEST FAILED"; exit 1
