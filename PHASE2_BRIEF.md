# Phase 2 Brief: Economy (mechanics only)

**For:** the implementing agent (Claude Sonnet).
**Source of truth:** `GAME_DESIGN_DOCUMENT.md` on `main` (v2.0 + Part B). Where this brief is less specific, the GDD wins.
**Owner directives for this phase:** **mechanics before decorations.** Use placeholder visuals only: simple boxes, labels and colors from the existing procedural style. No art pass, no cozy extras, no new models. And **no hunger**: food is a household supply (GDD §5.7).

---

## 0. Preconditions and branch

- **Start only after Phase 1 is complete:** all milestones done, CI green, final report written.
- Continue on `phase1/commander` (this session's push branch), with commits prefixed `Phase 2 Mx:`. Mark the boundary with a commit `Phase 2 start` that only updates docs. The owner will merge or rename branches later.
- Never force-push; never merge into `main` or `prototype/v0.1`.
- Keep every rule from `AGENTS.md` and the Phase 1 brief:
  - conservation, atomic transactions, reserves, no silent deletion
  - deterministic sim
  - no offline simulation
  - physical participation (no Join buttons)
  - mirror rule
  - facts-only UI
  - no time-gating
  - never weaken tests

Read before starting: GDD §1, §4–§7, §10, §11.1–11.2, §12, §14–§15, §18–§20.

---

## 1. Goal

By the end of Phase 2, a player on the current map can play roughly the **first hour of GDD §11.2, minus exploration and combat changes**:
1. Gather by hand, then hand jobs to survivors.
2. Build huts, warehouses, houses and stations through delivered materials and builder work.
3. Run the wood → planks / fuel and scrap + fuel → metal → tools chains with operators.
4. Reach **Settlers**, then Engineers (blueprints are temporarily unlocked; see M1).
5. Get through a winter.
6. Trade with walk-up caravans.
7. Read the facts to fix their own layout.

All of this has placeholder visuals.

---

## 2. Milestones (in order; stop and report after each)

### M1: Data-driven content, and barter replaces gold
1. Move goods, recipes, buildings (sizes, costs, `build_work`, levels L1–L3, operator spots, buffer sizes, storage capacities), roles, traits, tiers and caravan tables into JSON under `data/` (e.g. `goods.json`, `buildings.json`, `recipes.json`, `tiers.json`, `caravans.json`). Validate them at load in the style of `balance_config.gd`. Invalid data fails loudly in tests.
2. Goods: wood, scrap, food, water, planks, fuel, metal, tools, medicine, components, ammo (GDD §5.1).
3. **Remove gold, the treasury and the market.** Claims cost goods (GDD §7.4 values; the flag placement itself is Phase 3, so keep the current claim flow but charge goods). Recruiting with gold is replaced by wanderers (M3). The v0.20 supply contract and market quotas are removed.
   - **Save migration:** v4 → v5. Drop the gold. Convert leftover gold into nothing; document this as an accepted, owner-approved loss.
4. **Blueprint gating:** buildings that will need found blueprints in Phase 3 (Farm, Workshop, Smelter, Electronics lab, Purifier) get a data flag `requires_blueprint`. In Phase 2, those blueprints come from **caravan offers** and the **starting crate**, so every chain is testable. Phase 3 moves them to ruins.
5. **Acceptance:**
   - content validation tests
   - no gold anywhere in the sim
   - v4 saves migrate
   - all existing non-gold tests still pass; gold tests are replaced with barter equivalents and documented

### M2: Stations, chains and storage holders
1. Generalize the Phase 1 `Station` model to every recipe in GDD §5.1:
   - Sawmill, Kiln, Smelter, Workshop (tools; it also crafts NPC backpacks and hero backpacks as recipes), Herb garden (farmland regions only), Farm, Ammo bench
   - Electronics lab exists in data but stays locked until Pioneers in Phase 4
2. Operator eligibility by tier (GDD §7.1): Engineer stations need Engineer operators.
3. Holders: Warehouse L1–L3 (capacities and per-good filters), gathering huts (Woodcutter lodge, Scavenger hut, Forager hut) with local storage, the Well (water node), the Fishery (shore food node), and station input and output buffers by level.
4. **Building levels:** L1 → L2 → L3 upgrades via delivered materials plus builder work. They add operator spots, buffers or capacity. Demolition refunds 50%, validated as before.
5. **Acceptance:**
   - each recipe converts exactly (conservation)
   - a station idles with *No operator*, *Waiting for input* or *Output full* in the right situations
   - an Engineer station rejects a lower-tier operator
   - upgrades add spots and capacity
   - warehouse filters are respected

### M3: Houses, household supplies, tiers and growth
1. Shelter (2 beds) and House L1/L2/L3 (4 beds). People are assigned beds; without a bed they sleep at HQ.
2. **Household supply buffers and daily use** exactly as in GDD §5.7.
   - **No hunger:** no individual eating, no work slowdown.
   - Missing supplies → no promotion, no wanderers into that house, and residents' tier status paused.
3. **Tiers** (GDD §7.1): promotion is per house, when its level and supplies are met. Settlement tier milestones (Settlers: 6 people in supplied L1 houses; Engineers: 10 Settlers + Workshop blueprint + supplied L2) unlock buildings.
4. **Wanderers** (GDD §4.6): at most 1 per day when a bed is free and food is stored, walking in along the road. Population ≤ beds + 2.
5. Survivor identity: name, one trait (GDD §4.5 table), specialist +10% after 200 actions in a role.
6. **Acceptance:**
   - supply consumption conserves goods
   - an unsupplied house never promotes, and its tier pauses
   - no code path slows work because of food
   - the wanderer rate and cap hold
   - traits apply

### M4: Day/night, sleep, lamps, seasons and heating
1. Use the Phase 1 calendar:
   - 1 day = 2 min at 1× (90 s day, 30 s night)
   - a year = 11 days: Spring 3, Summer 3, Autumn 2, Winter 3
2. **Night:** people walk home and sleep unless their workplace is within a **Lamp post** radius (lamps burn fuel per night). *Early bird* works the first third of the night. The hero can act at night.
3. **Seasons** (GDD §8.4):
   - summer: gathering +15%
   - autumn: farms +25%
   - winter: food gathering −30%, outdoor build work −15%, and +1 fuel per house per day as a household supply
4. Placeholder visuals only: tint the light for night and winter; no snow models.
5. **Acceptance:**
   - people sleep at night and work in lit areas
   - lamps consume fuel
   - seasonal modifiers apply on the right days
   - heating consumption is correct
   - everything stays deterministic at 16×

### M5: Logistics depth
1. **Transporter routes:** in the overview, drag source → destination and pick a good. Routed transporters loop only on their routes (GDD §18.2).
2. **Storage rules** per assignment: "gather until storage has X", "keep X of good at holder".
3. **Requests** (GDD §18.2) include house supply buffers.
4. **Desire paths:** walk counts per tile → dirt path (+10% speed) → worn road (+20%). **Paving** is a construction site (planks + scrap + builder work) giving +30%. Path cost feeds A*.
5. **NPC backpacks:** 8 → 12 → 16 → 24, crafted at the Workshop and assigned per role. The hero's backpack upgrades are crafted the same way (other hero gear and perks are Phase 3).
6. **Acceptance:**
   - routes are honored
   - rules stop and start gathering
   - path tiers form from walking and speed units up
   - backpacks change carry amounts and conserve goods
   - throughput rises after paving or adding a closer warehouse (emergent, not hard-coded)

### M6: Caravans and facts
1. **Caravans** (GDD §5.6, §22.3):
   - they arrive on the road every 6 days (every 4 if a fighter patrols the road; Phase 3 adds patrols, so leave the hook) and stay 3 days
   - 3–5 finite offers per caravan from `caravans.json`, with buying always costing more than selling
   - the trade UI opens **only when the hero is standing at the wagon** (physical participation) and uses goods from the backpack plus the HQ
   - offers include survivors, backpacks and blueprints (the M1 gating)
2. **Quartermaster facts** (GDD §5.5, §21 layout):
   - per good: made / used per day, trend, "runs out in X days"
   - per station: state percentages
   - per role: working / walking / idle
   - season forecast and the heating need
   - tap a row → the camera jumps there; no auto-fix buttons
3. **People panel** (GDD §21): role counts with +/−, assignment by tapping a building or node, priority ordering, injured list.
4. **Build drawer:** buildings by tier, costs, and while placing, an overlay of **walking seconds** to the nearest input, output and storage (GDD §19).
5. **Acceptance:**
   - caravan offers are finite with no arbitrage loop (test buy→sell cycles lose goods)
   - trade fails unless the hero is at the wagon
   - the facts match the sim counters
   - camera jump works

### M7: Reference-player bot and balance pass
1. A headless **reference-player bot** that plays through the command API with a reasonable, non-optimal staffing plan (GDD §20.1). It only uses commands a player could issue; it never pokes sim state directly.
2. A report script prints: time to first station, Settlers, first claim and Engineers; hero carry share over time; per-role working / walking / idle; station state percentages.
3. **Tune the data** (not code, and never with timers) toward:
   - Settlers ≈ 20 min of play time
   - Engineers ≈ 1.5 h
   - the GDD §20.3 ratios
4. Put the report output in `logs/` as the baseline.
5. **Acceptance:**
   - the bot reaches Settlers in 15–25 simulated minutes on the default map
   - the report is produced in CI as an artifact or log
   - no timers were introduced

---

## 3. Out of scope for Phase 2

- art, models, animations, snow, decorations, cozy extras, audio beyond reusing existing sounds
- procedural world, claim flags, ruins and blueprints in the world, rescues, the Blight, the enemy roster, hero combat and defeat changes, fighter orders, injury and clinic healing (keep the v0.20 behavior)
- hero gear and perks beyond the backpack
- the Beacon, Pioneers content, doctrines

---

## 4. Verification and reporting

- Run the Godot import and every CI test script; add new scripts to `.github/workflows/p0-smoke.yml`. CI must be green on every pushed milestone.
- New tests must check behavior (conservation, emergent throughput, determinism at 16×, save/load mid-production and mid-night), not fixtures built to pass.
- **Save schema:** v5 (M1), then bump as needed, with migrations and tests.
- **Performance:** keep the Phase 1 benchmark. Add 60 NPCs + 40 buildings at 16× and report ms per step.
- After each milestone:
  - update `logs/` (design, economy, architecture, decisions, changelog) with real evidence
  - write a short report: what was done, files touched, real test counts and CI link, open risks, and owner questions
- Never claim unexecuted tests. Desktop or headless results are not phone results.

## 5. Definition of done

- [ ] Content is data-driven and validated; gold is gone; barter works
- [ ] All Phase 2 stations and chains run only while operated; building levels L1–L3
- [ ] Houses, household supplies (no hunger), tiers and wanderers
- [ ] Day/night with sleep and lamps; seasons and heating
- [ ] Transporter routes, storage rules, desire paths and paving, NPC and hero backpacks
- [ ] Walk-up caravans; facts dashboard; people panel; build-drawer distance overlay
- [ ] The reference bot meets the Settlers target; baseline report in `logs/`
- [ ] CI green; no weakened tests; no timers; `logs/` updated
