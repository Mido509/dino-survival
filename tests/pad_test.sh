#!/usr/bin/env bash
# Gamepad: move, aim, windows driven by the D-pad and A/B, actions window, back to keyboard.
# Usage: GODOT=/path/to/godot tests/pad_test.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$G" --headless --path . -- --map=small --seed=7 --world=padtest --fresh --profile=padtest --godmode \
  --give=palissade:3 --bot=pad --host --quit-after=40 > /tmp/pad.log 2>&1
line=$(grep "^PAD" /tmp/pad.log | head -1); echo "$line"
ok=1
for want in pad_active=true stick_moves=true right_stick_aims=true dpad_opens_craft=true craft_focus=true \
    still_in_window=true b_closes=true lb_actions=true first_is_wall=true a_places_wall=true actions_closed=true \
    start_pauses=true pause_focus=true keyboard_back=true focus_released=true; do
  echo "$line" | grep -q "\b$want\b" || { echo "attendu : $want"; ok=0; }
done
grep -hiE "script error|error:" /tmp/pad.log && { echo "erreurs dans le journal"; ok=0; }
[ $ok = 1 ] && { echo "PAD TEST OK"; exit 0; } || { echo "PAD TEST FAILED"; exit 1; }
