#!/usr/bin/env bash
# Headless co-op test: one host + one scripted client that captures dinos.
# Usage: GODOT=/path/to/godot tests/net_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$G" --headless --path . -- --host --profile=host --quit-after=30 > /tmp/host.log 2>&1 &
sleep 3
"$G" --headless --path . -- --join=127.0.0.1 --profile=client --bot --quit-after=25 > /tmp/client.log 2>&1
wait
host=$(grep REPORT /tmp/host.log); client=$(grep REPORT /tmp/client.log)
echo "$host"; echo "$client"
ht=$(echo "$host" | sed -n 's/.*tamed=\([0-9]*\).*/\1/p'); ct=$(echo "$client" | sed -n 's/.*tamed=\([0-9]*\).*/\1/p')
if [ -n "$ht" ] && [ "$ht" -ge 1 ] && [ "$ht" = "$ct" ] && ! grep -qi "error" /tmp/host.log /tmp/client.log; then
  echo "NET TEST OK"; exit 0
fi
echo "NET TEST FAILED"; exit 1
