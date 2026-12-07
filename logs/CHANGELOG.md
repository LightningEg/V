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

## 2026-12-07 — Phase 1 / A6 (partial): hero becomes a sim unit (A6a movement, A6b gather/deposit)
- Owner direction (relayed by the planning session, consistent with the updated brief on `main`): hero stays; movement, gather, deposit and combat must run inside the deterministic sim; follow-cam default; hero feel at least v0.20.
- Done: `SimHero` (movement, collisions, bounds, exact guided-route following, HP) and `SimHeroWork` (stationary auto-gather, deposit, safe-zone recovery) run in `SimWorld.step`; `Player` is input + extrapolated view; `hp`/`gather_elapsed` forward to the sim; `GAME_BLUEPRINT.md`, `DESIGN_DIRECTION.md`, `GAME_DESIGN_DOCUMENT.md` copied from `main` (no merge).
- NOT done: combat (nest fight, raid/patrol, auto-attack, damage, retreat triggers) still runs per physics frame in the world. Moving it to the 0.1 s step quantizes attack cadence and telegraph timing; needs an owner/feel decision (see report).
- Evidence (desktop headless): all 14 pre-existing headless scripts pass (621 checks) and the 63 rendered portrait checks pass; `sim_tests` now 58 checks (hero movement, collision, slide, bounds, structures as colliders, guided route, hero work, ledger conservation, determinism). Not a device measurement; hero feel not compared side by side in a rendered build.
- Migrated tests (same intent): 33 fixture teleports `X.player.global_position = v` → `X.place_hero(v)`; `world.player.velocity = v` → `world.sim.hero.velocity = v`; p6_demo manual-cancel wait 25 → 40 frames (the sim hero now starts walking one step later, so it was still inside the HQ pad at the old timing). No assertion weakened.
- Known limitations: hero position is authoritative at 10 Hz and the view extrapolates by velocity (up to 0.1 s ahead); movement is axis-separated sliding (matches AABB walls, slight corner differences from the old physics engine); hero colliders are the settlement obstacle rects + building rects.

## Template for future entries
- Date / version / author or agent:
- Owner request and scope:
- Actual changes / files:
- Decisions and rationale:
- Evidence (commit, tests, CI, artifacts; or explicitly not run):
- Remaining issues / next step:
