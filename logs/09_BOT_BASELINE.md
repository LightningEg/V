# Reference-player bot: baseline report (Phase 2 M7, updated by Phase 2.5)

Produced by `tests/m7_report.gd` driving `scripts/tools/reference_bot.gd` (commands + hero steering only, no sim writes). Desktop headless Godot 4.4.1, deterministic sim, seed 1, 120 simulated minutes, default map, finite fields. Full report: `godot --headless --script res://tests/m7_report.gd -- --minutes=120 --seed=1`. Gate mode (no arguments) runs seeds 1-3 for up to 30 minutes and requires the **median** Settlers time in 15-25 min. Targets are measurements of this bot, never pacing gates.

```
=== Reference bot report: seed 1, 120 simulated minutes ===
first_station: 1.1 min
first_claim: 5.3 min
settlers: 18.0 min
engineers: not reached
people: 12, houses: 5, stations: 4, tier: settlers
  0.4 min: placed sawmill
  0.4 min: placed shelter
  0.7 min: placed depot
  1.1 min: placed shelter
  1.4 min: placed well
  5.3 min: claimed (1, 2)
  5.3 min: placed house
  5.3 min: placed house
  6.2 min: placed depot
  6.6 min: placed shelter
  6.8 min: placed kiln
  8.3 min: placed house
  8.8 min: claimed (0, 2)
  9.1 min: placed depot
  12.0 min: traded rr3
  12.1 min: traded rr3
  12.3 min: traded rr3
  12.3 min: traded rr5
  18.2 min: placed herb_garden
  19.4 min: claimed (2, 1)
  19.9 min: placed depot
  20.8 min: placed smelter
carry share: hero 1278 / workers 334 (hero 79%)
t=10 min  stock { "wood": 30, "scrap": 26, "food": 20, "water": 10, "planks": 14, "fuel": 5, "metal": 0, "tools": 0, "medicine": 0, "components": 0 }  people 6  tier survivors
t=20 min  stock { "wood": 36, "scrap": 26, "food": 31, "water": 3, "planks": 16, "fuel": 6, "metal": 0, "tools": 0, "medicine": 1, "components": 0 }  people 11  tier settlers
t=30 min  stock { "wood": 40, "scrap": 30, "food": 40, "water": 10, "planks": 16, "fuel": 7, "metal": 0, "tools": 0, "medicine": 7, "components": 0 }  people 12  tier settlers
t=40 min  stock { "wood": 56, "scrap": 30, "food": 26, "water": 7, "planks": 16, "fuel": 7, "metal": 0, "tools": 0, "medicine": 7, "components": 0 }  people 12  tier settlers
t=50 min  stock { "wood": 60, "scrap": 30, "food": 26, "water": 8, "planks": 16, "fuel": 6, "metal": 0, "tools": 0, "medicine": 7, "components": 0 }  people 12  tier settlers
t=60 min  stock { "wood": 60, "scrap": 30, "food": 40, "water": 6, "planks": 16, "fuel": 6, "metal": 0, "tools": 0, "medicine": 7, "components": 0 }  people 12  tier settlers
t=70 min  stock { "wood": 50, "scrap": 30, "food": 40, "water": 8, "planks": 16, "fuel": 8, "metal": 0, "tools": 0, "medicine": 7, "components": 0 }  people 12  tier settlers
t=80 min  stock { "wood": 50, "scrap": 30, "food": 27, "water": 9, "planks": 16, "fuel": 8, "metal": 0, "tools": 0, "medicine": 7, "components": 0 }  people 12  tier settlers
t=90 min  stock { "wood": 52, "scrap": 30, "food": 30, "water": 9, "planks": 16, "fuel": 10, "metal": 0, "tools": 0, "medicine": 7, "components": 0 }  people 12  tier settlers
t=100 min  stock { "wood": 52, "scrap": 30, "food": 42, "water": 6, "planks": 16, "fuel": 10, "metal": 0, "tools": 0, "medicine": 7, "components": 0 }  people 12  tier settlers
t=110 min  stock { "wood": 54, "scrap": 30, "food": 24, "water": 8, "planks": 16, "fuel": 7, "metal": 0, "tools": 0, "medicine": 7, "components": 0 }  people 12  tier settlers
roles (working / walking / idle):
  builder x2  3% / 4% / 93%
  transporter x3  2% / 41% / 57%
  wood x3  4% / 15% / 81%
  scrap x2  0% / 6% / 94%
  food x2  2% / 16% / 82%
fields:
  food 160/160
  scrap 146/300
  wood 260/260
houses:
  house_10_16 residents 4 supplied true buffer 8
  house_14_16 residents 3 supplied true buffer 8
  shelter_8_14 residents 2 supplied true buffer 4
  shelter_9_10 residents 1 supplied true buffer 3
  shelter_9_14 residents 2 supplied true buffer 4
stations:
  herb_garden medicine: working 1%, no_operator 98%
  kiln fuel: working 4%, waiting_input 1%, no_operator 95%
  sawmill planks: working 2%, no_operator 98%
  well water: working 12%, no_operator 88%
settlers window 15-25 min: OK
M7 reference bot: 1/1 checks passed
```

## Reading the baseline (2026-12-08)
- Settlers: seeds 1-3 give 18, 18, 22 min (median 18) with the GDD value (6 people in supplied houses; M7's 5 reverted) and finite fields (wood 260 +40/day, scrap 300, food 160 +40/day; see `gather.fields`).
- The bot pins one operator per short station (jobs/staff), keeps a builder and two transporters first, **no longer buys the smelter blueprint** (M4-08 removed caravans and the bot has no village trading, so its smelter, tools and Engineers path is unmeasured until a bot that trades is written), claims farmland for the herb garden, builds a depot per section, steers the hero to the smelter/workshop while tools are short, upgrades one house to L2 when a tool exists, and un-sticks the hero when it stops moving (the worker grid is coarser than the hero's collision rectangles).
- Engineers (now 8 housed Settlers + supplied L2 house, owner decision): NOT reached in 120-150 min. After Settlers the smelter/workshop sites wait for planks: transport jobs for houses, stations and sites compete for 2-3 carriers over long routes, and the hero (about 80% of carrying) cannot withdraw inputs from storage for the smelter. Tried and rejected: build-first priority (froze supply and the economy), more transporters (starved the build plan), retiring shelters (shrinks the population cap). The Engineers time (target about 1.5 h) is unmeasured.
- Likely levers for a later pass (owner/design): hero storage withdrawal, a station-input priority category, shorter carrier routes (depot per section helps), transporter count in the People panel defaults.
- Bug found by the long runs and fixed: `SimJobRunner` assigned an untyped array to `worker.route` when the settlement changed under a travelling worker (script error); now `route.assign(...)`.

## Phase 3 re-run (2026-12-08): scattered nodes, Settlers make metal/tools, HQ storage per tier

Same command, seed 1, 120 simulated minutes, after Phase 3 (P1–P3). The bot was adapted only
where Phase 3 changed what a player does: its hero walks to the nearest live node of the kind it
wants (the starting trees now run out), skips a node it cannot reach, and keeps the crew's targets
low until the opening deposit is done (the HQ holds 80 at Survivors). It still staffs with the
legacy direct roles (wood/scrap/food/transporter/builder), not the new Gatherer/Maker/Auto jobs.

```
first_station: 1.2 min
first_claim: 5.2 min
settlers: 18.0 min
engineers: 38.0 min        (before Phase 3: not reached in 120 min)
people: 12, houses: 8, stations: 6, tier: engineers
carry share: hero 1464 / workers 656 (hero 69%)   (before: 79%)
t=40 min  metal 10, tools 15 (before: metal 0, tools 0 at every sample)
roles (working / walking / idle): builder x2 7/14/79 · transporter x3 6/50/43 · wood x3 9/20/71 · scrap x2 7/19/74 · food x2 3/14/83
stations: smelter working 5%, no_operator 81% · workshop working 6%, no_operator 89%
```

Gate mode (seeds 1-3, 30 min): Settlers [18.0, 18.0, 18.0], median 18.0 — inside 15-25.

Reading: the tool deadlock is gone (Settlers make metal and tools, Engineers arrive at 38 min).
People are still mostly idle in this bot because it pins legacy gather roles with low targets and
releases station operators once a product is stocked; the new Auto/Gatherer jobs and E3 (idle
people take waiting work) are exercised by `tests/phase3_tests.gd`, not by this bot. Measurements
of this bot only; desktop headless.

## M0-05 economy retune: before vs after (2026-12-09, seed 7, 120 simulated min, headless)
Changes: station cycles planks 24 s, fuel 24, metal 40, tools 48, medicine 40, farm 32, components 64, water 24; `workers.work_seconds` 1 to 6 (economy model, Changes tab). Owner-approved side changes: recipe-seconds validator ceiling 10 to 90 s; the reference bot's plan gains two extra wells and a farm (without them 1-2 houses stayed short of water and food).

| Measure | Before | After |
|---|---|---|
| Settlers minute (seed 7) | 18.0 | 20.0 |
| Settlers, gate median of seeds 1-3 | 16.0 ([16, 16, 28]) | 22.0 ([20, 22, 26]) |
| Engineers minute (seed 7) | 34.0 | **not reached in 120 min** |
| Hero carry share | 63% (1835 / 1035) | 85% (1426 / 241) |
| Gatherers idle (wood / scrap / food) | 78% / 91% / 86% | 74% / 91% / 91% |
| People, houses, stations at 120 min | 26, 8, 6 | 18, 6, 4 |
| Stock at 110 min (sum of 10 goods) | 220 | 156 |

Reading: Settlers stays inside the 15-25 min gate. Engineers is **not reached** by this bot after the retune (it stalls at Settlers with 6 houses; metal, tools and medicine stock are 0 at minute 110). The hero now carries 85% of everything, so the delegation promise (master 0f: one Gatherer fills storage in 4-5 days) is not met by this bot yet. Not tuned away: the Engineers 60-100 min target is M5-09 ("Bot reaches Engineers"), and the jobs rewrite in M1 changes who gathers. See STATUS "Found while working".

## M1-13 counts-only town (2026-12-09, `tests/r1_m1_run.gd`, seeds 1-3, 30 simulated minutes)
The new `mode = "counts"` of `scripts/tools/reference_bot.gd` plays only through job counts (`jobs count`: Makers = station spots plus one while a site waits, Haulers about 1 per 3 stations and houses, Gatherers = Camp slots, never more than a third of the crew each; everyone else stays Unassigned and gathers by cover), Camp placements beside the wood, scrap and food clusters, and the buildings a first town needs (sawmill, shelters, depot, well, houses, kiln) with their land claims. No per-person roles, pins, production targets or trading, and the hero stops gathering once the opening deposit is done (`hero_gathered_after_opening` = 0 on every seed; checked). The legacy per-person mode stays the default because it drives the pacing gate (`m7_report`) and the economy audit until M5-09.

| Seed | Settlers | First claim | People | Houses/shelters | Stations | Camps | Hero carry (after opening) / workers |
|---|---|---|---|---|---|---|---|
| 1 | not reached | none | 4 | 2 | 2 | 0 | 40 (0) / 182 |
| 2 | not reached | none | 4 | 2 | 2 | 0 | 40 (0) / 182 |
| 3 | not reached | none | 4 | 2 | 2 | 0 | 40 (0) / 180 |

**Section acceptance: NOT MET** (median not reached). On the original revision, stock stops at the default production targets (wood 28, scrap 22, food 10) and a land claim needs stock of 40/26/10 once the reserves are counted, so the town never claims, never reaches the Camp items of the plan and never gets more people. Not retuned. The first attempt had a bot flaw of my own (2 Makers and no Hauler out of 4 people) that was fixed before these numbers (Makers and Haulers capped at a third of the crew).

## M1-13 follow-up · Owner decision (a) (2026-12-09)

Godot 4.4.1 headless, `tests/r1_m1_run.gd`, 30 simulated minutes per seed. Gatherers and Unassigned continued gathering past the legacy production targets according to days of cover and free storage. Directed roles kept their targets. The bot's plan and commands were identical in both runs.

| Seed | Settlers before / after | First claim before / after | Workers gathered before / after | Hero gathered before / after |
|---|---|---|---|---|
| 1 | not reached / not reached | not reached / not reached | 182 / 200 | 40 / 40 |
| 2 | not reached / not reached | not reached / not reached | 182 / 212 | 40 / 40 |
| 3 | not reached / not reached | not reached / not reached | 180 / 213 | 40 / 40 |

Both runs ended with four people, two houses or shelters, two stations and zero Camps on each seed. Both runs passed 3/3 checks for zero hero gathering after the opening. The 30-minute Settlers acceptance remains unmet.

All three towns ended at 120/120 storage with 10 scrap. The first claim requires 26 scrap including the six-unit reserve. Ending wood/food was 45/16, 42/20 and 50/13 respectively. Water and planks accounted for the rest of storage. Before the owner-approved legacy staffing adjustment, the legacy bot passed its separate pacing gate with sorted Settlers times of 22.0, 24.0 and 26.0 minutes (median 24.0).

Legacy seed 7 reached Settlers at 18.0 minutes on the original head and 24.0 with option (a) alone. Giving the legacy bot directed staffing for its gatherer slots brought the measured time to 20.0 minutes. The economy audit still requires under 22.0 minutes.

After directed staffing, the full economy audit passed 21/21 and the legacy pacing gate passed with sorted times of 20.0, 20.0 and 22.0 minutes. The counts-only rerun reproduced all three results above.

## Stage 1 + 2 re-run (2026-12-18): days-of-use limits, houses-first claim saving, founders move in
Desktop headless Godot 4.4.1. New modes: `--mode=counts|balance|trade` (counts = PLAN_COUNTS + job counts; balance = only "Balance for me"; trade = balance + Trading post + one Ashforge route). Acceptance: `tests/run_gate.sh --accept` (`tests/stage1_run.gd`, 40 min). Idle is now people-weighted over the last in-game day, a Maker at a station that makes nothing counts as idle.

| mode | seed | first claim | Settlers | hero carry | idle last day / whole run |
|---|---|---|---|---|---|
| counts | 1 | 15.4 | 19.7 | 4% | 62% / 20% |
| counts | 2 | 16.1 | 19.7 | 4% | 41% / 22% |
| counts | 3 | 16.2 | 21.5 | 4% | 66% / 27% |
| balance | 1 | 13.5 | 20.1 | 4% | 59% / 22% |
| balance | 2 | 12.4 | 20.6 | 4% | 64% / 21% |
| balance | 3 | 12.6 | 20.4 | 4% | 56% / 18% |

Trade mode, 120 min: route at 32.9 / 34.6 / 33.2 min, Engineers 46.0 / not reached / 45.6; the Trader is idle 83–98% after 2–3 trips because storage is full and scrap never rises above the route's sell line (26).
Legacy gate mode: Settlers [10.69, 11.45, 13.19], median 11.4, outside 15–25 (FAIL). With founders' move-in switched off in a scratch run: [18.0, 18.0, 20.0]. Counts seed 2, `--counts-plan=legacy_order` vs `house_first`: Settlers 25.6 vs 19.7.
Carry share: hero 80% at the audit → 4% now (the hero no longer auto-deposits; workers haul).

## Stage 3 + playtest pass (2026-12-18): Ambitions, growth, two roads to Engineers, full-storage fix
Desktop headless Godot 4.4.1, after the Stage 3 merge and the playtest fixes (s3-integrate e6cb6b9). No device.

`tests/stage1_run.gd` (`run_gate.sh --accept`), 14/18:

| mode | seed | first claim | Settlers | hero carry | idle last day |
|---|---|---|---|---|---|
| counts | 1 | 15.4 | 20.0 | 5% | 35% |
| counts | 2 | 16.1 | 19.4 | 4% | 54% ✗ |
| counts | 3 | 16.2 | 21.2 | 4% | 50% ✗ |
| balance | 1 | 13.5 | 20.2 | 4% | 35% |
| balance | 2 | 12.4 | 20.5 | 4% | 72% ✗ |
| balance | 3 | 12.6 | 21.6 | 4% | 60% ✗ |

Trade mode, 120 min (`m7_report --mode=trade --minutes=120`, one seed per run): Engineers 45.6 / 44.3 / 47.8 min (target 60–100: missed, early; owner question logs/14 §6 Q9). Seed 1: first claim 13.5, Settlers 20.2, first route 34.1, clearing 34.9, 7 ambitions done, 26 people; gatherer idle 88% on the last day (top reason "no route"), 80 trades, 761 coins.
Legacy gate mode: Settlers [10.51, 10.94, 13.40], median 10.9, outside 15–25 (FAIL, unchanged cause: founders move in; logs/14 §6 Q10).
The full-storage fix (people carry an unstorable load to a site that needs it) left Settlers unchanged on every seed.
