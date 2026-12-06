#!/usr/bin/env bash
# Same tests as run_all.sh, in 3 lanes side by side (each lane on its own network port,
# DINO_TEST_PORT), then the dedicated server test alone. About 3 times faster.
# Tests sharing a profile stay in the same lane. Usage: GODOT=/path/to/godot tests/run_parallel.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
lane() {
  local port=$1; shift
  local fail=0
  for t in "$@"; do
    if [ "$t" = unit ]; then
      "$G" --headless --path . --script res://tests/run_tests.gd | tail -1 | grep -q " 0 failures" && echo "unit OK" || { echo "unit FAILED"; fail=1; }
    else
      DINO_TEST_PORT=$port GODOT="$G" "tests/$t.sh" > "/tmp/$t.out" 2>&1 && echo "$t OK" || { echo "$t FAILED (voir /tmp/$t.out)"; fail=1; }
    fi
  done
  return $fail
}
lane 24701 unit net_test rejoin_test jump_test boss_test field_test travel_test survival_test allies_test pad_test > /tmp/lane_a.out 2>&1 &
a=$!
lane 24702 save_test wall_test weapons_test struct_test home_test work_test copper_test modules_test minibosses_test > /tmp/lane_b.out 2>&1 &
b=$!
lane 24703 bridge_test outpost_test codex_test quest_test clock_test fauna_test zone_test hide_test iron_test elites_test groups_test i18n_test > /tmp/lane_c.out 2>&1 &
c=$!
fail=0
wait $a || fail=1
wait $b || fail=1
wait $c || fail=1
cat /tmp/lane_a.out /tmp/lane_b.out /tmp/lane_c.out
GODOT="$G" tests/server_test.sh > /tmp/server_test.out 2>&1 && echo "server_test OK" || { echo "server_test FAILED (voir /tmp/server_test.out)"; fail=1; }
exit $fail
