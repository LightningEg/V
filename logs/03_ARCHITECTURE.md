## Sandbox implementation • 2026-12-19

- SliceHUD maintains a reusable inventory button per encountered good and fits the scroll area around the fixed controls. SelectionCard constrains long content to the space supplied by WorldScreens. BootstrapWorld clears scroll position on a selection change, previews the nearest harvest using bag space and reports local storage and machine shortages. These views use existing simulation data and commands.

- SliceInventory caches stock per good and free slots between writes. Route all stock mutations through _change_holder_stock or _replace_holder_stock and invalidate free slots on every capacity change. SimFields.nearest_by_kind computes gathering distances for one decision, with no cached field state across workers.
- SimJobBoard.plan_room computes the queued shortfall against surplus once per good. gather_room accounts for incoming raw loads. order_needs expands configured recipes against shared stock, machine buffers and active hauls. SimCommands edits targets and SessionSave validates optional jobs.orders in schema 34. SimTrader.preview reads live valley quotes. Trip accounting accumulates only this Trader’s transactions. SimNeighbors resets reporting when stops change.

- HeroWork owns manual gathering, nearest work selection and reserved cargo transfers. Use free_cargo for discretionary handoffs and sales. Return supplies uses a targeted holder transfer without delivery credit. Save schema 34 records fetch amounts and strategy traits. Validate both before restoring bag contents.
- SliceHUD opens the Inventory page. BootstrapWorld confirms destruction and routes it through the existing cache discard command. SimCommands caps backpack deletion at free cargo. The ledger protects town stock. Settlement.plan_status derives shortages for visible plan rows.
- Strategy owns training costs, capacity and speed modifiers. SimStation adds hero work bonuses after the physical operator cap. SimWorld selects one target for personal site and station work. SimGrowth shares bed allocation with dawn migration while handling the paid hire separately.
- SimNeighbors computes actual market totals and friendship-adjusted blueprint prices. NeighborPanel displays quotes. The station card uses the jobs recipe command. Settlement distinguishes direct claim eligibility from automated saving preferences.
- The field display checks distance before looking up live node state. Ground materials share a shader within the scene and winter uniforms update on transitions. See tests/play_flow_tests.gd, stage2_trade_tests.gd and stage3_C_tests.gd for integration evidence.

# Technical architecture and source map
## Environment
Godot 4.4.1 stable standard (not .NET), GDScript, GL Compatibility; no external runtime dependency. `project.godot` sets main scene, viewport, theme, Android portrait. `scenes/main.tscn` instantiates `scripts/world/bootstrap_world.gd` (the integration hub). `data/balance.json` is validated by `scripts/core/balance_config.gd`. `export_presets.cfg` contains Android ARM64 debug and Windows x64 export settings. CI is `.github/workflows/p0-smoke.yml`.

## Where to modify
| File (relative to repository) | Authority / responsibility |
|---|---|
| scripts/core/balance_config.gd | parse/validate config |
| scripts/core/slice_inventory.gd | canonical physical stocks **per holder** (HQ + depots; totals are derived views), cargo, cache, treasury, reserves, deposits and atomic transactions |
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

## Simulation core (Phase 1, Milestone A)
`scripts/sim/` holds the headless simulation. It never touches `Node`, `Engine.time_scale`, physics bodies or wall-clock time.
| File | Responsibility |
|---|---|
| scripts/sim/sim_world.gd | `SimWorld` (`RefCounted`): owns ledger, faction, strategy, settlement, risk, autonomy, workers, enemies, clock, difficulty. `step()` is one fixed 0.1 s step (clock → workers → policies/objective). `advance(delta, speed, max_steps)` converts frame time to whole steps with an integer-microsecond accumulator and a per-frame step budget (`clock.max_steps_per_frame`). `apply(command)` is the single command entry. `state_digest()` hashes sim state for determinism tests. |
| scripts/sim/sim_commands.gd | model-level handlers for `faction`, `strategy`, `autonomy`, `risk`, `cache` commands; returns `{ok, reason, events}`; events (`worker_admitted`, `building_placed`, `section_claimed`, `buildings_changed`, …) tell views what to materialize |
| scripts/sim/sim_worker.gd | worker state machine, route, cargo, assignment (kinematic along `AStarGrid2D` routes) |
| scripts/sim/sim_enemy.gd | nest enemy combat state; hero position is a plain input |
| scripts/sim/sim_hero.gd | the hero as a sim unit: planar kinematic movement from a direction intent, axis-separated circle-vs-AABB collision against `settlement.obstacles` + building rects, world-bound clamp, exact guided-route following, HP |
| scripts/sim/sim_hero_work.gd | hero auto-gather (stationary cadence), deposit, safe-zone recovery on the sim tick; returns `hero_gathered` / `hero_deposited` events |
| scripts/sim/sim_clock.gd | calendar: tick → day → season → year (lengths from `data/balance.json` `clock`) |
`recruit.gd` and `walker.gd` are thin views: fields forward to their sim object, the node sits at the authoritative position and the figure interpolates toward it in `_process`. Fixture code that teleports an enemy uses `walker.place(v)`. `bootstrap_world.gd` keeps its public fields (`inventory`, `faction`, …) as forwarders to `sim`; UI command entry points (`faction_command`, `strategy_command`, `risk_command`, `autonomy_command`, cache commands) apply view-level gates (hero position, UI state, consent dialogs) then call `sim.apply`. `risk` track/raid/retry_save and the practice reward remain world-level because they need the hero or scene state. `bootstrap_player.gd` is the input device and view of `sim.hero`: it reads joystick/keys into `hero.direction` (intent only), and `sync_view()` places the node at the sim position extrapolated by the partial step (so 10 Hz sim steps look smooth). Fixtures teleport with `world.place_hero(v)`. **Nest combat** runs in `sim_hero_combat.gd` on the sim tick (timed wind-up/impact/recovery, sticky targeting, dash, enemy strikes); the world applies events (`hero_impact`, `hero_hurt`, `hero_retreat`, `arena_cleared`). **Still frame-driven in the world:** raid/patrol combat (`_tick_risk`, `_risk_attack`) and encounter begin/end orchestration.

## Jobs and stations (Phase 1 C)
`sim_station.gd` (generic production station built from content: recipe, per-good input caps, level-based spots/buffers, min operator tier, fact counters; the well and fishery are source recipes with no input; `for_building` creates it for any station building), `sim_paths.gd` (desire paths, paving tiers, A* weights), `sim_daynight.gd` (night rest rule, lamps, season modifiers), `sim_housing.gd` (beds, household supplies, tiers, wanderers, identity), `sim_job_board.gd` (requests, priorities, reservations derived from `worker.job`), `sim_job_runner.gd` (transporter/operator loops driven from `SimWorld.tick_workers`; the gatherer machine in `sim_worker.gd` handles everything else, including generalists via `task`). `SimWorld.stations`/`job_board`/`role_facts()`; commands `jobs/order|keep|building_priority`. Stations are created by `sync_stations()` for every workshop; hero serving is `SimHeroWork.serve_stations`.

## Construction (Phase 1 D)
`settlement.sites` holds site layout (cells, rect, access); `sim_site.gd` holds progress (delivered, work units, facts); `Ledger` keeps reservations. `SimWorld.place_site / tick_sites / finish_site / cancel_site / builders_at`; transporters serve `build` requests via the job board (`take_reserved` pickups), builders run in `sim_job_runner.gd`, the hero serves sites in `SimHeroWork.serve_stations`. Views: `site_root` ghosts in `bootstrap_world.gd`.

## Models and camera (Phase 1 B)
`scripts/view/actor_model.gd` loads `assets/models/characters/presets/*.glb` at runtime (importer "keep", `GLTFDocument`), maps `palette`/`shadow`/`palette_emissive` to the shared `.tres` materials and plays clips by name; `recruit.gd`, `walker.gd`, `bootstrap_player.gd` choose clips from sim state and fall back to `field_art.gd` figures if a model cannot load. `scripts/ui/overview_camera.gd` holds overview state (follow-cam is the default); `bootstrap_world.gd` applies it in `_update_camera`, routes wheel/pinch/tap input and owns the selection card.

## Flow
UI emits intent → world command (`faction_command`, `strategy_command`, `risk_command`, `autonomy_command`, `_mobile_command`) validates safe context/consent → subsystem validates amounts/geometry → ledger mutation → world materializes models/updates HUD, sound, saves. Never implement separate spendable stocks in UI or visual nodes. Where code currently couples world and model, preserve the authoritative entry point; do not claim a full ECS/pure-domain architecture exists.

`_physics_process(delta)` coordinates player movement, gathering/deposit, enemy/worker/risk updates. At safe HQ repeat identical worker steps for 2×/4×; never change global time scale. Presentation updates/camera are separate. Worker path uses separate arena-excluding AStarGrid2D, orthogonal paths and checked start/end clearance; player path may exit arena. Placement preview and commit share validation; cache keys are bounded and tied to topology; changes invalidate routes. Geometry is 24×24 build cells at 2m, 48×48 nav cells at 1m. Preserve actor access and actual depot destinations, including after save/restore.

## State and persistence
`session_save.gd` schema VERSION=12 (v1–v11 migrate; v12 adds routes, gather/keep rules, desire paths and paving, gear store, hero pack, station recipe; v11 adds lamp state and the sleeping flag; v10 adds housing state and worker identity/earned tier/house/actions; v9 adds building levels, upgrade sites, holder filters, worker tier, blueprints, construction-consumed counters and turns old workshops into ammo benches; v8 drops gold, market offers, contract and pads the ten goods; v7 adds construction sites and ledger reservations; v6 adds stations, worker task/job/time facts, job order, building priority; v4 added `sim.ticks`, `sim.difficulty`, per-worker `route`, `route_fresh`, `produced`; v5 adds per-holder `ledger.holders`), magic OUTPOST1, max 1 MiB, `user://outpost-session.dat`. SHA-256 checksummed data-only variant; no arbitrary object decoding. Capture includes ledger quantities, player/gear/ammo, owned regions and building records, population/roles/cargo/positions, enemies/seeded opportunities, active risk/loss serials, policies/counters. Validate into staged models before replacing active scene; atomic temp writes, preserve previous valid backup; prefer valid committed primary/backup over validated orphan temp. Preserve recovered staged data before replacing. v1/v2 migration, default policies off for legacy. Restore paused at 1×; rebuild visual nodes and recalculate worker routes; no offline accrual or resumed fast-forward. Risk resolution must be persisted and idempotent. Explicit confirmed restart deletes primary/backup/temp. Separate `user://outpost-display.cfg` stores rendering profile, not gameplay state. Headless tests avoid actual user autosave; graphical source preview can use `-- --no-autosave`.

## Performance
Original procedural meshes/materials, batched static decoration, MultiMesh ground, route caching, no imported giant asset packs. Battery: 30 FPS cap, shadows off, half terrain instances. Balanced: up to 60 FPS with `frame_pacer.gd` (fewer 3D pixels when that helps, else an even 30), shorter shadows. Detail: 60 FPS, longer shadows. All profiles are presentation only. Batching must not remove gameplay colliders, position semantics or interaction. Desktop render statistics are not Android FPS/heat metrics.


## Phase 3 additions (2026-12-08)
| File | Responsibility |
|---|---|
| scripts/sim/sim_fields.gd | Resource nodes (rewritten): seeded generation (`generate`), per-node units, worker claims (`claim`/`release`/`claimed_by`), `take_node`, compatibility `take(kind, point, want)` within reach, day tick (cut trees removed and re-sprouted in `REGIONS_OF["wood"]` via `replant`, bush refill, clearing, random scrap in the scrap regions), `node_cells` blocking in `settlement`, facts rows per kind, save `{nodes:[[id,kind,x,z,units,max,regrow]], spawned, replant, planted}` (last two optional); old WO-06 amount dictionaries are accepted and keep the fresh map. `sim.resource_nodes` mirrors the node list for the hero. |
| scripts/sim/sim_worker.gd | `TASK_ROLES` (generalist, gatherer, maker) choose a task by need; `gather_node`; gatherers roam from node to node (`gather.nodes.roam`, default 9 m). |
| scripts/sim/sim_job_board.gd | `gatherer_choice`, `maker_choice`. |
| scripts/sim/sim_hero_work.gd | hero gathers only from live nodes, one unit per hit node; `station_shortfall`, `fetch_for_stations`; deposit keeps `sim.hero_fetch`. |
| scripts/sim/sim_housing.gd | `hq_capacity(cfg, tier)`, `apply_hq_storage()`. |
| scripts/view/resource_field_view.gd | Draws all nodes with eight MultiMeshes (trunk, two crowns, stump, scrap plate, pipe, bush, berries); redraws on `fields.revision`. |
| scripts/ui/build_mode.gd | Build-mode state and bottom bar; the world (`begin_build_mode`, `move_build_ghost`, `rotate_build_ghost`, `confirm_build_mode`, `cancel_build_mode`, `build_tap_world`, `_refresh_build_grid`) owns the ghost and the grid MultiMesh and routes taps/drags in `_unhandled_input`. |
| scripts/ui/faction_panel.gd | Four job rows, `group_of`, `job_name`, Balance / Unassigned → Auto; world commands `role_delta`, `auto_split` (`job_split_plan`), `all_auto`. |
| tests/phase3_tests.gd | Phase 3 regression suite (in `run_gate.sh`). |
| scripts/core/production_map.gd | Phase 0: pure functions over content: `goods`, `makers(good)`, `users(good)`, `chain_steps(good)` (raw first), `recipe_text`, and `station_reason(sim, station)` (one plain line per station state; reads, never writes). |
| scripts/sim/sim_flow.gd | Phase 0: `SimWorld.flow`, samples `facts.totals_made/used` every 300 ticks (window 6); `per_minute(good, sim)`, `rates(sim)`, `ready()`. Derived only: not saved, not in the digest. |
| scripts/ui/chains_panel.gd | Phase 0 Chains tab (`hud.management_tab == "chains"`): good buttons with rates, `detail_text` (Made by / Used for / Full chain), station rows with `station_reason`; `focus` signal jumps the camera. Station card flow: `bootstrap_world.station_flow_line`. |
| tests/phase0_tests.gd | Phase 0 suite (in `run_gate.sh` and CI). |
| scripts/core/valley.gd | Phase A valley constants: sections −1..4 (16 m), world −40..56, cells −8..39, nav −16..79, `OUTER` names/types, `MIX`, helpers (`section_at`, `section_rect`, `section_center`, `inside`, `is_home`). The town keeps its old coordinates. |
| tests/phaseA_tests.gd | Phase A suite (in `run_gate.sh` and CI). |
| scripts/sim/sim_neighbors.gd | Phase B: `SimWorld.neighbors` — three permanent settlements (`choose_sections`, `footprint`, `post`, `block_ground`), coins, per-unit prices (`buy_price_at`/`sell_price_at`), `buy`/`sell`/`buy_blueprint` (hero at the post, backpack only, atomic), `on_day`, `on_revealed`, save `snapshot`/`valid_data`/`restore`. Command `{"cmd":"neighbor","action":"buy|sell|blueprint",...}`. Data `data/neighbors.json`. |
| scripts/ui/neighbor_panel.gd | Phase B trading sheet shown at a settlement's post; `bootstrap_world.neighbor_trade`, villages `_build_neighbor_views`. |
| tests/phaseB_tests.gd | Phase B suite (in `run_gate.sh` and CI). |
| Phase C trade routes | `data/buildings.json` `trading_post` (role `market`, level `routes`); `sim_neighbors.gd` `trade_slots`/`route_problem`/`worker_sell`/`worker_buy`/`affordable`/`room_for`; `sim_job_board.gd` `trade_job`/`trade_buy_job`/`trade_status`, endpoint type `village`; `sim_job_runner.gd` buys on pickup and sells on delivery at a village; command `{"cmd":"jobs","action":"trade_route","id","village","sell","sell_above","buy","buy_below"}` (stored in the worker's `route_def`, saved and validated by `session_save.valid_trade_route`). |
| scripts/ui/routes_panel.gd | Phase C "Trade" management tab (`bootstrap_world.routes_panel`, `_routes_command`). |
| tests/phaseC_tests.gd | Phase C suite (in `run_gate.sh` and CI). |
| scripts/sim/sim_trade_post.gd | V2: `SimWorld.trade_post` — Market lists (`rule_of`/`set_rule`, price words), coin floor (`budget`; `neighbors.spendable` honours it for Traders and visitors), route risk beyond the valley (`base_risk`/`risk`/`route_risk`/`away_seconds`, seeded `roll_loss`, `record_loss`), escorts per route (`set_escorts`, fighters' task `route:<id>`), walking visitors (`on_day` spawns, `step` walks, `visit` trades atomically). Data `data/trade.json`. Command `{"cmd":"market","action":"rule|floor|escort|blueprint",...}`. |
| scripts/sim/sim_frontier.gd | V2: seeded frontier around the valley (rings, section types, villages, nests, finds), scouting, holdings (`claim_holding`; yield waits on the land in `holdings[s]`, route stop id `h_x_y`, `holding_take`). Data `data/frontier.json`. Command `{"cmd":"frontier","action":"claim",...}`. |
| scripts/sim/sim_army.gd, sim_expeditions.gd | V2: fighters from Barracks (types and armour in `data/army.json`), seeded fight prediction and resolution, Armoury repair; expeditions scout, fight, collect finds (carried home) and open frontier villages. Commands `army`, `expedition`. |
| scripts/sim/sim_autostaff.gd | V2: automatic jobs (balance at dawn and after changes); a manual job change turns it off. Command `{"cmd":"jobs","action":"auto"}`. |
| scripts/ui/v2_sheet.gd, market_panel.gd, army_panel.gd, explore_panel.gd | V2 sheets hosted in the management sheet (keys `market`, `army`, `explore`), opened from ≡ → More. `bootstrap_world._v2_command` applies their commands. |
| tests/v2_tests.gd, tests/v2_ui_tests.gd | V2 suites (in `run_gate.sh` and CI). |
| scripts/sim/sim_nests.gd | Phase D: `SimWorld.nests` — seeded valley nests (`choose_sections`, `place`), enemies reuse `sim_enemy.gd` with `bounds`, `step` (engage/chase/strike only exposed targets), `_hit` (hero hp to stop-loss, worker wounds → lost load + injury), guard strikes, `on_day`, `danger_at`/`route_danger`, save `snapshot`/`valid_data`/`restore`; blocks claims via `settlement.nest_sections`. Data `data/nests.json`. `sim_hero_combat.gd` fights engaged nest enemies (`foes`, auto-strike in the valley). |
| scripts/sim/sim_groups.gd | Phase D: `SimWorld.groups` — uncapped guard groups (`add_group`, `remove_group`, `set_member`, `set_order`), orders guard/follow/patrol/escort, `drives` + `step` walk group Guards (called from `tick_workers`). Commands `jobs/group`, `group_add`, `group_remove`, `group_order`. |
| scripts/ui/groups_panel.gd | Phase D "Guards" tab; `bootstrap_world._groups_command`, nest views `_build_nest_views`/`_refresh_nest_views`. |
| tests/phaseD_tests.gd | Phase D suite (in `run_gate.sh` and CI). |

## Valley integrity audit · 2026-12-08

- The trading runner checks position at both ends of village jobs. At exchange it checks the Hauler's current village, rule, role, discovery and Trading post. Pickup rechecks the current stock line. Empty paths cannot complete an exchange. Transport reservations come from live jobs, so clearing an interrupted job releases the booking.
- Navigation accepts all valid indices in the valley grid. A failed nearest-point search returns the grid's exclusive end. Guards retain a path to a stable target until the target moves, the layout revision changes or an empty route needs a retry.
- The digest now distinguishes worker jobs, nest engagement, infected movement and attack state, worker wounds and Guard attack cooldowns. Nest saves still retain health and clearance between sessions. Engagement, positions inside a fight, wounds and strike timers reset on load. The digest is a replay diagnostic, and equality of active-fight state across save/load is outside this change.
- Group ids are positive integers. Ordinary group creation and validation use the same domain. The existing maximum save-file size still applies. Invalid target syntax fails decode. A well-formed escort whose Hauler has since changed roles falls back to guarding on restore.

### M3-06 planned builds

The Build sheet reads the sim’s ordered Plans snapshot and sends cancel and reorder commands. The settlement holds each footprint without affecting worker navigation or touching the ledger. On a live tick with a healthy Maker, the head can start after a fresh placement check and a full ledger reservation. The normal construction site handles material delivery and work. Save schema 20 stores the ordered building kind, anchor and rotation. Earlier saves migrate to an empty queue.

### M4-02 village opening

The sim records a first visit when the hero reaches a revealed village’s stall. Trade routes only use open villages. Schema 21 stores the open village IDs. Older saves identify blueprint sellers by ID and record only a total for other trades. When that total includes goods trades, the migration keeps all previously revealed villages open so existing trade partners stay available. Friendship and requests are scheduled for later M4 cards.

### Hero movement and building interaction

Starter construction uses the normal placement and material checks through Build, including when the opening checklist is incomplete. The checklist also tracks readiness to claim land. Warehouses use the same footprint checks as other buildings and each registers an independent inventory holder. Funded normal placement queues a plan when the active site limit is reached, so construction remains within the save format's site bound.

The hero and NPCs use separate navigation grids. Manual hero movement and guided hero paths share the same obstacle geometry. The HQ building, constructed buildings and construction sites are passable to the hero. NPC routes and job checks use access points and preserve building clearance. The hero uses the footprint perimeter and entrance reach. Warehouse actions use the specific holder in reach, and stopping near a machine works its recipe and moves inputs and outputs through the hero's backpack. Overlapping machine areas select one station. The follow camera starts at 14.5 m.

## Storage routes and plain-language UI (2026-12-22, save schema 35)
- `data/buildings.json`: every building needs an `about` sentence (validated, 100 characters at most).
- *(Superseded 2026-12-26, see the end of this file: `sim_carts.gd` is gone and Drop points hold nothing.)* `sim_carts.gd` owns one cart per Drop point. Goods on a cart leave the ledger through `move_out`/`settle_move`, like a Hauler's load. `sim_job_board` counts carts as in transit. Saved as top-level `carts`; schema 34 saves migrate to an empty list.
- `sim_hubs.gd`: hubs are HQ, Depots and Warehouses. A Drop point is no hub, but people put goods down there and Haulers fetch from it when it is the nearest store. `settlement.has_store()` replaces checks for a Depot.
- `building_info.gd` (pure) turns content into words for the Build cards, the placing bar, building cards and the tapped-good card. `town_needs.gd` lists what is stuck, from WhyChain, the ledger, sites, plans, houses and the forecast; waiting rows show after 12 s. Neither changes the sim.
- `cart_view.gd` draws the carts. The HUD's good counts include cart loads; the storage meter does not.

### Automation and speed (2026-12-22)
- `sim_autostore.gd` moves finished goods from machines and Camps into the nearest hub with room. `transport_jobs()` therefore lists no output trips.
- **Figures of a step:** `SimWorld.step()` brackets each step with `job_board.begin_step()` / `end_step()`. Between them pending need, limits, use a day and house wants are worked out once each. Outside a step nothing is kept, so cards, commands and tests read the present state. Nothing of it is saved.
- **Figures that outlive a step (2026-12-24):** `job_board._home_figures()` (what homes use and take) is worked out again only when the day, the layout, a House level, the beds or who lives where changed; `settlement.regional_factor()` when land is won; `job_board.plan_room()` within a step when a store, the layout or the plans changed. Something new that these depend on belongs in their key. `speed_tests` compares them with the long way round.
- **One list for those who wait:** idle Haulers read one transport list; `tick_workers` drops it as soon as anybody's load, trip or state changed.
- Houses, lamps, stations and building specs are looked up by id; the indexes follow `settlement.revision`.
- **Autosave** still checks the whole save before writing. `Settlement.restore_layout` skips the route search for buildings this session already proved in the same place and order (`trust_repeat`, set only by `SessionSave.write`). Loading a file always checks everything.
- `scripts/ui/kit.gd` holds the shared menu parts (rows, tiles, amounts, hearts, icon buttons).
- Measure with `tests/audit/perf_probe.gd` (`-- --draw` for draw calls, needs a display).
- `sim_comforts.gd`: comforts of Houses. Goods lie in the House's `supplies`; `enjoys` {good: last day} is an optional field of a House record, so older saves load unchanged and the schema stays. The bonus is one addend in `housing.work_bonus`.
- `machine_life.gd`: one particle node per working machine within 24 m of the hero, switched on and off. `Recruit.seen_rects` holds where each model really stands on its plot; people at work are drawn there, while their authoritative spot stays the entrance.

- `sim_feast.gd`: tables {id: dishes, goods}, running and waiting feasts, units eaten. Saved as the optional field `feast` (absent when unused), so the schema stays 35. Table deliveries are normal transport jobs with the end type `table`; machines leave what a table waits for (`job_board.held_for_feast`).
- `sim_station.gd` `special`: the choice of a machine; rules come from `buildings.json` `specials`. `step(..., treats)` is the share of the work that comes from comforts and feasts.
- `made_buildings.gd` + `look/buildings/<kind>.gd`: the 15 kinds without a model file, drawn in code. The contract is in the header; meshes are shared per kind, level and size. `building_model.gd` places them like GLBs; `spot("smoke"|"work")` tells `machine_life.gd` where things happen. Limits checked in `look_levels_tests`: inside the plot, 1100 triangles, 4.7 m.
- `feast_look.gd`: dishes, bunting and lanterns on the tables. View only.
- Look at buildings with `tests/audit/building_looks.gd` (needs a display; command in its header).
- `settlement._site_slot_free()`: at most 16 open sites, upgrades and paving included, because a save holds no more.

- `sim_orders.gd` (`sim.village_orders`): the only place an order moves (`deliver`). Orders are drawn from the seed and the town, never a clock. Optional save field `village_orders`; rules in `core/orders_check.gd`. `_held_up()` names what stops the town; `routes_panel._order_status` has a button for each kind. `job_board` raises automatic limits by `missing()`.
- `sim_skills.gd` (`sim.skills`): levels, prices, links, learn and forget. Optional save field `skills`; a save without it is converted (old training becomes skills and spare stars, new goods are padded with 0). Schema stays 35. Recipes are opened by `recipes.json` `skill`.
- `sim_trips.gd` (`sim.trips`, 2026-12-22): Guards beyond the valley and the parts they find. Not the V2 `sim_expeditions.gd`, which stays closed. Members are walked by `sim_groups` (`drives`, `goal`); `SimWorker.away` hides them between edge and return. Parts are counters, not stored goods; `sync_machines()` sets `SimStation.part*` and takes a part back when its machine is gone. Command `trips`: `send`, `back`, `fit`. Optional save field `trips`, schema stays 35. Glue `world_trips.gd`, sheet `trips_panel.gd`, looks `view/look/trip_look.gd`, `nest_look.gd`, `land_edge.gd`.
- `sim_land.gd` (`sim.land`, kept by the settlement as `settlement.land`, 2026-12-22): what every section is in this run, the special places, what you arrive with. Everybody asks it (`info`, `type_of`, `mix`, `tagged`, `home_sections`) instead of the old constants; `Valley.OUTER` and `Settlement.EXTRA_GOALS` describe land 0 only. **Land 0 is the land as it always was**: `SimWorld.setup` without a third argument, tests, tools and saves without the record. Only a new run of the real game draws a number (`bootstrap_world.start_land`). Optional save field `run_land` (region ids and places, not only the number: never remove an id from `data/land.json`). View: `world_land.gd`, `look/landmarks.gd`; the kind of land is a tint in the one ground shader (no tile per section).
- A Trader's trip (`worker.trade_leg`) ends with every change of job, or an order would wait for a load nobody brings.
- `hero_order` (runtime only) marks the bag's goods for orders, so machines leave them alone. After a load that mark is gone and a machine may take them.
- **Speed.** `settlement.preview` floods the ground once per grid (`_reach`) and searches a route only near the footprint; answers equal the full search. `bootstrap_world._sync_buildings()` replaces only what changed; `_rebuild_buildings()` stays for loads. Guide, Auto and Chains are built when first opened: ask for `_guide` etc. to look without building. Models are read one per frame after the start. People other than the hero cast no sun shadow except in "detail".
- **No worker threads for game rules.** In Godot 4.4.1 two threads reading the same constant Array got each other's elements. Saving on a thread was tried and removed for that reason.

### Smooth attacks and movement (2026-12-22)
- **Who can walk where:** `settlement._reach` floods each grid from HQ over `solid` bytes. `joined(to, grid)` and `gets_home(from)` answer without a route search and must equal `path()` (checked in `smooth_tests`). When a building falls the flood is extended (`_carry_reach`), not redone. People keep their route after a layout change while `way_holds()`.
- **Saving:** events and the timer call `_save_soon()`. `_save_step()` then copies, checks and writes in three separate frames, at least 3 s after the last save. Pause, closing and the player's own actions still save at once (`_save_if_enabled`) and drop a copy on its way; so do loading and restart (`_erase_save`).
- **Figures:** `crowd_view.gd` stops the animation of figures nobody sees. `world_combat._sync_fighters` makes at most two new figures a frame. `fx.gd` reuses at most 28 small puffs.
- **Ground shaders** read `assets/look/soft_noise.res` instead of working noise out per pixel. Bake it again with `tests/look/bake_soft_noise.gd`.
- **Movement is view only:** `actor_model.pose_body()` moves the whole body (lean, roll, step, squash) on top of a clip. `world_combat.raise()` / `take_ruin()` move buildings, `resource_field_view.hit()` / `animate()` shake and fell trees. Pictures: `tests/audit/motion_probe.gd` (needs a display). Timing: `tests/audit/raid_perf_probe.gd`.

### Attacks, gear and guards (2026-12-22, save schema 36)
- `sim_borders.gd` moves the defence outward on a claim (all or nothing, event `walls_moved`). `sim_raids.gd` runs both the wave (`here()`, `alive()`) and the small bands (`unit.band`, `about()` = anybody there). `settlement.fallen` remembers what fell where for `price()`.
- `sim_combat.gd` (all fighting, damage to people and buildings, towers), `sim_raids.gd` (calendar, side, party), `sim_guards.gd`, `sim_gear.gd`, `sim_unit.gd`; numbers in `data/combat.json`. Views: `world_combat.gd`, `fighter_view.gd`, `gear_panel.gd`. Bot: `scripts/tools/bot_defence.gd`; report: `tests/run_report.gd`.
- `sim_dealer.gd` (`sim.dealer`, 2026-12-22): the goods the player picked. `plan()` gives an idle Trader its best trip as a normal route marked `auto`, so walking, buying and selling are the same `sim_trader` code. Command `deal`, optional save field `deal`. View: `routes_panel.gd`. Other views: `quick_strip.gd`, `attack_page.gd`, `foe_look.gd` / `foe_pose.gd` / `foe_fx.gd`, `arms_fx.gd`.
- Things that last moments (wind-ups, targets, tower timers) are not saved. Loading the same save twice always goes on the same; a save made in the middle of an attack may go on slightly differently from the game that was not reloaded.
- When a building is gone `SimWorld._let_go()` frees every place, errand, route and cart that named it; else saving is refused. `_leave_site()` does the same for a site that is finished or taken away.
- A saved list with an entry for each cell may hold `Valley.CELLS` entries. Never write the size of the map as a number.
- `settlement._move_doors()`: a wall, gate or tower has no fixed entrance; the side people reach it from moves when that side is built over.
- **Polish round (2026-12-23):** `hud.toast.push_urgent` = danger and results, `push` = small talk; `world_news.gd` holds small talk back during a fight. `sim_rest.gd` = where people wait (not saved). `SimJobBoard`: people without a job serve open sites. `sim_raids` pushes: optional save keys `pushes`, `rest`, `calm`. `combat.hq_down` and `guards.first_done` are optional save fields.
- Hero knocked out: `combat.hero_down` > 0, event `hero_fell`, then `hero_retreat` at HQ; a save holds him as already awake there (`hero_awake`). Views: `fight_camera.gd`, `edge_marks.gd`, `won_moment.gd`, `world_hq.gd` + `hq_ruin.gd` (HQ falls, cards `ask_card.gd`, `run_card.gd`), `fit_grid.gd` (green cells, spread over frames), `no_room.gd`, `site_card.gd`, `tower_marks.gd`.
- `sound.feedback(kind, at)`: with a place the sound gets quieter with distance from the hero. Four loudness groups, limiter on Master.
- `site_gap` / `renew_site_promises`: a building site asks again for goods lost in an attack.
- **Walls on one square (2026-12-23):** `sim_walls.list/states` name each open side of each square ("x_y_north"); the commands `wall_side` and `raise_side` take that id, without one they mean the whole side. A gate or tower on an unfinished wall is a second plan on the same cell (`settlement.wall_coming`, `top_waits`); `_vacate` works out what a cell holds: plan, site, building.
- **Second run round (2026-12-23):** `sim_walls.gd` = sides, pieces and price of a wall line (`world_sides.gd` and `side_bar.gd` show it); `touch_scroll.gd` = every list that is dragged; `goods_strip.gd`, `recent_row.gd` = strips. `sim_fields.gd`: `_scatter` places veins, clumps and big ones, `vein_of` is what one swing takes, `wild` waits to grow again, `clear_built` when something is built over it. `sim_dealer.gd` holds the wish and the automatic amounts, `sim_neighbors.gd` the ebb.
- **Edge and growth (2026-12-23):** `settlement.is_edge` = cells for defence; `lenient` puts older pieces back without that rule. A piece on a wall is an upgrade site of the wall's cell with another kind (`_start_on_wall`); the finished building keeps `base` (level of the wall, optional in saves). `buildings/bastion.gd` + `made_buildings._on_bastion` draw it, `world_combat._frame_landing` moves it. `sim_raids.drawn_at` = strength, `claims` and `band_side` are optional in saves. `ProductionMap.CHAINS` / `by_chain()` = order of every list of goods.
- **New infected (2026-12-23):** all in `sim_combat.gd`: `front` (shield, in `hit_enemy`), `fuses` and `_go_off` (Burster; fuses last under a second and are not saved), `fury` / `furious` / `pace` (Howler, bosses), state `rush` and `_rush` (Rammer; not saved, after loading it chooses again), `brood` with `sim_raids.hatch` (`broods` optional in saves). Data keys are checked in `combat_check.gd`. Looks: `foe_look.gd`, `foe_fx.gd` (`blast`, `howl`, `hatch`, `fury`), poses in `fighter_view.gd`. `sim_fields.cut` = what the hero cut once (optional in saves), event `hero_cut`.
- **Product lines (2026-12-23):** every line is a `SimStation` of its own; the first has the machine's id, the others `<id>+<recipe>` with `line_of`. `sim_world.sync_lines` opens them, `lines(id)`, `machine_state(id)`, `machine_ids()`; makers and places count per machine (`SimJobBoard.workable`). Command `jobs` action `line` {station, off} stops one; `strategy` action `sew_bag`. `switch_recipe` and the action `recipe` are gone. `session_save._to_lines` turns an older save into this one (schema stays 36, `paused` optional).
- **Lands (2026-12-23):** `sim_land.gd` `trait_of`, `units_factor`, `regrow_factor`, `reach_factor`. Look: `look_pass.gd` ground shader takes colour and type of each square, for wild and own land; `land_dress.gd` = small things lying about, one MultiMesh each, hidden where something is built.
- **Guards:** `sim_combat._look_out` adds a penalty per guard already going for a group within the same 9 m band.
- **Taps (2026-12-23):** `thumb_joystick.pad()` is the only place a drag of the stick begins. `bootstrap_world`: `TAP_SLOP`, `finger_moved` (shared with `world_map`), `_look_there` moves the build camera only for places off the screen, `_drag_ghost` keeps the grip, `BUILD_WIDTH` is the widest first view.
- **Meeting point (2026-12-23):** `access` of a building or site is only where people meet it and may change: `settlement._meeting_point` (a side, else `_beside`), `_meet_again` (in `_rebuild_nav`, also `ledger.move_holder`), `sim_world._follow_places` (machines, sites, who works there). `Rest.at_door` people step aside for a placement. `_leads_out` refuses the last hole in a closed wall. `bootstrap_world._faces` turns the model. Do not keep a copy of `access`.

- **Buildings without places (2026-12-23):** recipe field `alone`; `sim.places(sid)` 0, `job_board.machine_room` keeps part of the store free, `sim.run_factor(station)`. Older saves: water in a Farm goes back to storage, pins and trips are dropped (`session_save`).
- **Smooth steps (2026-12-23):** lists of loads and machines are shared within a step (`town_counts`, `_eaters`, `_memo`); people without work look again in turns (`busy`, sure turn every 6 s); at most four way searches a step in a fight, a sure turn once a second; walking distances are repaired round a new building; one drawn frame takes at most `speed` steps. `fields.grown` holds every cell where something stands, `settlement.node_cells` only the part from cell 0. Probe: `tests/audit/step_probe.gd`.
- **Smooth pictures (2026-12-23):** `_update_hud` has 13 parts, `_hud_step` does one a frame; `crowd_marks.gd` draws all round shadows and signs at once; each person is one mesh. Probes: `tests/audit/frame_probe.gd`, `motion_probe.gd --only=steps`.
- **Slow phones (2026-12-25):** a slow frame must not get extra work. `project.godot` allows 4 physics turns a picture (below 15 pictures a second the town runs a little slower instead of falling further behind); `_hud_step` stops after `HUD_TIME`; reading models ahead (`_warm_next`) keeps out of frames with a save or much of a step. `frame_pacer.gd`: when fewer pixels did not help once they are not tried again, 30 needs two late judgements, and 60 is tried again after 1 minute, then 2, 4 ... 10.
- **Kept answers (2026-12-25):** `housing.lists(building)` (by kind, level, winter; read-only), `clock.cold()` and `season_index_at`, `land.gather_bonus`, `job_board._loads_now()` (while nobody's trip changes), `paths._stood`. `smooth_tests._kept_answers` compares most of them with the long way. Probe: `tests/audit/slow_phone_probe.gd` (`--slower=4 --people=36 [--enemies=30]` imitates a phone; without `--slower` it checks how evenly people move).
- **Rounded style (2026-12-23):** `scripts/view/look/round_kit.gd`; first used by `lumber_yard.gd` and `scrap_yard.gd`.
- **Valley (2026-12-23):** `valley.gd` sections -2..5, cells -16..47, navigation -32..95, world -56..72; `is_rim`, `depth`. The new ring uses a random stream of its own; `session_save._widen_valley` gives it to older saves and pays back old frontier holdings inside it. `settlement.claim_cost(section)`.
- **Skills:** `skills.level(id)`, `power(id, which)`, `has(id)` from level 1; every number in `data/skills.json`, checked by `skills_check.gd`. Optional save field `levels`. Storage numbers of Full shelves and More room must not change without a conversion (a save's storage is compared exactly).
- **Home comforts:** `scripts/sim/sim_comforts.gd`. **Tired villages:** `sim_neighbors.lately`, `_still_pays`, optional save field `got`. **Machine levels past 5:** `speed` in a level, `station.level_speed`; `station.pace` is the town's.
- **The rounded look:** `scripts/view/look/soft_look.gd` holds the one material of everything drawn (vertex colours, soft light, rim; alpha under 1 shines by itself; `people(tint)` for figures and kinds of infected, `ghost()` is the see-through twin, `model()` reads a plant). `mesh_kit.gd` softens the edges of every box and makes cylinders, cones and roofs smooth, so older drawings get the look by themselves. `round_kit.gd` = round parts, `soft_things.gd` = whole parts (hut, shed, window, door, chimney, crate, sack, gate, palisade log). `MadeBuildings` wins over a model file: all buildings one can build are drawn in code.
- **Drawn by land:** `resource_field_view.gd` (parts "<shape>@<x>,<y>") and `land_dress.gd` have a batch for each land, so land out of the picture costs nothing.

- `sim_roads.gd` (`sim.roads`, 2026-12-23): camps on trade roads. Units have ids 700-999, so the fight treats them like a nest's. `closed(id)` stops `sim_dealer._trip` and `sim_trader.start`; `Trader.turn_home` sends people back. `unit.road` is the village whose road a Guard keeps; `sim_guards.post` asks `roads.goal`. Save fields `roads`, `deal.floors`, `deal.floor_all` and a Guard's `road` are optional; schema stays 36. Map line `map_layer._draw_road`, card `ui/road_card.gd`.
- **Ready-made models (2026-12-24):** `scripts/view/baked.gd` (`mesh`, `scene`, `set_of`, `ask`); on only in a built app or with `OUTPOST_BAKED=1`. A new fixed model goes through `Baked.mesh(key, draw)` and into `tools/assets/bake_models.gd`. `display_profile.apply` sets how early a lighter version may be used.
- **Pictures and pages:** `scripts/ui/art.gd` `Art.of(path)` for every icon. A page keeps what it was made of (`_key`) while hidden. `bootstrap_world._plan_first_work` prepares pages, one a frame.
- **Trap:** GDScript that reads a constant Array must not run on a second thread in 4.4.1 (elements get mixed up); only files and engine work may. Do not give a mesh a `shadow_mesh` with fewer lighter versions than the mesh: the engine crashes.

### Carrying order, kinds, first page (2026-12-24, schema 36, new fields optional)
- `sim_job_board.gd`: `LOADS`, `load_order`, `rank_of`, `mark_at`; `sim_job_runner.gd`: `_share_out`, `_next_stop` (`job.more`). Commands `jobs/mark`, `jobs/load_first`.
- `settlement.gd`: `kind_levels`, `level_together`, `raise_of`, `price`. Saved: `kind_levels`, `jobs.first`, site `price`, `job.more`.
- `sim_skills.gd` `JOBS`, `job_levels()`: skills shown on the People page instead of the tree.
- `scripts/ui/title_page.gd`: a layer in the group of the open cards; `bootstrap_world.show_title/close_title`. `close_guide()` closes it too. Not shown in headless runs or with `--no-autosave`; tree meta `title_off` skips it after New town.
- Colours and shapes of buttons: see "The paper look" below. Logo: `tools/assets/make_logo.py`.

### The paper look and closing things (2026-12-24)
- **One source:** `scripts/view/look/ui_theme.gd` `build()` makes the theme and fills the project theme (`assets/outpost_theme.tres` is empty on purpose: the theme of the root window does not reach under a CanvasLayer). Colours, fonts of titles, keys, plates, tracks of tabs and the red close button are in `scripts/ui/kit.gd`; no panel should write a colour of its own.
- `Kit.SECTION`: colour and picture of every section, used by the bottom bar and the head of the sheet (`components/sheet.gd`).
- **Pictures:** `Kit.texture(name)` gives the full-colour one from `assets/ui/icons/color/` if there is one, else the white line sign; `Kit.glyph(name)` always the line sign (for signs that are tinted). `Kit.tint_of` never tints a coloured one. Pure white means "no wish" and becomes ink on a line sign: use `Kit.PALE` for white on a coloured button.
- **Closing:** `Kit.close_button` is on every sheet, page, card and question. `selection_card.closed` → `bootstrap_world.close_card()`; also the back key, a tap beside it (`world_map.select_at_screen`: a land or a tree under the finger does not open a new card while one is open), and walking off (`_leave_card`, 9 m). `ask_card`: a tap on the shade is `back()`. Map: `slice_hud.map_back` at the bottom, `mini_map` X at the top.
- **Menu home** is a grid of pictures (`slice_hud.menu_buttons`); `place_requested(key)` opens map, gear, trips, storage. Gear, Guards and Trips share three tabs (`gear_panel.page_tabs`).
- **What a thing does:** `about` (one sentence, on every Build card and building card) and the optional `how` (how to use it: `[[picture, a few words]]`) in `data/buildings.json`; `building_info.how()` has the words for machines. `scripts/ui/look_up.gd` makes a page for every building and good inside Help (`field_guide.turn_to(what, id)`, way back in `trail`); from anywhere: `bootstrap_world.look_up("building"|"good", id)`, on a card the action `look:building:camp`. A new building needs `about`, and `how` if it is not a machine.
- `tests/audit/ui_tour.gd`: takes a picture of every screen (needs a display; see the head of the file).

## Squads, Masters, tiers (2026-12-24, save schema 36)
- `sim_squads.gd`: squads and their orders. A Guard knows its squad (`squad`), `sim_guards.post()` asks the squad where to stand, `sim_combat` walks and fights. Optional save field `squads`.
- `sim_masters.gd`: kind of machine -> person. `gives(kind)` is asked where the effect is (combat, gear, squads). Optional save field `masters`.
- `sim_skills.branch_open()`: later branches; `sim_housing.next_tier()`: what the People page shows.
- An item may carry `mark` (2 or 3); `sim_gear.sharp()` and `most_wear()` are the only places that read it.
- World side: `world_squads.gd`; Masters go through `world_skills.skills_command`.

## The Warden (2026-12-24, save schema 36)
- `sim_warden.gd`: shell, holes, what happens when it falls. It lives in one more nest (`"pass": true`), so waking, fighting and views are those of the nests. The nest is made on load and not saved; the optional save field `warden` only says that it is beaten.
- `sim_land.pass_at()` is the one place that says where the way out lies. `settlement.adjacent()` and the villages keep off it.
- `combat.json` `"only": "pass"`: a boss that no wave and no nest draws.
- World side: `world_pass.gd` (rocks, gate, holes, the shell of its figure), bar in `combat_bars.gd`.

## Two cities in one save (2026-12-24, save schema 36)
- `sim_land.city` ("" = the valley) says which city is played. The other is a packed record (`Cities.pack`) with a small book of its stores. No people, pictures or steps of it exist in the running game.
- `sim_cities.gd`: founding, books, convoy, `carry()` (what the hero takes along). Optional save field `cities`; checks in `cities_check.gd`; data in `data/cities.json`.
- `session_save.gd`: `town_record(sim)` is one town, `capture(world)` the whole save. A crossing uses the same `decode` as loading, and nothing is given up before both records have been read.
- `world_cities.gd`: `through()` finishes the step in progress, exchanges the records and calls `_restore_session(staged, true)` (no pause, no welcome card), behind a dark curtain. Also the founding card, the convoy's cart and the pass card on the Map.
- **Anything kept between frames by land, tree or building number must be dropped on a crossing:** both cities use the same numbers. See `resource_view.forget()` and the key of `mini_map.gd`.
- `land.never(kind)`: what this city cannot build. `"only"` / `"after"` in `buildings.json` and `combat.json`: only in that city / only once it is founded. `release_gate.CITY_GOODS`: goods nobody hears of before.
- `sim_blasts.gd`: shells in the air, burning ground, mines. Only the number of mines is saved. Views in `world_blasts.gd`.
- UI: `convoy_view.gd` on the Trade page.

## One stock and kept goods (2026-12-26, save schema 37)
- `slice_inventory.gd`: `held(id, good)` and `holder_free(id)` answer for the whole town, whichever store is asked. The goods still lie in holders (`holder_stock`, `holder_total`) so that removing a store and its room are exact; nothing outside the ledger, the save and `demolish` should read those. Filters are gone.
- `sim_hubs.gd`: `pickup(sim, to)` is the nearest store that hands goods out; `drop_target(sim, near, qty)` the nearest door to leave goods at.
- `sim_job_board.gd`: `safe` is good → `{"n": units}` or `{"share": percent}`. `safe_of`, `unsafe` (still missing), `set_aside` (reserve and promised to sites), `for_machines(station, good)` (what a machine may take). Set by `{"cmd": "jobs", "action": "safe", "good", "amount" | "share"}`; 0 clears. `keep` and `filter` are gone.
- `LOADS` is sites, homes, machines, rest. `site_forgotten` lets others carry after `SITE_PATIENCE` steps; `site_stands_still` sends one builder before a machine.
- `sim_gear.gd`: `repair_plan` / `repair_all`, `arm_plan` / `arm_best` (commands `gear/repair_all`, `gear/arm_best`).
- `stock_page.gd` draws the Storage page from `StockPage.facts(sim)`; `bootstrap_world.open_stock(good)` opens it.
- Save: `_migrate_v37` puts cart loads into HQ, drops `carts` and the keep rules per store, and gives who never touched it the new order of carrying. `_fit_storage` moves what no longer fits to other stores, the rest to the cache. `tests/fixtures/stores_before.save` is a real v36 save with full stores and a loaded cart.
- `cart_view.gd` draws only the convoy between the cities.
