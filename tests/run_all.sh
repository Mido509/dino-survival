#!/usr/bin/env bash
# Runs every test. Usage: GODOT=/path/to/godot tests/run_all.sh
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
fail=0
"$G" --headless --path . --script res://tests/run_tests.gd | tail -1 | grep -q " 0 failures" && echo "unit OK" || { echo "unit FAILED"; fail=1; }
for t in net_test save_test rejoin_test weapons_test boss_test field_test jump_test wall_test struct_test home_test work_test bridge_test codex_test quest_test clock_test fauna_test travel_test server_test zone_test survival_test copper_test hide_test iron_test modules_test outpost_test allies_test elites_test groups_test minibosses_test pad_test i18n_test; do
  GODOT="$G" "tests/$t.sh" > "/tmp/$t.out" 2>&1 && echo "$t OK" || { echo "$t FAILED (voir /tmp/$t.out)"; fail=1; }
done
exit $fail
