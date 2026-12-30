#!/usr/bin/env bash
# Local mirror of the headless CI gate. Desktop/headless only.
#   GODOT=/path/to/godot tests/run_gate.sh          quick gate: every suite except the long bot runs (~3 min)
#   GODOT=/path/to/godot tests/run_gate.sh --long   also the long bot runs (economy audit, reference bot, counts-only run)
#   GODOT=/path/to/godot tests/run_gate.sh --accept          only the Stage 1 acceptance run (stage1_run)
#   GODOT=/path/to/godot tests/run_gate.sh --long --accept   quick gate + long bot runs + Stage 1 acceptance
# The Stage 1 acceptance run fails by design until "the town runs itself" is met (logs/14 §5), so it has
# its own flag and never decides the --long result.
# Suites run in parallel (JOBS, default 4). Prints one line per suite and exits non-zero on any failure.
GODOT="${GODOT:-godot}"
LOGDIR="${LOGDIR:-/tmp/outpost-gate}"
JOBS="${JOBS:-4}"
mkdir -p "$LOGDIR"
QUICK="run_tests audit_p1 p2_tests live_playtest mobile_tests p3_tests p31_tests p32_tests p4_tests coherence_tests p5_tests p6_demo polish_tests release_tests sim_tests milestone_b_tests jobs_tests construction_tests content_tests barter_tests m2_tests look_tests m3_tests m4_tests m5_tests m6_tests ui_tests wo_tests phase3_tests phase0_tests phaseA_tests phaseB_tests phaseC_tests phaseD_tests r1_m0_tests r1_m1_tests r1_m2_tests r1_m4_tests v2_tests v2_ui_tests stage0_tests stage1_tests stage2_trade_tests stage2_map_tests stage3_C_tests bot_tests stage3_rhythm_tests stage3_spine_tests play_flow_tests free_play_tests look_levels_tests storage_routes_tests friendly_ui_tests automation_tests speed_tests many_sites_tests attack_tests orders_skills_tests order_loop_tests trips_tests smooth_tests rhythm_walls_tests deal_tests trade_tests guard_tests save_long_tests polish_start_tests polish_words_tests polish_fight_tests polish_waves_tests polish_runs_tests round2_core_tests round2_build_tests round2_trade_tests edge_tests foes_tests lines_tests taps_tests doors_tests supply_tests aggro_tests squads_tests tiers_tests warden_tests cities_tests powder_tests take_tests shared_store_tests queue_tests shelf_tests friends_nests_tests nests_tests plan_tests chains_tests sides_tests walls_tests stone_tests owner_day3_tests link_tests roads_tests tools_tests meaning_tests moves_tests forms_tests crew_tests leaves_tests fine_tests grow_tests skills_tests two_cities_tests"
LONG="econ_tests m7_report r1_m1_run"
ACCEPT="stage1_run"
want_long=0; want_accept=0
for arg in "$@"; do
  case "$arg" in
    --long) want_long=1;;
    --accept) want_accept=1;;
    *) echo "usage: tests/run_gate.sh [--long] [--accept]" >&2; exit 2;;
  esac
done
suites="$QUICK"
[ $want_long = 1 ] && suites="$QUICK $LONG"
[ $want_accept = 1 ] && [ $want_long = 0 ] && suites=""

run_one() {
  t=$1
  [ -f "tests/$t.gd" ] || exit 0
  extra=""; [ "$t" = p6_demo ] && extra="--fixed-fps 60"
  limit=240; case "$t" in m4_tests|r1_m1_run|econ_tests|m7_report|stage1_run) limit=600;; esac
  timeout $limit "$GODOT" --headless $extra --path . --script "res://tests/$t.gd" > "$LOGDIR/$t.log" 2>&1
  rc=$?
  bad=$(grep -cE 'SCRIPT ERROR:|Parse Error:|ERROR:|FAIL:' "$LOGDIR/$t.log")
  echo "$t rc=$rc bad=$bad :: $(grep -E '[0-9]+/[0-9]+|checks passed' "$LOGDIR/$t.log" | tail -1)"
}
export -f run_one
export GODOT LOGDIR

status=0
if [ -n "$suites" ]; then
  out=$(printf '%s\n' $suites | xargs -P "$JOBS" -I{} bash -c 'run_one {}' | sort)
  echo "$out"
  if echo "$out" | grep -qE 'rc=[^0]|bad=[^0]'; then
    echo "GATE: FAIL"; status=1
  else
    echo "GATE: PASS ($(echo "$out" | wc -l) suites)"
  fi
fi
if [ $want_accept = 1 ]; then
  acc=$(printf '%s\n' $ACCEPT | xargs -P "$JOBS" -I{} bash -c 'run_one {}' | sort)
  echo "$acc"
  if echo "$acc" | grep -qE 'rc=[^0]|bad=[^0]'; then
    echo "ACCEPT: FAIL"; status=1
  else
    echo "ACCEPT: PASS"
  fi
fi
exit $status
