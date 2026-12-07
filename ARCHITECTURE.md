# Technical architecture — Demo v0.10 (P0–P6)
Godot 4.4.1 stable (standard), GDScript, compatibility renderer; Android-first, Windows secondary. Linux headless CI is a smoke environment, not a Windows/mobile certification. No third-party code or runtime dependencies.

## Layers
- data/: versioned, human-editable balance JSON. Core loader validates parse and required bootstrap fields. Future validators own all economy and combat tuning constraints.
- scripts/core/: configuration, pure domain rules and transaction types; no presentation dependencies. In P0 only config loader.
- scripts/world/: generated world, placement adapters, spatial queries. P0 bootstrap creates static colliders and visual markers from configuration.
- scripts/actors/: input/movement, later worker and enemy presentation. P0 CharacterBody3D controller.
- scripts/systems/: future tick/ledger/workforce/combat/trade/construction/save services. No fake implementations in P0.
- scripts/ui/: future HUD, inspection, commands and feedback. P0 label constructed in main scene script.
- scenes/: entry scene. World builds itself in _ready; no external imported meshes.
- tests/: headless deterministic smoke runner with nonzero exit on failures.
- assets/: future licensed source/wrapper folders; see manifest.

## Runtime boundary (future)
Simulation owns canonical state and stable IDs; UI emits typed intent and receives immutable snapshots/events. Actors request commands, never modify ledger directly. Use a single fixed-step simulation clock, explicit pause and integer tick IDs; render interpolation independent. Fast-forward executes the same steps, stops on objective/blocked/safety/decision/step budget. Seed separate RNG streams for opportunities and combat; persist seed/counters, no global random dependence in domain tests. A command is validated and applied atomically; event IDs make encounter resolution/rewards idempotent. Avoid real-time DateTime for progression.

Suggested state: PlayerState (HP, cargo, equipment, position), Ledger (stocks, cap, reserves), RecruitState (role, cargo, status), BuildingState (ID, footprint, level, HP), TerritoryState (owned section IDs, occupied cells), EncounterState (risk/consent/lock/loss totals), MarketState (finite offers), ObjectiveState, SaveEnvelope (schemaVersion, payload). These are specs, not existing classes.

World uses meters, X/Z ground plane, Y up. Proposed 2m grid, sections aligned to integer cell coordinates; world->cell floor relative to explicit origin, cell->world center. Geometry/colliders derived from state; pathing and placement validation must precede resource debit. Static colliders for P0; pathing/navmesh strategy validated in P2/P3; never rely on render nodes as canonical state.

## P0 scene tree
Main (Node3D, bootstrap_world.gd)
  Sun, WorldEnvironment, Ground and perimeter colliders
  HQ and obstacles (StaticBody3D with primitive meshes)
  Resources, EnemyZone, territory markers (visual only)
  Player (CharacterBody3D, capsule collider, placeholder mesh)
  Camera3D (orthographic follow)
  HUD (CanvasLayer / Label)
The scene is loaded by project.godot. Config failure emits error, sets failed status and does not create partial gameplay. Test runner asserts boot, markers, geometry and movement math; future tests cover domain invariants and end-to-end simulation. All runtime scripts are kept small and named explicitly.

## P1 delivered modules
- scripts/core/slice_rules.gd: deterministic planar distance, unique nearest targets, directional attack arc.
- scripts/core/slice_inventory.gd: private physical cargo/HQ stocks, bounded gather and conserving partial deposit, transfer counters, copied snapshots; temporary until P2 full ledger.
- scripts/actors/bootstrap_player.gd: normalized input and facing, collision movement, reset primitive controlled by session.
- scripts/actors/walker.gd: one AI archetype, chase/windup/recovery/death, bounded arena movement and strike requests; session owns consent and damage.
- scripts/world/bootstrap_world.gd: session composition, explicit encounter/retreat, gathering cadence, visuals, health and HUD snapshots. Future P2+ moves these systems behind the domain command boundary.
- scripts/ui/slice_hud.gd: presentation only; reads snapshots and objective counters.
- tests/run_tests.gd: P0 bootstrap + P1 pure rules and scene integration checks. No state persistence or worker/economy service until later.

## P2 implementation boundaries
slice_inventory.gd now owns canonical shared physical stock, gold, player cargo and cache. transact validates cost/reward/reserve/capacity atomically. faction_economy.gd manages finite offer counters, recruitment, assignments and one contract; recruit.gd owns physical cargo and movement FSM, transfers only accepted units into ledger. Fixed safe corridors are P2 pathing, not general navigation; P3 must replace or validate paths as layout changes. faction_panel.gd renders HQ controls and sends typed commands to world, which checks safe access. Workers are stepped by world physics, so pause is shared. No parallel stock stores.

P3 strategy.gd controls immutable purchase flags, equipment and ammunition; settlement.gd owns section ownership, footprint occupancy, shared stock debits and AStarGrid2D navigation with collider margin. Worker replan on revision, no cargo deletion. World materializes validated buildings and routes; strategy_panel.gd offers mobile gear and build tabs. Placement preview and execution share validation; UI cannot directly mutate ledger. Guard coverage is spatial preview only until P4. Persistent serialization reserved for P5.

P3.1: settlement owns both normal/player and worker-safe A* grids, demolition preview+commit and dropoff validity. Recruit states include going_home and revision-aware replan; cargo may deposit only at a current dropoff. Building visuals and colliders grouped under one node per footprint and rebuilt on demolition. Strategy owns bounded HQ ammo locker. UI gating is advisory; world and transaction model remain authoritative.

P3.2: session_save.gd captures data-only typed snapshots, magic/version/SHA256 envelope, validates bounded quantities and staged settlement topology, writes temp and rotates valid backup before rename; world restores models and visuals, positions and cargo, routes replan on resume. Economy holds targets, post reservations and market stage; settlement holds region metadata, additional goals, clearance/segment validation and building limits. Worker actual guard readiness derives from assignment and arrival, not empty buildings. UI safe_area.gd maps mobile full-screen insets into logical viewport. Workflow includes live progression/save and actual desktop-rendered portrait smoke. No cloud persistence. P4 extends schema 2 with validated risk state and loss checkpoints.

P4/P5: threats.gd owns deterministic sites, accepted finite waves, capped settlement loss and recovery; risk_panel.gd previews and controls acceptance/recovery. autonomy.gd is a RefCounted policy and bounded-run model; all transactions delegate to economy.trade and threats.repair. World gates policy execution and repeats the same worker delta 1/2/4 times; no global Engine.time_scale, no accelerated player physics or enemies. autonomy_panel.gd and HUD expose policy settings, diagnostics, speed, objective and stop reason. session_save.gd schema 3 stages policies with strict finite/range/type validation, migrates v1/v2 with defaults off; live run resets. Tests/p5_tests.gd covers quotas, reserve/headroom, budget, cadence, equivalence, stops, safety, migration and guard withdrawal. Existing safe-area portrait suite covers Auto panel.

P6: scripts/view/field_art.gd creates non-colliding low-poly presentation, shares immutable box meshes and decorative materials, batches terrain flecks and animates actor visual rigs without altering physical state. field_map.gd draws actual session topology; field_guide.gd pauses the world, presents objective progress and emits explicit route commands. World uses existing A* clearance, safe worker grid, physical guided motion and a stalled-walk cancel condition. Mobile action buttons consume actual screen touch IDs independently from thumbstick and suppress mouse-emulated duplicate events over gameplay controls. Shared theme and dynamic tab/panel positions derive from rendered HUD height. Schema 3 unchanged; routes and guide state are transient, restores paused at 1×. P6 demo test uses live fixed-fps physics rather than position/stock injection. Visual smoke renders Xvfb Compatibility and tests control bounds/readable objective height; not Android performance.

v0.11: field_feedback.gd uses ten reusable presentation-only Label3D nodes; route markers use six existing-style disks; mini_navigation.gd is read-only and mouse-transparent. Field guide reads ledger without mutation. Terrain patches use a deterministic local RNG and MultiMesh; no new collider or risk seed interaction. Independent audio voices have per-type throttling; mute stops all. Save schema 3 unchanged. CI adds polish_tests.gd and expanded rendered portrait checks; no mobile performance claim.

## v0.20 runtime refinement
Static decoration batching and simplified geometry reduce sampled rendering workload. Equivalent blocked-cell calculation and bounded topology-invalidated route cache preserve navigation rules. Graphics profiles persist independently of simulation state. Ledger guards reject out-of-range rewards/cargo and non-finite losses. Save schema retained; validated temporary and backup recovery adds protection against interrupted writes. Equipment and role visuals are presentation only. Build excludes development-only files and supplies checksum and install notes.
