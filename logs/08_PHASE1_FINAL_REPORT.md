# Phase 1 final report (2026-12-07)
All four milestones and the hero-in-sim work are merged into `prototype/v0.1` (PRs #1, #3, #4, #5; CI green on each head). Headless/desktop evidence only: no Android device run.

## What exists now
- **Sim core (A):** `scripts/sim/` (SimWorld, workers, enemies, hero, clock, commands). Fixed 0.1 s step, determinism/1×=16×/conservation/save-continuation tests. Save schema v7 (v1–v6 migrate).
- **Hero (A6/B):** movement, auto-gather, deposit, nest combat (wind-up → impact → recovery, sticky target, 70% move while attacking, dash incl. touch button) run in the sim. Follow-cam default; optional overview map (unlock 5 sim-min); tap-selection cards; hero work aura.
- **Storage (C0):** per-holder inventories (HQ + depots); physical drop-off; totals derived.
- **Jobs (C):** job board, transporter/operator/builder/generalist roles, ammo-bench station, facts-only cards, priorities.
- **Construction (D):** sites with reserved materials, delivered by transporters, built by builders or the hero; lossless cancel.
- **Assets:** CC0 KayKit-derived animated characters (hero, workers, enemies) loaded at runtime; provenance in `logs/04_ASSETS_PROVENANCE.md`.

## Test evidence at the end of Phase 1
Earlier P0–P11 scripts 621 checks + rendered portrait smoke 63 (the 684 baseline, fixtures migrated as listed in the changelog) plus `sim_tests` 108, `milestone_b_tests` 36, `jobs_tests` 43, `construction_tests` 47. 60-worker benchmark ≈ 0.3 ms per fixed step on a cloud container (not a phone).

## Open items carried forward (not done in Phase 1)
- Raid/patrol combat still runs per physics frame in the world (nest combat is in the sim).
- Gatherers do not drop off at a station input that requests the good; no gathering huts; the hero cannot withdraw goods from storage.
- Night/unlit and hunger steps: hunger is removed by owner decision; night arrives in Phase 2 M4.
- `guard(post)` is the v0.20 guard role, not yet a general order model (zones, waypoints, queues).
- Spending (market, recruit, trades) still draws from derived totals: stations/sites now require physical delivery; goods spent elsewhere do not.
- Policies (autonomy buy/sell) still execute only at safe HQ.

## What the owner should try on a phone
1. Joystick feel: start, stop, wall sliding, auto-gather cadence, deposit at the pad, dash button during a fight.
2. Fast-forward (1×…16×) while standing away from HQ; make sure it stops when you touch the joystick or accept a fight.
3. Overview map after ~5 minutes (pinch together to zoom out, apart to zoom in, tap your hero to snap back) and tapping a worker, building or site for its card.
4. Place a depot and watch the site: assign a transporter and a builder (People panel) or stand at the site yourself.
5. The new characters at phone size (readability, the purple Shambler detail), performance with all six recruits.
6. Pause/background/resume and a saved game from before this build (v3 saves should load).
