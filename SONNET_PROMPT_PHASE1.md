# Prompt for the implementing agent — Project Outpost, Phase 1: "Your hero, plus a settlement that runs itself"

You are the implementing engineer on **Project Outpost**, an Android-first, portrait, low-poly 3D autonomous strategy/settlement game built in **Godot 4.4.1 (standard, GDScript, GL Compatibility)**.

- Repository: https://github.com/LightningEg/V
- Base branch: `prototype/v0.1` (v0.20 release candidate, P0–P11 done, 684 passing checks)
- Work branch: create `phase1/commander` from the latest `prototype/v0.1` head. Commit there in small steps and push it. Never force-push, never merge into `main` or `prototype/v0.1`, never publish a release.

---

## 0. Owner approval and how it overrides the repo docs

`AGENTS.md` and `logs/07_OPEN_ISSUES_AND_WORKFLOW.md` declare a feature freeze and say "do not introduce new material game systems without approval". **The owner explicitly approves the Phase 1 systems below.** That approval covers only this document's scope. Every other rule in `AGENTS.md` still applies: preserve finite capacities, protected reserves, atomic ledger transactions, physical worker routes, voluntary-only risk, bounded losses, local save recovery, no offline accrual or loss, no monetization, no copied assets, no secrets in source.

**Before writing any code**, read in this order:
1. `AGENTS.md`
2. `logs/README.md`, `logs/00_START_HERE.md`
3. `logs/01_GAME_DESIGN.md`, `logs/02_ECONOMY_BALANCE.md`, `logs/03_ARCHITECTURE.md`
4. `logs/07_OPEN_ISSUES_AND_WORKFLOW.md`, `logs/CHANGELOG.md`
5. The real source: `scripts/world/bootstrap_world.gd` (≈2,000-line integration hub), `scripts/core/slice_inventory.gd`, `scripts/systems/*.gd`, `scripts/actors/recruit.gd`, `tests/run_tests.gd`, `.github/workflows/p0-smoke.yml`.

Historical docs in the repo root can be outdated. Trust the current source and tests.

---

## 1. Vision (why this phase exists)

The target game is **Last Stronghold-style hero gameplay plus deep strategic autonomy**: StarCraft-style thinking × idle-game automation × an Anno-1800-style economy. **The player always controls their own character, moving with the joystick, auto-gathering, hauling, building and fighting, exactly in the spirit of Last Stronghold.** Around that hero, a settlement grows that increasingly runs itself: each activity the hero does (gathering, transporting, operating stations, building, fighting) can be handed to an NPC role. There should be zero mandatory repetitive work, and the game's sole purpose is stress-free fun.
Guiding rule: **increase strategic depth without increasing micromanagement, and never take the hero away.**

A recent audit found that the current build has the right hero feel, but the autonomy and strategy foundation is too thin:
- the opening objective requires resources the player personally carried, and nothing later can be delegated cleanly
- fast-forward is capped at 4×, requires the hero idle at HQ, and stops after 120 s
- construction is instant
- automation is only per-resource buy/sell policies and production targets
- the simulation is coupled to scene nodes and physics inside one god-object (`bootstrap_world.gd`)

Phase 1 fixes the foundation. Later phases (not yours) will add production chains, a larger map, expeditions, factions and pressure systems.

Read `GAME_DESIGN_DOCUMENT.md` (v2.0, complete and authoritative) on the `main` branch (`git fetch origin main && git show FETCH_HEAD:GAME_DESIGN_DOCUMENT.md`) for the long-term direction: population tiers, seasons, the Blight, and the Beacon megaproject as the win condition. **Owner decisions that bind this phase:**
- **No offline simulation.** The sim runs only while the app is open and unpaused; backgrounding pauses it; restore is paused. No offline accrual or loss.
- **All future pressure runs on simulated time,** so fast-forward affects it equally and pausing is never punished.
- **The hero moves freely, and participation is physical.** The hero can go anywhere on the map at any time. Taking part in anything (exploring, trading, fighting, helping) means walking there; never add "Join" buttons or menus that resolve events remotely. Menus are only for management (placement, roles, priorities, goals). In Phase 1: keep v0.20 interactions walk-up (deposit pads, nest engagement by entering it, construction help by standing at the site), and don't restrict hero movement beyond world bounds and colliders.
- **Mirror rule:** every activity the hero can do (gather, transport, operate a station, build, fight) has an NPC role that automates exactly that activity. There is no abstract autopilot. Production and bottlenecks must emerge from the player's staffing and layout. Never hard-code production rates or "correct" allocations; the UI reports facts only (idle %, waiting for input, walking time).
- **No time-gating:** nothing takes a fixed amount of real time. No build, production, research or upgrade timers. All progress comes from short work actions (about 1–5 s of work per unit) performed by units, the hero or NPCs. More hands or a better layout means faster progress.
- **The game's sole purpose is stress-free fun, and it should practically play itself.** When a choice is unclear, pick the option with less micromanagement and less anxiety. Sensible automatic defaults everywhere: a fresh player who taps nothing should see the settlement keep working.

---

## 2. Phase 1 scope — four milestones, in order

Finish each milestone fully (code + tests + CI green + docs) before starting the next. At the end of each milestone, stop and write a short report (see §6). If a milestone is too large for one session, deliver it in sub-steps that each leave the game playable and CI green.

### Milestone A — Simulation core extraction (no gameplay change)

**Goal:** the game state and rules run as plain data on a fixed tick, independent of scene nodes. The 3D scene and UI become views of that state that send commands to it.

Requirements:
1. Create `scripts/sim/` containing a `SimWorld` (or similar) `RefCounted` that owns: the ledger (reuse `slice_inventory.gd`), economy, strategy, settlement, threats, autonomy, worker state (position, state machine, cargo, route, assignment) and enemy state.
2. **Fixed-step tick:** `SimWorld.step(dt_fixed)` with `dt_fixed` a constant (e.g. 0.1 s). It must be deterministic for a given seed and command sequence, and must not read `Node`, `Engine.time_scale`, physics bodies or wall-clock time.
3. Worker movement in the sim uses the existing `AStarGrid2D` routes and kinematic steps on the grid/plane. No `CharacterBody3D` dependency. Collision checks become grid and occupancy checks, keeping the same placement and access guarantees.
4. Views: `recruit.gd`, `walker.gd` and building nodes become thin visuals that interpolate toward sim positions each frame. `bootstrap_world.gd` shrinks to: build the scene, forward input as commands, drive the sim tick from `_physics_process`, and sync the views.
5. One command entry point, e.g. `SimWorld.apply(command: Dictionary) -> Dictionary`, returning `{ok, reason, ...}`. All existing UI command paths (`faction_command`, `strategy_command`, `risk_command`, `autonomy_command`, mobile commands) route through it.
6. Save/load (`session_save.gd`) serializes the sim state. Keep the schema's magic, checksum, backup and temp recovery. Bump `VERSION` and write a migration from v3.
7. **Game clock:** the sim keeps a calendar in simulated time (tick → day → season → year, with lengths in `data/balance.json`), exposed read-only to the UI. Add a `difficulty` field (`relaxed` / `standard` / `challenge`, default `relaxed`) to sim config and saves. No gameplay reads it yet; it's a hook for Phase 3.
8. **Speed:** because the sim is independent, add speeds 1×/2×/4×/8×/16× that run N fixed steps per frame, with a per-frame step budget so a slow phone degrades gracefully. Keep the existing safety rules: accelerated time never auto-starts risk, and active accepted combat forces 1×.
9. **Acceptance:** all 684 existing checks still pass, or are migrated with identical intent. Never weaken an assertion to make it pass, and record every migrated test in the changelog. Add new tests for:
   - determinism: same seed + same commands ⇒ identical state hash after 10,000 steps
   - speed equivalence: 1× vs 16× produce identical state after the same number of sim steps
   - ledger conservation across 100,000 headless steps
   - save → load → continue equals uninterrupted continuation

### Milestone B — Hero gameplay on the new sim, plus the overview map

**Owner decision (final): Last Stronghold-style gameplay. The player always controls their own moving character.** The hero is the permanent core of the game, not a tutorial tool. Autonomy grows around the hero; it never replaces them.

1. **Keep and polish** the v0.20 hero: floating joystick movement, auto-gather when stopped near nodes, backpack, deposit pads, auto-attack (melee and ranged with finite ammo), gear, and emergency retreat. Now running on the Milestone A sim: the hero is a sim unit, and the joystick only sends movement intent. Hero feel (responsiveness, acceleration, facing, gather and deposit feedback) must be at least as good as v0.20. Compare side by side in a rendered build.
2. **The follow-cam on the hero stays the default camera at all times.** Add an **overview map mode**: pinch out (or a button) for a free orthographic overview with pan, zoom and tap-to-select; pinch in, or tap the hero portrait, to snap back to the hero. On Windows: wheel zoom and drag to pan. Unlock it around minute 5 of a fresh game.
3. **Delegation without removing the hero:** the opening objective may require personal gathering (it's the tutorial), but every later objective must be achievable by workers as well as by the hero. Fast-forward and policies work wherever the hero is. If the player stops giving input, the hero auto-gathers near HQ or rests.
4. **Hero perks (small, in `balance.json`):** a work-speed aura for nearby workers, and faster construction while the hero stands at a site. Hand labor should feel good, never mandatory.
5. Tap-selection (in either camera) shows an info card: a worker's state, task, cargo and route, or a building's stock, workers and throughput.
6. **Acceptance:**
   - A rendered/live test proves joystick → hero movement → gather → deposit still works and conserves the ledger.
   - A headless test plays from the end of the opening to the first claim with zero hero input (commands only).
   - A test proves fast-forward works while the hero is away from HQ.
   - A test proves the follow-cam is the default after load and after leaving the overview.

### Milestone C — Job system: mirror roles

1. A `JobBoard` in the sim. Job types: `gather(resource, node|region)`, `transport(from, to, resource, qty)`, `operate(station)`, `build(site)`, `repair(building)`, `guard(post)` (as one instance of a general order model, see the fighter-orders note). A job has a priority, a reservation (worker id), and the resource or capacity it needs.
2. Workers have a **role** that mirrors a hero activity: `gatherer`, `transporter`, `operator`, `builder`, `fighter` or `generalist`. The hero can perform every one of these jobs too (e.g. stand at a station to operate it, carry goods to a site). Workers pick the highest-priority reachable job their role allows, scored by priority and distance. Reservations prevent double-booking. Cargo is never lost when a job is cancelled or reassigned (keep the existing guarantee).
3. Existing production targets and assignments map onto jobs, so current behavior is reproducible as a configuration.
4. Transporting replaces magic transfers: transporters move goods between storage, stations and sites, serving requests by priority, or following simple player-set routes/rules (e.g. "keep X wood at HQ", "wood: Lodge → Sawmill").
4b. **First station:** introduce a general `Station` model (input buffer, output buffer, 1–3 operator spots, short per-cycle work). It produces **only while operated** by an NPC operator or the hero standing at it. Convert the existing v0.20 ammo crafting into the first station (e.g. an ammo bench at the workshop), so the model is proven end to end. Phase 2 adds the sawmill, kiln, smelter and so on on the same model.
4d. **Per-holder storage (owner decision; GDD §5.2):** replace the single shared stock ledger with physical inventories per holder: HQ, depots/warehouses, gathering huts, station input/output buffers (limited, e.g. 6–12), construction sites, hero backpack and NPC carry. Settlement totals become a derived read-only view. Every spend must physically reach its site or station. Keep every conservation, reserve, partial-deposit and no-silent-deletion invariant, with tests migrated (not weakened). Migrate v3 saves by placing the old shared stock into the HQ, overflowing into depots.
4c. **Facts-only stats:** per station, track the % of time working / waiting for input / output full / no operator; per role, the % of time working vs. walking. Show them on the selection card. Never auto-fix.
5. Player controls (portrait-friendly, few taps):
   - a role count per role (+/−), with assignment by tapping a node or building
   - a global priority order of job categories (drag to reorder)
   - an optional per-building priority (low / normal / high)

   No per-worker micromanagement is required, though it stays possible from the selection card.
6. **Acceptance:** tests for no double reservation; a starving job category gets workers when its priority is raised; a station produces nothing without an operator and produces when the hero stands at it; throughput changes when a station is moved farther from its inputs (proving it emerges from layout); conservation holds with N workers and M jobs over long runs; a role change mid-trip preserves cargo.

### Milestone D — Workers build things (no more instant construction)

1. Placing a building creates a **construction site** (a ghost). Materials are *reserved* in the ledger (not consumed) when the site is placed. Haulers physically deliver them to the site, then builders perform `build_work` units (short work actions, defined per building type in `data/balance.json` and validated in `balance_config.gd`). The hero standing at the site performs work too. There is no timer: progress only comes from work actions.
2. Cancelling a site returns everything delivered or reserved. Nothing is destroyed and capacity is respected (match the existing demolition and refund invariants).
3. Sites show progress (materials delivered / required, build %) with clear visuals.
4. Claim expansion can stay instant in this phase.
5. **Acceptance:** tests for reservation/cancel conservation, a site that never completes without delivered materials, completion under fast-forward, and save/load mid-construction.

---

## 3. Explicitly out of scope for Phase 1

Do not implement these. Leave clean extension points instead:
- production chains or new resources
- a larger map
- population needs and tiers
- offline progress
- automatic raids or timers that create danger
- expeditions or scouting
- factions
- the analytics dashboard (beyond the selection info card)
- art overhaul or asset imports
- engine version upgrade
- the Mobile/Vulkan renderer

If you think one of these is needed, write it in the report as a proposal; don't build it.

---

## 4. Engineering rules

- **GDScript style:** typed variables and function signatures; small files (aim for < 400 lines per script); one responsibility per script; no new god-objects. Prefer `RefCounted` data classes for sim state; use `Node`s only for views.
- **Balance numbers** live in `data/balance.json` and are validated in `balance_config.gd`. No magic numbers in logic.
- **Determinism:** seed every RNG from sim state; never iterate a Dictionary where the order affects outcomes unless the keys are sorted.
- **Performance budget:** the sim should handle 60 workers and 40 buildings at 16× on a mid-range phone. Add a headless benchmark test that reports ms per sim step for 60 workers, and keep a step budget so the frame rate degrades gracefully.
- **No new third-party dependencies or plugins.** Keep all assets original. Record provenance for anything new in `logs/04_ASSETS_PROVENANCE.md`.
- **UI:** portrait 540×960 design viewport; touch targets ≥ 48 px; everything scrollable; no new screen that requires more than two taps for a common action.

## 5. Verification (non-negotiable)

1. Install Godot exactly as CI does, if it isn't installed already:
   ```
   curl -fL -o godot.zip https://github.com/godotengine/godot-builds/releases/download/4.4.1-stable/Godot_v4.4.1-stable_linux.x86_64.zip
   unzip -q godot.zip && chmod +x Godot_v4.4.1-stable_linux.x86_64
   ```
2. Run the import step and **every** test script listed in `.github/workflows/p0-smoke.yml`, with the same grep for `SCRIPT ERROR|Parse Error|ERROR:|FAIL:`. Add new test scripts to the workflow as well.
3. Push and confirm the GitHub Actions run on your branch is green. (The workflow currently triggers on `prototype/v0.1` pushes and PRs. Add `phase1/**` to its push branches.)
4. **Never claim a test passed unless you ran it and saw the output.** If you couldn't run something (e.g. no device, no GPU rendering), say so explicitly. Desktop or headless results are not Android device results.
5. Never weaken, skip or delete an assertion to get green. If an old test encoded behavior that Phase 1 intentionally changes (e.g. "personally delivered" objectives, the 4× speed cap), replace it with a test of the new intended behavior and list the change in the changelog.

## 6. Documentation and reporting

After each milestone:
- Update `logs/01_GAME_DESIGN.md`, `logs/02_ECONOMY_BALANCE.md` and `logs/03_ARCHITECTURE.md` to reflect the real current state.
- Add decisions to `logs/05_DECISIONS_HISTORY.md`.
- Append to `logs/CHANGELOG.md`: date, milestone, what changed, test evidence (counts plus the CI run link), migrated tests, known limitations.
- Write a short milestone report in your reply: what was done, the files touched, test results with real numbers, open risks, and **any design question that needs the owner's decision**. Ask such questions plainly instead of guessing on anything that changes the player experience or the safety rules.

## 7. Definition of done for Phase 1

- [ ] The sim runs headless and deterministically; the views only display it.
- [ ] 1×–16× speed works anywhere except during accepted combat.
- [ ] Sim calendar (day/season) and the `difficulty` field exist and are saved; the sim pauses when the app is backgrounded.
- [ ] The Last Stronghold-style hero (joystick, auto-gather, deposit, auto-attack) feels as good as v0.20 on the new sim; the follow-cam is the default and the overview map is one pinch away; after the opening, everything is also achievable by workers.
- [ ] Per-holder physical storage (HQ, warehouses, huts, station buffers, sites, carry) with conservation tests; v3 saves migrate.
- [ ] Job board with mirror roles (gatherer, transporter, operator, builder, fighter) and priorities; physical transport; the first station (ammo bench) runs only while operated; facts-only station and role stats; no timers anywhere.
- [ ] Construction sites built by workers with delivered materials; cancel is lossless.
- [ ] Saves migrate from v3; save/load works mid-job and mid-construction.
- [ ] All CI tests green on `phase1/commander`. No weakened assertions; migrated tests documented.
- [ ] `logs/` updated; the final report lists open questions for Phase 2.

Start by reading the files in §0, then reply with a short plan for Milestone A (the files to create or modify, how the existing tests will be kept passing, and the risks) before making large edits.
