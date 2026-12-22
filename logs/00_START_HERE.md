> **Update 2026-12-08:** the current design is [`design/outpost_pack/OUTPOST_MASTER.md`](../design/outpost_pack/OUTPOST_MASTER.md) (Part A); the R1 plan is [`13_R1_EXECUTION_PLAN.md`](13_R1_EXECUTION_PLAN.md); implementation work is split into cards in [`tasks/`](../tasks/README.md) (board: `tasks/STATUS.md`). The working line is the valley line (`audit/valley-trade-integrity` lineage). Status text below is older.

# Quick handoff
> **Run-based game (owner, 2026-12-22, save schema 36).** This replaces every older line here that says nobody dies, no enemy enters your land, danger is only by choice, or that feasts, village gifts, home comforts, training levels or Guard jobs exist. Rules: logs/01 "Runs, attacks, gear and guards"; quotes: logs/05.

## What is Outpost?
An Android-first, portrait, continuous low-poly 3D settlement strategy/automation sandbox with optional survival combat. The player builds a small outpost, delegates work to visible recruits, manages finite capacity and shared resources, chooses investments, expands territory, and decides whether to accept bounded danger. Inspiration: Last Stronghold: Idle Survival's accessible one-thumb movement, elevated camera, auto-gathering and base progression; Outpost is an original game, not a clone or asset extraction.

## Player experience
Think → act → automate → observe → optimize. The intended appeal is planning, trade-offs, watching physical logistics and experimenting without stress. The player can actively gather/fight but gradually delegates repetitive work. Losses matter but must never wipe an ordinary run. No monetization, ads, premium currency, forced waiting, automatic raids, passive hunger/decay, offline danger, multiplayer, cloud backend or live-service dependency in the demo.

## Non-negotiable constraints
- (Replaced 2026-12-22: attacks come by the clock and break buildings; see the note at the top.) - Explicitly accepted danger only; no automatic combat or settlement raids.
- Safe manual/guided retreat; emergency player stop-loss at 20 HP. Permanent settlement losses bounded as described in 01.
- Finite storage/cargo/ammo, protected reserves, atomic transactions. Never delete overflow silently; never mint goods to cover a shortfall (there is no gold since Phase 2 M1).
- Real physical worker trips and actual guard staffing; no magical remote deposits or empty-post protection.
- One owned starting territory, adjacent claims, grid building with validated access. Keep safe resource routes open.
- Local saves and recovery; no offline simulation; restore paused at normal speed. Never introduce an irreversible action without a recovery path.
- Android primary; Windows secondary preview. Godot 4.4.1 standard/GDScript/GL Compatibility. Use original or explicitly licensed assets.
- Owner wants AI to do implementation, not manual modeling/coding; ask only consequential design questions. Keep routine technical work autonomous within approved constraints.

## Current status
Demo v0.20, all P0–P11 implemented. 684 verified assertions, including live physics, entire starting-stock demo journey, full-map coherence, release adversarial/balance and actual desktop-rendered portrait tests. Android ARM64 and Windows x64 artifacts built. Test-signed only. Real Android device FPS/heat/touch/cutouts, human fun/pacing and Windows GUI launch not verified. Balance remains provisional. Feature freeze: prioritize observed bugs and usability rather than adding systems blindly.

## Fast start for another agent
1. Fetch the latest `main` head (the working line since 2026-12-10) and inspect changed files since this snapshot. Do not assume the snapshot is still newest.
2. Read 01, 02 and 03; identify the relevant subsystem, its tests and current rules.
3. Run/import with Godot 4.4.1 or use the repository CI. Do not claim tests without logs.
4. Implement a narrow change, add regression coverage, rerun full gate, document evidence and limitations.
5. Commit to the working branch only with a non-force update. No merge into main without owner approval.

Current [README](../README.md), [playtest guide](../DEMO_PLAYTEST.md) and [CI](https://github.com/LightningEg/V/actions/runs/47774968551).
