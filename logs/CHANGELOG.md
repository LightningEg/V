# AI developer handoff log
Append new dated entries below. Summaries should describe what actually changed, not planned work. Use commit/run IDs, mark known limitations and specify any owner-approved material decisions.

## 2026-12-07 — Baseline v0.20 / knowledge base initialization
- Baseline source: `309553a54e42a3bdb07034a7f974bd0c6f318dce0d6bf457ee588e0d8f597049`.
- Documentation head before this handoff: `476c02676182f092858418f5e2a0d6bf8d602166ef06d828991d5be0ba38b6ce`.
- P0–P11 complete; original procedural low-poly assets; Android-first portrait game; safe voluntary risk, autonomous economy, hybrid construction, local saves.
- [Verified CI](https://github.com/LightningEg/V/actions/runs/47774968551): 684/684 automated assertions; 12,000 ledger operations, 240 model openings, 20 simulated-minute soak. Android and Windows exported and validated. See 06 for actual artifact links.
- Owner requested a repository logs folder to help future AI understand the project. This documentation commit adds that knowledge base and root agent entry point; no gameplay, assets, configuration, tests or build logic changed. No new gameplay test claim for documentation-only work.
- Open gate: physical Android playtest, subjective pacing and actual performance; production signing and main merge not approved.

## 2026-12-07 — Phase 1 / Milestone A: simulation core extraction (branch `phase1/commander`)
- Scope: owner-approved Phase 1 (`SONNET_PROMPT_PHASE1.md`, `DESIGN_DIRECTION.md` copied to repo root). Milestone A only; no gameplay change intended.
- Changes: new `scripts/sim/` (`sim_world`, `sim_commands`, `sim_worker`, `sim_enemy`, `sim_clock`); `recruit.gd`/`walker.gd` are thin interpolating views; `bootstrap_world.gd` command paths route through `SimWorld.apply`; worker/policy/objective ticking is `SimWorld.step()` driven by `advance(delta, speed)`; `balance.json` `clock` section + validation; speeds 1/2/4/8/16; save schema v4 (v1–v3 migrate, adds sim clock, difficulty, worker route/produced); HUD shows season/day; `tests/sim_tests.gd` (39 checks) and `tests/run_gate.sh`; CI workflow gains `phase1/**` push trigger and the sim step.
- Evidence (local, desktop headless Godot 4.4.1, not a device): all pre-existing scripts pass after migration: 81+16+42+12+14+79+28+58+55+68+71+40+26+31 = 621 headless checks plus 63 rendered portrait checks (xvfb, software GL) = 684, plus 39 new sim checks. New checks: determinism (10,000 steps, same digest), 1× vs 16× equivalence, ledger conservation over 100,000 steps (no policies; stock+cargo+cache = initial + gathered at 20 checkpoints), save→load→continue equals uninterrupted, v3→v4 migration, validation rejects, benchmark (60 workers, 1 building: ~0.3 ms per fixed step in this cloud container, desktop headless). CI run link: see the Actions run for the branch head (not yet recorded here).
- Migrated tests (same intent, listed per the brief): enemy fixture teleports `walker.position = v` → `walker.place(v)` in audit_p1, coherence_tests, live_playtest, p3_tests, p4_tests, run_tests (17 lines); p31_tests sets `worker.sim.position` alongside `worker.position`; p4_tests and p5_tests expect migrated saves at `schema==4` (was 3) and p5 caption renamed. No assertion was weakened or removed.
- Known limitations: the one-section map admits one depot plus a few guard posts, so the 40-building benchmark is not reachable (benchmark uses what the rules allow); the continuation test cannot distinguish stored vs recomputed routes (both give identical results in the fixture); hero combat (`CharacterBody3D`) is still scene-driven; acceleration still requires safe HQ with the hero idle (Milestone B removes this); no Android device measurement.

## Template for future entries
- Date / version / author or agent:
- Owner request and scope:
- Actual changes / files:
- Decisions and rationale:
- Evidence (commit, tests, CI, artifacts; or explicitly not run):
- Remaining issues / next step:
