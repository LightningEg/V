# Technical architecture and source map
## Environment
Godot 4.4.1 stable standard (not .NET), GDScript, GL Compatibility; no external runtime dependency. `project.godot` sets main scene, viewport, theme, Android portrait. `scenes/main.tscn` instantiates `scripts/world/bootstrap_world.gd` (the integration hub). `data/balance.json` is validated by `scripts/core/balance_config.gd`. `export_presets.cfg` contains Android ARM64 debug and Windows x64 export settings. CI is `.github/workflows/p0-smoke.yml`.

## Where to modify
| File (relative to repository) | Authority / responsibility |
|---|---|
| scripts/core/balance_config.gd | parse/validate config |
| scripts/core/slice_inventory.gd | canonical physical stocks, cargo, cache, treasury, reserves, deposits and atomic transactions |
| scripts/core/slice_rules.gd | planar geometric/combat/gathering helpers |
| scripts/core/world_layout.gd | shared world constants, arena boundaries |
| scripts/core/session_save.gd | versioned capture, decode/stage, checksum, backup/temp recovery |
| scripts/systems/faction_economy.gd | population/status, targets, roles/posts, market quotas, contracts, recruitment and direct recovery payment |
| scripts/systems/strategy.gd | upgrade flags, bag/equipment profiles, ammo crafting/reload/locker, damage/interval modifiers |
| scripts/systems/settlement.gd | owned cells, placement validation, occupancy, construction/debit, demolition/refund, regional goals, A* navigation and cache |
| scripts/systems/threats.gd | seeded sites, raids, accepted exposure, risk serials, losses, treatment/repair/recovery state, rewards |
| scripts/systems/autonomy.gd | policy rules, spend budget, keep/headroom, bounded objective/stop logic; delegates to ordinary transactions |
| scripts/actors/bootstrap_player.gd | CharacterBody3D movement, touch/keyboard intent, facing, visual equipment |
| scripts/actors/recruit.gd | physical worker states, routes, work, cargo/dropoff, guard readiness, status visuals |
| scripts/actors/walker.gd | nest enemy states, approach/attack/return, health and visuals |
| scripts/world/bootstrap_world.gd | world construction, physics tick, all UI command gates, entity lifecycle, save/restore, risk integration, guide routes |
| scripts/view/field_art.gd | original procedural models, animation and static batching |
| scripts/view/field_feedback.gd | bounded floating feedback |
| scripts/view/display_profile.gd | presentation-only profiles, separate preference file |
| scripts/ui/slice_hud.gd | status, tabs, controls, pause/cache |
| scripts/ui/faction_panel.gd | worker assignments, targets, market |
| scripts/ui/strategy_panel.gd | loadout, build, map/grid, claim preview |
| scripts/ui/risk_panel.gd | accepted challenge preview, loss and recovery controls |
| scripts/ui/autonomy_panel.gd | policies, speed/objectives |
| scripts/ui/field_guide.gd / field_map.gd / mini_navigation.gd | read-only map, onboarding and explicit safe route commands |
| scripts/ui/mobile_controls.gd / thumb_joystick.gd | per-finger touch ownership, movement and attack |
| scripts/ui/safe_area.gd / slice_sound.gd | safe area and generated audio |

## Flow
UI emits intent → world command (`faction_command`, `strategy_command`, `risk_command`, `autonomy_command`, `_mobile_command`) validates safe context/consent → subsystem validates amounts/geometry → ledger mutation → world materializes models/updates HUD, sound, saves. Never implement separate spendable stocks in UI or visual nodes. Where code currently couples world and model, preserve the authoritative entry point; do not claim a full ECS/pure-domain architecture exists.

`_physics_process(delta)` coordinates player movement, gathering/deposit, enemy/worker/risk updates. At safe HQ repeat identical worker steps for 2×/4×; never change global time scale. Presentation updates/camera are separate. Worker path uses separate arena-excluding AStarGrid2D, orthogonal paths and checked start/end clearance; player path may exit arena. Placement preview and commit share validation; cache keys are bounded and tied to topology; changes invalidate routes. Geometry is 24×24 build cells at 2m, 48×48 nav cells at 1m. Preserve actor access and actual depot destinations, including after save/restore.

## State and persistence
`session_save.gd` schema VERSION=3, magic OUTPOST1, max 1 MiB, `user://outpost-session.dat`. SHA-256 checksummed data-only variant; no arbitrary object decoding. Capture includes ledger quantities, player/gear/ammo, owned regions and building records, population/roles/cargo/positions, finite market, enemies/seeded opportunities, active risk/loss serials, policies/counters. Validate into staged models before replacing active scene; atomic temp writes, preserve previous valid backup; prefer valid committed primary/backup over validated orphan temp. Preserve recovered staged data before replacing. v1/v2 migration, default policies off for legacy. Restore paused at 1×; rebuild visual nodes and recalculate worker routes; no offline accrual or resumed fast-forward. Risk resolution must be persisted and idempotent. Explicit confirmed restart deletes primary/backup/temp. Separate `user://outpost-display.cfg` stores rendering profile, not gameplay state. Headless tests avoid actual user autosave; graphical source preview can use `-- --no-autosave`.

## Performance
Original procedural meshes/materials, batched static decoration, MultiMesh ground, route caching, no imported giant asset packs. Battery: 30 FPS cap, shadows off, half terrain instances. Balanced: 30 FPS, shorter shadows. Detail: 60 FPS, longer shadows. All profiles are presentation only. Batching must not remove gameplay colliders, position semantics or interaction. Desktop render statistics are not Android FPS/heat metrics.
