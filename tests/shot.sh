#!/usr/bin/env bash
# Renders the game in a virtual display and saves a screenshot (dev tool).
# Usage: GODOT=... tests/shot.sh out.png SECONDS [extra args after --]
set -u
G="${GODOT:-godot}"; OUT="$1"; SECS="$2"; shift 2
cd "$(dirname "$0")/.."
xvfb-run -a -s "-screen 0 1920x1080x24" "$G" --path . --rendering-driver opengl3 --resolution 1920x1080 -- \
  --screenshot="$OUT@$SECS" --quit-after=$((${SECS%.*} + 2)) "$@" 2>&1 | grep -E "SCREENSHOT|ERROR" | head -5
