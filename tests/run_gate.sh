#!/usr/bin/env bash
# Local mirror of the headless CI gate. Usage: GODOT=/path/to/godot tests/run_gate.sh
# Prints per-script result and a total of "N/M" summaries. Desktop/headless only.
GODOT="${GODOT:-godot}"
LOGDIR="${LOGDIR:-/tmp/outpost-gate}"
mkdir -p "$LOGDIR"
status=0
for t in run_tests audit_p1 p2_tests live_playtest mobile_tests p3_tests p31_tests p32_tests p4_tests coherence_tests p5_tests p6_demo polish_tests release_tests sim_tests milestone_b_tests jobs_tests construction_tests content_tests barter_tests m2_tests look_tests m3_tests m4_tests m5_tests m6_tests m7_report econ_tests ui_tests wo_tests phase3_tests phase0_tests phaseA_tests phaseB_tests phaseC_tests phaseD_tests r1_m0_tests r1_m1_tests r1_m2_tests r1_m4_tests r1_m1_run; do
  [ -f "tests/$t.gd" ] || continue
  extra=""; [ "$t" = p6_demo ] && extra="--fixed-fps 60"
  limit=240; [ "$t" = m4_tests ] && limit=600; [ "$t" = r1_m1_run ] && limit=600
  timeout $limit "$GODOT" --headless $extra --path . --script "res://tests/$t.gd" > "$LOGDIR/$t.log" 2>&1
  rc=$?
  bad=$(grep -cE 'SCRIPT ERROR:|Parse Error:|ERROR:|FAIL:' "$LOGDIR/$t.log")
  echo "$t rc=$rc bad=$bad :: $(grep -E '[0-9]+/[0-9]+|checks passed' "$LOGDIR/$t.log" | tail -1)"
  if [ "$rc" != 0 ] || [ "$bad" != 0 ]; then status=1; fi
done
exit $status
