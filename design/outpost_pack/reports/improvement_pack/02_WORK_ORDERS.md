# Work orders — for the implementing AI

Read `01_AUDIT.md` first. Apply the two ready patches (`patches/0011`, `patches/0012`) **before** starting these (see README).
Every work order (WO) below has a goal, evidence, files, spec, acceptance tests and size. Rules that always apply (from `AGENTS.md` and `PHASE2_BRIEF.md`):
- deterministic sim, conservation, atomic transactions
- no timers (R6), facts-only UI with no auto-fix (R5), physical participation for events (R3)
- never weaken a test
- full gate plus visual smoke for every runtime change
- update `logs/CHANGELOG.md`
- save-schema bumps need a migration and a test

**Owner decision** marks a WO that changes a written design rule. Ask the owner before merging it; the recommended choice is given.

Priorities:
- **P1** = strategy works and can be seen
- **P2** = it feels good to play
- **P3** = polish

Sizes:
- **S** = under ½ day
- **M** = 1–2 days
- **L** = 3+ days

---

## P1 — Strategy works and is steerable

### WO-06 Resource fields: finite nodes, one gatherer per spot, regrowth (M–L)
**Goal:** GDD §18.2/18.3 as written. Make forests, junk piles and berry bushes real places that thin out, so layout, huts and claims matter.
**Evidence:** `sim_world.add_resource_node()` stores `{id, kind, position}` only. Every gatherer of a kind walks to one point, `Settlement.GOALS[kind]`, and gathers forever. The start map has 3 visual trees.
**Files:**
- `scripts/sim/sim_world.gd` (nodes)
- `scripts/sim/sim_worker.gd` (gather loop, `_pick_task`, `outbound`/`gathering`)
- `scripts/sim/sim_hero_work.gd` (hero gather)
- `scripts/systems/settlement.gd` (`GOALS`, `EXTRA_GOALS`)
- `scripts/world/bootstrap_world.gd` (`_add_resource`, `_spawn_region_resources`, `Art.tree`)
- `data/balance.json` (new `gather.fields`)
- save
**Spec:**
- A **field** is a cluster per GOALS point:
  - wood: 10 trees in a 6×4 m patch
  - scrap: 8 piles
  - food: 8 bushes
- Each node has `amount` (wood 12, scrap 10, food 8 from data) and **one gather spot**. Reserve it like other reservations: derived from the worker's job, never stored twice.
- Gatherer loop: walk to the **nearest non-empty node with a free spot** in its assigned field. Gather until carry is full or the node is empty, then deliver (existing drop-off order).
- Empty node: tree becomes a stump, pile becomes a flat patch, bush loses its berries.
- **Regrowth is world rhythm, not a production timer.** At each `on_day`, every node regains `regrow_per_day` units (wood 2, scrap 0, food 3), up to its amount. Scrap never regrows; claims bring new scrap.
  - **Owner decision:** confirm regrowth on day ticks is acceptable under R6. Recommended: yes. It is the same rhythm as wanderers and caravans, and it never gates a build.
- The hero gathers from nodes the same way: nearest non-empty node in reach. No spot reservation for the hero.
- Facts: add a per-field row ("Wood field (centre): 74/120, regrows 20/day, 3 gatherers").
- Save: node amounts. Schema bump with migration: old saves get full nodes.
**Acceptance (new `tests/fields_tests.gd`):**
- two gatherers never stand on the same node spot in a 10-minute run
- a node empties and its gatherer moves to the next one
- regrowth caps at max
- conservation: gathered = initial + regrown − remaining
- the view shows a stump for an empty tree
- **`m7_report` still reaches Settlers in 15–25 min.** If it doesn't, tune the data only.

### WO-07 Assign people to a specific building (S–M)
**Goal:** GDD §4.2, "tap a building → +/− workers" as the main way to assign.
**Evidence:** `SimJobBoard.best_operator_station()` picks a station by weight and distance. In the bot run, an operator meant for the kiln ran the well and flooded storage.
**Files:**
- `scripts/sim/sim_worker.gd` (new `workplace: String`, "" = automatic)
- `sim_job_board.gd` (`best_operator_station`, `best_build_site`, gatherer field choice)
- `sim_commands.gd`: new `{cmd:"jobs", action:"workplace", id, target}` where target is a station id, a hut/field id, or ""
- save
**Spec:**
- A worker with a workplace only works there.
- If they are not eligible, or the spot is taken, they wait and show *Waiting: no free spot / not eligible* as a fact.
- "+" on a building assigns the nearest healthy person in that building's role, or an idle/Generalist person if none, and sets `workplace`. "−" clears the most recent one.
**Acceptance:**
- a pinned operator never operates another station
- unpinning returns them to automatic
- the pin survives save/load
- an ineligible pin is reported, not silently ignored

### WO-08 Building card (GDD §21) (M)
**Goal:** Tapping a building shows the card from GDD §21:
- level and **[Upgrade]**
- recipe
- input/output buffer bars
- operator slots with names, plus **(+)/(−)** (WO-07)
- last-day state shares
- priority low/normal/high
- **stock limit stepper** (patch 0011 command `max_stock`)
- [Demolish]
**Files:**
- `scripts/ui/selection_card.gd` (today: read-only text)
- `bootstrap_world.gd` (`select_at_point`, `_selection_text`, `_cycle_building_priority`)
**Acceptance:**
- the card values equal the sim values
- every button issues exactly one sim command, and the result text is shown
- touch targets are ≥ 48 px
- it fits 540×960 and 480×800 (visual smoke)

### WO-09 Management reachable anywhere (S)
**Goal:** Facts, People and Build are management menus, which R3 allows. Today they only open on the HQ pad (`set_management` requires `in_safe_zone()`). Trading and HQ gear stay physical.
**Spec:**
- The Facts and People tabs open anywhere.
- Build opens anywhere. Placement happens in owned land (it already does).
- The Gear and Cache tabs stay HQ-only.
- Opening a menu pauses nothing and moves nobody.
**Acceptance:**
- Facts can be read at 30 m from HQ
- trade still needs `at_wagon()`
- gear still needs the HQ
- update the existing tests that assumed HQ-only, only for the tabs that change, and document it

### WO-10 Engineers path that a player can find (M)
**Goal:** After Settlers there is no pull. Engineers needs tools in an L2 house, but tools need Engineer operators. Make the path visible and finish the bot plan.
**Spec:**
1. The goal ribbon (patch 0012 has the Settlers/Engineers lines) gets sub-steps once Settlers is reached:
   - "Upgrade a house to L2 (needs 1 tools)"
   - "Tools: you can run the smelter + workshop yourself (stand at it) until Engineers do"
   - "Medicine: herb garden (farmland)"
2. Facts: a "Why can't X be operated" line per station, e.g. "Workshop: operators must be Engineers — you (the hero) can operate it."
3. **Bot:** extend `reference_bot.gd`:
   - claim a farmland section for the herb garden
   - build smelter + workshop
   - steer the hero to operate the smelter/workshop until ≥3 tools
   - upgrade one house to L2
   - report Engineers time
4. Tune data toward Engineers ≈ 1.5 h (GDD §20.1), data only.
**Acceptance:**
- `m7_report` prints an Engineers time
- the ribbon shows the sub-steps in order
- the facts line appears for an ineligible station

### WO-11 Population cap (S) — **Owner decision**
`workers.population_max = 12` (m3 test "population cap of 12 home slots"). GDD §20.1: 15–25 at 1 h, 25–30 at Engineers, but Engineers needs 10 Settlers on top of everyone else.
**Recommended:**
- Raise the cap to 30, and measure FPS on the target phone with 30 workers first.
- If the phone can't hold 30, keep 12 and lower Engineers' `reached_when.settlers` to 8.
**Acceptance:** device FPS evidence recorded in `logs/06_TESTING_RELEASE.md`; m3 test updated with the owner's number.

### WO-12 Caravan offers that can actually be bought (S, data)
`starting_blueprints` = workshop, farm, smelter, herb_garden, while Rust Road Traders sells `blueprint:farm` and `blueprint:smelter`. Both offers are always blocked ("You already own that blueprint").
**Recommended** (matches GDD §11.1 "barters scrap for seeds"):
- the starting crate keeps workshop + herb_garden
- farm and smelter come from caravans
- the first caravan (day 6) is Rust Road Traders, so the smelter becomes the first real barter decision
**Acceptance:**
- a content test checks that no caravan offers a blueprint that is in `starting_blueprints`
- bot Settlers time unchanged

### WO-13 Reserve the wagon stop (S)
The bot built a house through the wagon at `SimCaravans.WAGON_POINT (0,0,15)` (see `evidence/before_storage_full_38min.png`).
**Spec:**
- cells within 2.5 m of `WAGON_POINT` (plus the road strip to it) are not valid build cells
- preview reason: "The caravan stops here."
**Acceptance:** `preview()` fails on those cells with that reason; the bot still finds space.

### WO-14 Retire Phase 1 legacy from the default UI (S–M) — **Owner decision**
On Relaxed, GDD §10 has no attacks, yet the HUD tabs are Faction · Build · Gear · Auto · Risk · Facts · Cache · Close. Risk (raids, gate, patrol), Cache (discard / restart) and Auto (repair policy) are v0.20 systems.
**Recommended:**
- Tabs become **People · Build · Facts · Hero**, plus a "More…" holding Settings (sound, display, restart).
- Risk/raids only show on Standard/Challenge.
- Keep the sim code (tests cover it), but stop showing it on Relaxed.
**Acceptance:**
- Relaxed shows 4 tabs
- visual smoke screenshots updated
- the raid tests still pass on Standard

### WO-15 People panel (GDD §21) (M)
Replace the Faction tab:
- remove the 12 role dropdowns, including the bug where two rows are labelled "R8"
- add role rows with a count and [−][+] (Gatherer by good, Transporter, Operator, Builder, Generalist, Fighter)
- show the unassigned count
- add the priority order (drag, or ▲▼ buttons)
- add an injured list
- tapping a role row lists its people (name, trait, state icon). Tapping a person jumps the camera.
**Acceptance:**
- +/− issues `faction assign` commands for the right people (nearest idle first)
- the counts equal the sim
- it fits 480×800

### WO-16 Build drawer with in-world placement (M–L)
Replace `strategy_panel.gd`'s 8×8 grid of letter buttons:
- a scrolling row of building cards (model icon, name, cost chips with icons, unlock or blueprint reason)
- tap a card, and a ghost appears in the world at the nearest valid cell. Drag it with a finger, or it follows the hero. [Rotate] [Place] [Cancel].
- while placing, show the **walking seconds** to the nearest input, output and storage (GDD §19; `walking_seconds_to_storage()` already exists) as a label on the ghost
- the ghost is green when valid, red with the reason when not
**Acceptance:**
- placement issues the same `strategy place` command
- invalid cells show the `preview()` reason
- the walking-seconds number equals `walking_seconds_to_storage()`
- visual smoke screenshot

---

## P2 — Feels good

### WO-17 Follow camera that shows buildings and people (S–M)
Today the camera is orthographic (size 20, height 14, offset_z 14), so the screen is mostly roofs and people are about 20 px tall.
**Spec:**
- **Follow cam:** perspective, FOV 38°, height ≈ 10, offset_z ≈ 8.5 (≈ 50° pitch), slight lead in the move direction.
- **Overview:** stays orthographic top-down (pinch-out).
- Data in `balance.json camera` (`follow_fov`, `follow_height`, `follow_offset_z`).
- Keep `CAMERA_FOCUS_BIAS`.
**Acceptance:**
- tap-select still hits buildings and workers (mobile_tests, visual smoke)
- the hero is never covered by a building (`player_locator` stays)
- screenshots at 540×960 and 480×800
- measure FPS on device

### WO-18 Trader and backpacks on show (S)
- Spawn `characters/presets/trader.glb` at `WAGON_POINT + (−0.3, 0, 1.6)` (the wagon's `trade` marker) while a caravan is present. It plays idle / idle_2 and faces the hero when within 4 m.
- NPC backpack tier: `ActorModel.attach("res://assets/models/carry/backpack_%d.glb" % pack)` on the "back" socket when `pack > 8`. Carried goods then attach to a "back_top" socket offset, or replace the pack while carrying. Pick one and test it.
- The hero shows the backpack for its tier.
**Acceptance:** look_tests: the trader is visible only while a caravan is present; the backpack prop matches `worker.pack`.

### WO-19 Night and sleep staging (M)
- Sleepers walk into their house: hide the figure inside and show an "Zz" `facts/night` icon over the house. No sleeping on the ground.
- At dawn they play `get_up` at the door, then walk to work.
- Lit windows (`palette_emissive`) only at night and dusk: toggle the emissive surfaces via a shader parameter or material swap per building group.
**Acceptance:**
- at night, no healthy NPC figure is visible outside unless working under a lamp or an Early bird
- `get_up` plays once per morning per person

### WO-20 Night light that reads (S)
`_refresh_lamp_pools()` draws a flat alpha disc. Use `props/light_pool.glb` (glow material, 6 m) scaled to `lamp_radius`, and make the lamp bulb brighter at night.
**Acceptance:** the pool radius equals the gameplay radius (look_tests already checks the radius on the glb).

### WO-21 Fewer floating labels (S)
- Building name labels: only in overview, or for the selected building.
- Region names: overview only.
- The world view relies on models plus the icons from patch 0012.
**Acceptance:** at 540×960, no world label shows at follow-cam zoom except selection and injured people.

### WO-22 Phone-size pass (S)
- Top bar buttons are 40 px, so raise them to 48.
- Minimum text is 15 px (several 12–14 px lines today).
- Status lines that duplicate icons go away.
- One-thumb reach: the main action bottom right, the joystick bottom left (already).
**Acceptance:** a visual smoke check that every Button has `custom_minimum_size.y ≥ 48` and every Label has a font size ≥ 15, on all HUD/panels.

### WO-23 Facts with icons and bars (M)
The Quartermaster stays facts-only, but becomes scannable:
- one row per good: icon, stock, a made/used mini-bar, ▲▼, "runs out in"
- one row per station: icon, state-share stacked bar, jump ▸
- one row per role: working/walking/idle stacked bar
- uses the icon set from `assets/ui/icons`
**Acceptance:** the numbers are identical to today's text (existing facts tests); rows still jump the camera.

---

## P3 — Later / measure first
- **WO-24 Idle reasons:** split "idle" in facts into *target met · storage full · no free spot · night · waiting for input*, so a player sees **why** 80% of gatherers stand still.
- **WO-25 Combat spacing (Phase 3):** `docs: combat spacing model` exists. Implement it after the economy UI, per the GDD roadmap.
- **WO-26 Device performance:** 30 workers + path tiles + icons at Balanced on the target phone. Record FPS, heat and memory. This decides WO-11.
- **WO-27 GDD cleanup (doc only):**
  - remove the stray §5.7 table fragment ("Unmet needs mean slower work")
  - align HQ 60/80 and Warehouse size/capacity with the data
  - record the kiln-at-start decision from patch 0011
