> **Superseded (2026-12-08)** by [`../design/outpost_pack/OUTPOST_MASTER.md`](../design/outpost_pack/OUTPOST_MASTER.md) and [`../logs/13_R1_EXECUTION_PLAN.md`](../logs/13_R1_EXECUTION_PLAN.md) where they disagree. Keep this file for history and detail only.

# Economy, balance and invariants

## Current rule (2026-12-08)
Where this file disagrees with the list below, the list wins (details in `design/outpost_pack/OUTPOST_MASTER.md`).
- **Population cap removed** (master §2 Growth, §4.3): beds in supplied houses are the only limit; no replacement cap.
- **Caravans removed** (master §2, §4.9): trade is by villages, Traders and routes; blueprints come from fragments and finds.
- **Fishery removed** (master §2 Building placement): food comes from gathering and farms.
- **Lamp posts removed; night is cosmetic** (master §2 Night, §4.1): nobody sleeps, output per day is unchanged.
- **Five jobs** (master §4.2): Gatherer, Hauler, Maker, Trader, Guard, plus an optional pin; unassigned people help where stock is lowest.
- **Gathering targets** (M1-13 follow-up, 2026-12-09): Gatherers and Unassigned pick by days of cover where fields and storage are available. Legacy production targets apply to directed wood, scrap and food assignments.
- **Year ~46 min** (master §4.1): seasons of 6/6/5/6 days of 2 minutes; winter about 12 minutes and needs fuel.
- **Shortage stops growth, the tier stays** (master §4.3): an unsupplied house keeps its tier and takes no newcomers.
- **Calm rules C1–C7** (master §1.1): danger never enters your land; losses are small; no countdowns or spoilage; every number has a person carrying it; one change then watch; a session closes a loop; facts, never nagging.
- **No spoilage, ever** (proposal I11, accepted into R1): goods never expire.

All numeric values are **provisional**. **The table below is the v0.20 baseline (historical: gold and the market were removed in Phase 2 M1; claims now cost goods). Current values: the Phase sections at the end and `data/*.json`.** Source of tunable numbers: [data/balance.json](../data/balance.json). Some limits/defaults live in the subsystem scripts; inspect actual source before changing.

| System | Current defaults |
|---|---|
| Player | HP 100, emergency retreat 20, speed 5m/s, bag 20 |
| Gathering | radius 2m, up to 3 distinct nodes, 1 unit each / 0.75s, stationary threshold .15m/s |
| Shared stock | start 12 wood / 8 scrap / 6 food, capacity 80, reserve 10/6/4 |
| Cache | cache cap 40 physical units (no gold or treasury since Phase 2 M1) |
| Workforce | 3 starting, 6 max living; 3.5m/s, 8 cargo, 1 unit/1s; recruit 6 food + 4 wood |
| Initial production targets | wood 28, scrap 22, food 10; leaves standard backpack space |
| Market | wood buy/sell 3/2, scrap 4/3, food 3/2; 10 units each side/kind; +5 each claim capped at 10 |
| Melee | range 2.4m, arc 110°, damage 20, interval .55s |
| Ranged | range 5.2m, arc 70°, damage 24, interval .8s, mag 6 + 18 reserve; 2 scrap → 3 rounds, 1 round/attack |
| Hauler | bag 32, speed 4.2m/s, reserve 9; HQ locker 24 rounds |
| Depot | 12W+6S, +40 shared storage; south district adds another 20 |
| Workshop / guard | 14W+10S / 10W+10S |
| Claim | 30W+20S+10G; adjacent and opening gate |
| Demolition | 50% refund floored by resource; no overflow |
| Tool / logistics | each 10W+8S; respective work interval ×0.75 |
| Hauler / ranged / armor / guard training | 8W+6S / 6W+12S / 4W+10S / 8W+8S |
| Armor / guard training | damage taken ×0.75; guard radius 6→9m |
| Walkers | HP40, speed2.2m/s, range1.35, damage12, windup .65s, recovery .9s; 3 nest enemies |
| Raids | land 2/4/6; 3/4/5 units; 4s warning, 8s pressure limit, 36s max; rewards scrap6+wood4 / scrap8+wood6 / scrap10+wood8 |
| Repair / treatment | 2 wood or scrap per 5 missing gate HP; treatment 3 food or 5 wood |
| Field rewards | supply 6W+4S; rescue 4 food cost; trader 5 food→4 scrap (value return ≤ 85%); patrol 5 scrap; training reward 8 wood once |
| Policy | disabled; keep W20/S14/F8; manual repair and withdrawal; 1s cadence |
| Safe speed | 1/2/4× worker steps; objective 45s stall /120s max |

## Regions (row= north to south)
| NW Timber reserve | N Watch ridge | NE Training grounds |
|---|---|---|
| new wood cluster | northern guard posts +2m | one finite practice reward |
| W Woodland | Center HQ | E Scrapyard |
| wood worker interval ×0.85 | starting territory | scrap worker interval ×0.85 |
| SW Farmland | S Warehouse district | SE Salvage yard |
| food worker interval ×0.85 | southern depot +20 storage | new scrap cluster |

## Conservation contract
Nonnegative integer quantities; one owner per unit. Source/sink operations explicitly cost or yield materials. Shared physical storage means sum of wood/scrap/food ≤ capacity, separate treasury. Partial deposit retains remainder. Costs and reward capacity/reserve checks before mutation; invalid transaction leaves snapshots identical. No duplicated deposit objectives or rewards. Trade quotas only refresh via new claim, never reopening/waiting. Gold recovery must never create free transferable money. Keep reserves intact even after accepted losses. Capacity reduction and refund validated together; no inventory destruction. Worker cargo survives reassignment, path failure and invalidated dropoff; casualty handling is explicit and bound by risk resolution. In-flight cargo considered by targets and policy purchases. Ammo pool exact conservation except actual recipes and attacks; cannot shrink loadout below contents.

## Strategic evaluation
Tools vs logistics share price but accelerate different roles. Recruits trade investment for productivity; guards compete with productive jobs. Hauler trades speed/ammo for cargo; ranged trades convenience for scrap. Location of depots changes trip distance. Region specialization changes future value. P7–P11 verified 240 seeded model scenarios, 60 each for tool/logistics/recruitment/hauler openings reaching first claim; this proves reachability under fixtures, not equality or fun. Full live demo journey independently starts with original stock and physical gathering. Do not tune by making every option identical or forcing upkeep. Measure actual time to first deposit/depot/claim, trips, saturation, target attainment, combat choices and recovery. Never change approved safety bounds without owner review.


## Phase 1 Milestone A: `clock` config (data/balance.json)
`fixed_step` 0.1 s, `day_seconds` 60, `days_per_season` 3, `seasons` [spring, summer, autumn, winter], `default_difficulty` relaxed, `speeds` [1,2,4,8,16], `max_steps_per_frame` 48. Validated by `balance_config.gd` (`validate_clock`). No economy numbers changed; worker timing now advances in whole 0.1 s steps (previously real frame deltas), so very short intervals quantize to 0.1 s.


## Phase 1 C0: per-holder storage
Capacity is now the sum of holders: HQ `economy.storage_capacity` plus each depot's capacity (`buildings.depot.extra_storage`, +20 in the warehouse district). Totals and reserves behave as before; what changed is where goods physically sit. A full HQ no longer accepts hero deposits even if a depot has room: walk the cargo to the depot. No numbers changed.

## Phase 2 M1 changes (provisional values, tuned in M7)
- Content now lives in `data/*.json` (goods, recipes, buildings, tiers, roles, caravans), validated by `scripts/core/content.gd` at load. Claim cost: wood 30, scrap 20, food 6 (GDD planks arrive with the Sawmill in M2). Depot wood 12 + scrap 6, guard post wood 10 + scrap 10, workshop wood 14 + scrap 10. *[historical: superseded by "Current rule (2026-12-08)" above]*
- Leftover gold in v7 saves is dropped by the v8 migration (owner-approved loss); new goods start at zero.
- Raids still expose and can only take wood/scrap/food (v0.20 behaviour kept for Phase 2).

## Phase 2 M2 (provisional, tuned in M7)
- Recipes (data/recipes.json): planks 2 wood→1 (3 s), fuel 2 wood→1 (3 s), metal 2 scrap+1 fuel→1 (5 s), tools 1 planks+1 metal→1 (6 s), medicine 2 water→1 (5 s), farm 1 water→2 food (4 s), components 2 metal+1 scrap→1 (8 s), ammo 2 scrap→3 rounds (2 s), well →1 water (3 s), fishery →1 food (4 s). Work is a short action; there are no production timers. *[historical: superseded by "Current rule (2026-12-08)" above]*
- Operator min tier by recipe: survivors (planks, ammo, water, fish), settlers (fuel, medicine, farm), engineers (metal, tools, components). NPC operators below the tier are never assigned and do not count; the hero can run any station. Everyone is a Survivor until houses/tiers arrive in M3, so Settlers/Engineers stations are hero-run (or via test-set tiers) until then.
- Levels: L2/L3 add operator spots (1→2→3), bigger buffers, warehouse capacity 40→80→140, hut storage 20→30→40. Upgrade costs are in the building data. Demolition refunds 50% of the cost of every level built.

## Phase 2 M3 (provisional, tuned in M7)
- Beds: shelter 2, house 4 per level. Daily supplies (data/tiers.json): shelter 2 food; house L1 4 food + 2 water; L2 + 1 tools + 1 medicine; L3 + 1 component. Buffer = 2 days. Population cap = beds + 2 (technical 12). One wanderer per day at most.
- Milestones: Settlers 6 people in supplied L1+ houses; Engineers 10 such people + workshop blueprint + supplied L2 house. Traits: strong +4 carry, quick +10% speed, handy +10% build/operate, green thumb +15% farm/herb garden, specialist +10% after 200 actions.

## Phase 2 M4 (provisional, tuned in M7)
- Day 120 s = 90 s daylight + 30 s night; year 11 days (3/3/2/3). Summer +15% gathering, autumn +25% farm output, winter -30% food gathering and -15% building speed, winter +1 fuel per house per day. Lamp fuel buffer 2, one fuel per night, radius 6/8/10 m by level. *[historical: superseded by "Current rule (2026-12-08)" above]*

## Phase 2 M5 (provisional, tuned in M7)
- Paths: dirt at 40 walks (+10%), worn at 160 (+20%), paved +30% (2 planks + 1 scrap, 2 work units). NPC backpacks 8/12/16/24: 12 = 2 planks + 2 scrap, 16 = 3 planks + 1 tools (Settlers), 24 = 4 planks + 2 metal + 1 tools (Engineers); hero backpacks I-III cost the same and add +8/+16/+28 slots.


## Phase 3 (2026-12-08)
Review that led to these changes: `logs/10_GAMEPLAN.md` §3 (tool deadlock at Settlers, flat economy after ~30 min, workers 80–95% idle, hero carrying 79%).
- **E1** metal and tools recipes: `min_tier` settlers (was engineers). Components stay Engineers. Breaks the loop "Engineers need an L2 house, an L2 house needs tools, tools need Engineers".
- **E3** Gatherers and Makers (new jobs) carry a waiting delivery when their own work has none; Makers leave a station that cannot work when there is building or carrying to do (checked once a second).
- **E4** hero `{"cmd":"hero","action":"fetch"}` at HQ/warehouse: takes station shortfalls out of that holder (reserve respected, backpack room), kept in the backpack at the pad (`sim.hero_fetch`), handed over at the station. Not saved: after a reload those goods are ordinary backpack cargo.
- **E6** HQ storage `economy.hq_tier_bonus`: +40 at Settlers, +40 at Engineers (80 → 120 → 160). Never shrinks; applied on the tier event and before holder stock is restored from a save.
- **Resource nodes** (`gather.nodes`): reach 2.6 m; wood start 20 / node 10 / a cut tree is gone and a new one sprouts in the forest after 3 days (`regrow_days`; the three starting trees regrow in place); scrap start 20 / node 8 / 3 new piles a day in the scrap regions, cap 34, never regrows; food start 15 / node 6 / refills after 2 days. Per-region counts are in `sim_fields.gd` `SECTION_MIX` (forest 30 trees, scrap regions 18 piles, farmland 10 on its outer half + woodland 2 bushes). Totals at a new game: about 60+300 wood, 60+144 scrap, 45+72 food.
- E5 (caravan prices) and E8 (this table) only documented; no numbers changed. *[historical: superseded by "Current rule (2026-12-08)" above]*

## Warehouse and Drop point (2026-12-22)
| Building | Size | L1 | L2 | L3 |
|---|---|---|---|---|
| Warehouse | 2×3 | 30 wood + 16 scrap, holds 200 | 16 planks + 12 scrap, holds 350 | 20 planks + 8 metal, holds 500 |
| Drop point | 1×1 | 8 wood + 4 scrap, holds 40 | 4 planks + 4 scrap, holds 50 | 6 planks + 2 metal, holds 60 |

A Drop point's cart leaves 3 s after goods arrive (at once when full), carries everything there, walks at worker speed and prefers the nearest Warehouse with room, then the nearest Depot or HQ. Both kinds count towards the shared storage limit. The Depot is unchanged (40/80/140). Capacity per good spent is better than the Depot's; pacing was not measured with the long bot runs.

## Self-running machines and a slower hero (2026-12-22)
`auto` in `buildings.json` is the share of one Maker a machine works by itself: none at level 1, 0.5 at level 2, 1.0 at level 3 (16 machines). People and the hero add to it. The demand figures count a self-running machine's inputs. Balance for me gives a level 1 machine all its Makers, level 2 one, level 3 none, and about one Hauler per five places that need deliveries.

Hero: `player.move_speed` 5 → 4.4 m/s, `gather.swing_seconds` 0.75 → 1.0 s. With the better tool 0.75 s; with tool and Fieldcraft II 0.625 s and 5.0 m/s. People still walk 3.5 m/s.

Drop point times through the real Deposit button, bag of 20 (desktop, simulated seconds): Warehouse 6 m away 5.9 s, 28 m away 14.2 s; 3 s of it is the cart waiting for more goods.

## Comforts (2026-12-22)
`tiers.json` `house_comforts`: Bread 2 per House a day, +10% work; Clothes 1 per House every 3 days, +10% work. A House stores two helpings. One Maker at a level 1 Bakery makes about 6.7 Bread in a 120 s day (three Houses) from 6.7 food and 3.3 fuel; one Maker at a Tailor makes 2.5 Clothes a day (seven Houses).

## Feast and machine choices (2026-12-22)
`tiers.json` `feast`, 3 days. Units needed = living people / "people", rounded up.

| Dish | People per unit | Bonus |
|---|---|---|
| Bread | 2 | 5% |
| Fuel | 4 | 4% |
| Cloth | 4 | 5% |
| Medicine | 4 | 5% |
| Clothes | 6 | 8% |
| Components | 6 | 8% |

`buildings.json` `specials`: Fast speed ×1.5; Thrifty every 3rd batch free (a third less input); Alone ×2 on the machine's own rate (level 2: 0.5 → 1.0, level 3: 1.0 → 2.0).

Paper figures, not measured in play: a full feast gives back about 0.7 of the work it cost when people run every machine by hand, and about 2.4 times when level 3 machines make the goods. So it is meant to pay once production runs by itself.

A feast and home comforts now also speed up a machine whose places are all taken (before, a level 1 machine with its one Maker gained nothing from comforts). Traits still only fill the places. `econ_tests` and the bots use neither feasts nor choices.

## Orders and skills (2026-12-22)
`trade.json` `orders`: goods worth 80 / 140 / 200 and 1 / 2 / 3 gifts for Known / Friendly / Trusted, +10 worth per finished order up to +200; 2–30 units a line; pay 1.5 × value; friendship 0.6 × worth; another order every 3 days.

`skills.json` xp for levels 1–4: Make 100 / 600 / 3,500 / 16,000 · Gather 150 / 800 / 2,600 / 6,500 · Fight 30 / 110 / 200 / 340 (all nests cleared is level 4) · Trade 60 / 600 / 2,400 / 9,000. Prices are in the same file.

New recipes: Steel (2 metal + 1 fuel), Steel components (1 steel + 2 scrap → 2), Furniture (3 planks + 1 cloth), Slow burn (3 wood → 2 fuel), Scrap melt (4 scrap → 1 metal), Herb broth (2 water + 2 food → 2 medicine).

The reference bot can now accept orders and learn skills: `tests/m7_report.gd -- --seed=1 --minutes=180 --orders`. It is off by default, so older numbers stay comparable. Two seeds (1 and 3), 180 game minutes: level 2 at 31–54 min in every tree, level 3 at 71–87 min for Make, Gather and Trade, level 4 at 149–165 min for Trade and 177 min for Make in one run (Gather stays at 3). 23 and 27 orders, 13 and 15 skills. Gifts pile up (49 and 63 unspent), furniture was made in one run, steel in none. This is a bot, not a player.

## Trips (2026-12-22)
`data/trips.json`. Strength is 3 per Guard (4 with Drill); 1.25 × the danger is safe, equal or more wins with half the group hurt.

| Place | Nests cleared | Danger | Away | Provisions | Find |
|---|---|---|---|---|---|
| Bus yard | 0 | 5 | 60 s | 6 food | 1 Motor, 10 coins |
| Glass farm | 1 | 8 | 90 s | 4 bread, 2 medicine | 1 Solar roof, 20 coins |
| Print works | 2 | 11 | 120 s | 6 bread, 2 medicine, 4 fuel | 1 Fine gauge, 30 coins |
| Rail tunnel | 3 | 15 | 150 s | 8 bread, 4 medicine, 2 tools | 1 Motor, 1 Fine gauge, 50 coins |
| Power dam | 4 | 18 | 180 s | 10 bread, 5 medicine, 3 clothes, 2 components | 2 Solar roofs, 1 Motor, 80 coins |

Fight experience is 5 per point of danger met. First values: no bot sends trips or fits parts, so their pace and strength in play are not measured.

## After the owner's first run (2026-12-22, replaces the values below where they differ)
- **Rhythm** (`data/combat.json` raids): wave first at 720 s, every 600 s give or take 90, warning 90 s. Points 5 + 0.9 per minute + 0.03 per minute squared after the first, luck 20% either way, at most 20 at once. Bands: first about 270 s, then every 100 to 230 s, 1 to 3 attackers, 1 coin each, building damage x0.35.
- **Hands** (`Balance`): one Maker first, then one Hauler, at most four in ten gather while machines wait for people, spare people fill the second and third place at machines. Machine places 2/3/4 by level. Auto jobs share out again every minute.
- **Stock:** raw goods share of storage wood 26%, scrap 18%, food 16%, together 55%; made goods stop at a share of storage (`jobs.stock_share`), so a bigger store keeps machines going longer. Recipes of 12 s and more take 28% less time.
- **Bot runs (desktop, headless, 34 minutes):** defended seed 3 lost 2 buildings in three waves (6, 15 and 38 points). Living from trade: seed 2 paid off every wave for 364 coins and lost nothing, seed 1 spent 183 coins and lost 1 building. Nobody died. A bot is not a person: the pace in the hand is for the owner to judge.

## Scarce resources and attacks (2026-12-22)
- HQ holds 90 (+30 per town tier), Depot 40/70/110, Warehouse 140/240/360. Start: wood 14, scrap 10, food 10, planks 2, fuel 1, metal 1. Reserves unchanged (10/6/4). A claim costs 24 wood, 14 scrap, 6 food and grows.
- Raw goods have a share of storage (`jobs.raw_share`: wood 36%, scrap 24%, food 20%, together 80%; a quarter more when something needs it), so people never fill it with one good.
- Machines work twice as fast as before; the hero swings every 1.15 s.
- Attack strength in points: 3 + 0.8 per minute + 0.035 per minute squared after the first (`data/combat.json` raids). A win pays 1 coin per point.
- **Bot runs, defended town (desktop, seeds 1-7 and 9, 20-30 min):** 8-14 people at the end, 0 to 9 buildings lost, nobody dead for good. A small shift in where attackers walk in changes one seed from 0 to 7 lost buildings. In several runs the bot stays at 8 people; no human has played it yet.

## Lands of a run (2026-12-22)
`data/land.json`: regions, special places and arrivals. Outer land: 6-12 forest, 4-9 scrap, 4-8 farm, 4-9 open sections. While owned: a metal vein gives 1 metal for 8 goods gathered there; farms, flax and herbs on black soil and quarries at a stone outcrop work 30% faster; village orders pay 25% more with the crossroads; Guards cost 25% less with the soldiers' camp (and one Shooter joins); building on old foundations costs 25% less. Found once: bunker (a gun, 12 ammo), truck (12 planks, 5 metal, 2 tools), purse (60 coins), clinic (6 medicine, 5 cloth). First values, no run has been played or simulated with them.

## Second run round (2026-12-23, replaces the values above where they differ)
- **Nodes:** units wood 4, scrap 3, food 3 (were 8/6/5); wood and food grow again after about 2 days (8 quarters of a day, two either way), outer scrap too; home scrap 6 piles a day in four parts, at most 26. Beside HQ two trees, two piles and three bushes more than the land gives. The hero's swing 0.65 s, one node each (Long arms: two).
- **Wave:** first and every 750 s give or take 150, never above 900. "Bring them now" pays a flat 30 coins.
- **Machines:** auto 0 / 1 / 2 / 3.5 / 5, places 2 to 6, buffers up to 30. Level 4: 14 bricks, 8 metal, 3 tools. Level 5: 20 bricks, 6 components, 6 tools. Warehouse 560 and 860, Depot 170 and 260, Camp 4 and 5 people.
- First values: two bot runs only (lands 3 and 7, 38 and 32 minutes: 18 and 22 people, both waves survived). How much one person gathers by hand is not measured.
- **Veins** (`sim_fields.gd` `_scatter`): the amount per land is unchanged, only how it lies: with 3 or more to place about 38% veins, 17% clumps, 20% big ones, the rest single. The home scrap of a day comes in two parts of 3. Starting backpack 30 (was 20), so that one vein does not fill it.
- Bot runs with veins: lands 3 and 7, 22 and 27 minutes, 18 people each, one wave each survived.
- **Trade:** ebb per good 20% either way (4 to 6 days) and 10% per village (`data/trade.json` `ebb`), whole range still 0.5 to 1.5. Coins per unit in 40-minute runs of three seeds: any 1.8-2.1, fair 2.9-3.0, good only 4.3-4.4, for about the same number sold; so "Good only" is the best choice in the long run and may need a price in speed. Keeps 15 raw or 4 other goods, buys up to 30 or 10, never spends the last 20 coins.

## Attack strength by growth (2026-12-23, replaces base 9.5 / 0.8 / 0.02)
- `data/combat.json` "raids": 5 + 0.35 per minute after minute 12.5 + 2.2 per land beyond the first + 0.15 per land squared + 4 per land claimed just now, fading to 0 in 360 s; luck 20% either way. At minute 25: one land 9.4, seven lands 28, right after three claims 37 (at minute 21).
- Small groups: one more attacker per 3 lands (at most 3 more), 5% sooner per land, one 30 s after a claim.
- Four bot runs of 26 minutes (seeds 2 to 5, few lands): waves of 8 to 16, all won, no building lost. No bot expands fast, so the punishment for that is reckoned, not played.
- Cannon tower now takes one cell (was four). The first land has room for about a Sawmill, a Kiln, a Well, a Depot and two Shelters inside the edge.

## Two swings, softer blows, new infected (2026-12-23)
- **Gathering:** `gather.swings` 2 (1 with Sharp axe: 8 planks, 3 metal). 0.65 s from swing to swing as before.
- **Hero's weapons, before to now:** fists 7 to 5, machete 16 to 11, spear 22 to 15, war hammer 48 to 33, shotgun 26 to 18, rifle 34 to 24, long rifle 95 to 66, empty gun 9 to 7. `hero.cleave` 0.6 for everybody but the one aimed at. Guards' factors went up so that their hits stayed the same (Shooter 0.86, Tank 0.88, Ranger 1.07, Breaker 1.6, Medic 0.58).
- **New infected** (health / damage / points / from minute): Shield bearer 72/12/3/10, Burster 30/26/2/9 (circle 1.9 m, fuse 0.8 s), Howler 46/6/3/13 (6 m, 6 s, walk x1.35, wind-up x0.75). Rammer 560/38 (9 m at 9.5 m/s, dazed 2.8 s, x1.6), Brood mother 600/28. Bosses speed up below 35% health.

## Product lines, lands, people (2026-12-23)
- `workers.work_seconds` 6 to 9 (11 was tried: towns were about five minutes behind). Trained gathering factor 1.75. Land bonus 0.25 per land, at most 1.0 (was 0.10, 0.60).
- `data/recipes.json`: `line` = the level that opens a further line; `replaces` = a better way for a line. Scrap melt 4 scrap + 1 fuel to 2 metal in 22 s, broth 3 water to 2 medicine in 22 s.
- Bag: `bag` cost in the Workshop's levels 1 to 3.
- Traits in `data/land.json` `traits`: units x2 (old trees, heaps, orchard), regrow x2, find 12% metal or 8% medicine, fertile x1.3, wide 0.85 of the building price, stores +40, ridge x1.25 tower reach.
- Three bot runs of 30 minutes (lands 1, 4, 6, defend), before / now: people 23, 22, 18 / 18, 22, 18; six waves, all won, nothing lost; hero knocked out once now, never before. One Sawmill was enough in two runs; the third built a second one at about minute 25 although the first was without a Maker 38% of the time.

## Steady supply (2026-12-23)
- `data/recipes.json` `alone` = what the line is worth without anybody at levels 1 to 5: 1, 2, 4, 6.5, 10 (flax 2, 3, 5, 8, 12), 10 s of work. New lines `wood_yard`, `scrap_yard`. Planks 3 wood to 2 in 12 s (was 2 to 1 in 9 s).
- Lumber Yard 20 planks + 20 scrap, Scrap Yard 20 planks + 20 wood (never scrap). At most 60% of the people gather while machines have work.

## Bigger valley, deeper skills, late game (2026-12-23)
- `balance.json` `start_pace` 0.75 / 0.75 / 0.85. `expansion.rim`: x1.5 + 6 bricks, 2 tools; x2 + 10 bricks, 4 tools, 6 metal. `combat.json`: rim land counts 1.5 / 2.2, a fresh claim 2 / 3. `nests.json` `rim`: share 0.7, health x1.25 / 1.5, damage x1.2 / 1.4.
- `skills.json`: level prices x2.3, 2.1, 2.0, 1.8 for rows 1 to 4; endless +5%, x1.35. All levels together about 160,000 in goods value (was about 6,700) without the endless ones.
- `trade.json` `tired`: half_days 2, at 0.45, low 0.35. Village levels at 600 / 1800 / 4500 coins. Reckoned, not played: two plain goods 100 to 235 coins a day, six different ones about 450 to 500.
- `tiers.json` `house_comforts`: bread 10, clothes 10, components 8, furniture 8, medicine 7, cloth 7 percent.
- Machine levels 6 to 8: speed 1.25 / 1.55 / 1.9 of level 5; 24 / 30 / 36 bricks, 4 / 8 / 14 steel, then tools or components.

### Trade roads, floors and dearer skills (2026-12-23)
- `trade.json` `roads`, by skulls 1/2/3: pay 1 / 1.5 / 2.2; a camp every 280-520 / 200-380 / 140-280 s of use (first after at least 200 s); 2-3 / 3-5 / 4-6 raiders, up to 2 more with clears and 3 more while they sit; 5 / 10 / 18 coins a raider. Reckoned, not played.
- Since 2026-12-30 the time until the next camp runs slower by the part of the road that towers watch (reach + 4 m), and stands still when all is watched.
- `skills.json` `dearer` 1.05 per level owned: 14 levels double every price, 47 make it ten times.
- Floor without a choice: 15 raw, 4 other goods, now also for accepted orders.

## Hauling, kinds and people (2026-12-24, replaces the values above where they differ)
- Upgrade of a kind: 1, 2, 2.2, 2.5 times the single price by level. Copies: machine 1.6, home 1.35, storage 1.2, camp 1.3, trading post, barracks and armoury 1.5 times the last (`balance.json` `by_kind`).
- Machine input rooms doubled (limit of the content check 120). A trip serves up to four places.
- A machine alone works like half a Maker from level 1. Job skills `g_crew`, `w_haul`, `m_crew`, `t_pack`. Haulers and Gatherers carry 8 to 50, Makers count like up to 5.
- Reckoned and seen in bot runs of 12 minutes only; late runs are not measured.

## New fights (2026-12-24, `data/combat.json`)
- **Jump at the end of a blow** (`lunge`, metres): Walker 1.2, Runner 1.4 (and 4.6 m/s instead of 3.5), Brute 1.5, Looter 1.0, Shield bearer 1.1, Howler 0.8, Brood mother 1.6.
- **Aim ahead** (`lead`, part of the way he will walk until then): Spitter and Rammer 0.7, Leaper 0.9, Dragger 0.85.
- **Puddles** (`stays` seconds, `burn` twice a second): Spitter 4 s and 4 damage, Spewer 4 s and 5.
- **Rings:** Spitter 1.6 m, Spewer 1.9, Rammer 1.5, Crusher 3.4 and in turn 2.9 to 5.8.
- **New** (health / damage / points / from minute): Stomper 88/18/3/11 (ring 3.0 m), Leaper 36/13/2/10 (ring 1.5 m), Dragger 60/8/3/16 (6 m far).
- **Whom they go for** (constants in `sim_combat.gd`): angry for 4 s after a hit, gives up after 2.4 s without coming nearer, does not look at them again for 6 s, a nest follows 12 m out of its place, three at once on the hero.
- `raids.packs` replaces `weight` of each kind. A wave costs as many points as before.

## Squads (2026-12-24, `data/squads.json`)
- A Guard takes 2 bread or 4 food. At most 6 in a squad, 1 squad (`slots`, plus the skill `c_squads`).
- **How it would end:** root of (damage a second x health) of the Guards over that of the nest. From 1.5 Safe, from 0.85 Risky. An infected counts with 0.6 of its damage, a boss with 1.4. Reckoned, never tried.
- They turn back at 34% of the health they left with. Stripes after 1, 3 and 6 won fights, 10% each.

## Tiers, Masters, marks (2026-12-24, all figures reckoned, none tried)
- `tiers.json`: `work` 0 / 0.25 / 0.6 / 1.0 on top of a person's own work, added to trait, routine and home. **This makes a town of Settlers and later faster than all bot runs so far.**
- `masters.json`: +30% pace. `combat.json` `marks`: 1.4x damage for 5 steel + 5 tools, 1.9x for 10 steel + 10 components. Hard plates take 62% off (Steel plates 50%).
- `skills.json`: 14 new skills. They count for the rising price like all others.
- Shell breaker and the walls and towers of the Engineer skills count for everything the town has, at once.

## The Warden (2026-12-24, `data/warden.json`, all reckoned)
- 6000 health, 40 damage. Shell: a fifth goes through, heals 15 a second, 3 heavy blows at least 0.5 s apart, open for 12 s.
- Holes: 7.5 m left and right, one infected of level 3 every 5 s each, at most 8. Somebody within 1.9 m keeps one shut.
- Wakes at 7 m. Whole again 6 s after everybody has left.

## Saltmarsh and powder (2026-12-24, `data/cities.json`, all reckoned, none tried)
- **Founding takes** 3 Pioneers, 20 wood, 16 scrap, 40 planks, 6 tools, 4 steel, 16 food, 8 water, 12 bread, 3 clothes, 5 fuel. All of it stands in the new city's stores.
- **Books:** a page every 10 s, averages over 3 days, whole units, never more than the stores hold.
- **Convoy:** 40 units a load (+ the skill `p_cart`), 3 m/s on the road, 8 s in the gorge, 6 s standing at HQ, 30 s on the other side. It leaves with at least 8. It stops sending a good once the other city has a sixth of its storage of it, at least 40.
- **What the cart does by itself (2026-12-28, reckoned, not tried):** a city wants 3 days of use of a good, at most a sixth of its stores (at least 40), plus what is being built and kept safe. It gives what lies above that; of a good it does not make it keeps at least 40. Of every made good the other does not make it gets at least 10 (a 40th of its stores) while a quarter of them is open, from a city that makes it or has more than a sixth of its stores of it. A tenth always stays open.
- **Salted fish (2026-12-28, reckoned, not tried):** Salt pan 1 salt in 10 s, by itself worth 2 / 4 / 7 / 11 / 16 people (24 a day at level 1). Fish house 4 salt -> 2 fish in 18 s. One fish fills three places of food or bread: a House of level 1 eats 4 food and 2 bread a day, or 2 fish. One Salt pan of level 1 feeds about 6 such Houses, one of level 5 about 48. Values: salt 2, fish 10.
- **The city you are not in grows (2026-12-28):** one thing a day; 4 food for a person, three days of food left; prices as on the buttons; 20 of everything (the number of "What stays") are left.
- **Powder:** 2 sulphur + 1 fuel make 2 powder in 16 s of work. A Sulphur pit runs by itself: 1 sulphur in 10 s of work.
- **Grenades** (`combat.json` `launcher`): 62 damage in 2.3 m, reach 8 m, 1 powder a throw, 1.8 s from throw to throw. **Mortar tower:** 120 / 170 / 240 damage every 5.0 / 4.6 / 4.2 s, reach 17 / 19 / 21 m, not closer than 4 m.
- **Mines** (`combat.json` `powder.mine`): 130 damage in 2.6 m, one laid every 6 quiet seconds for 1 powder, as long as more than 6 powder are left.

## Softer prices, more scrap, one stock (2026-12-26)
- **Next building of a kind:** machines ×1.2 each (was 1.6), houses ×1.08 (1.35), stores and Camps ×1.1 (1.2 / 1.3), market, Barracks, Armoury ×1.2 (1.5). Never more than ×3 the base price (`by_kind.most`, was no end).

| | 1st | 4th was | 4th now | 7th was | 7th now |
|---|---|---|---|---|---|
| Sawmill | 12 wood, 8 scrap | 50, 33 | 21, 14 | 202, 135 | 36, 24 |
| House | 4 wood, 8 planks | 10, 20 | 6, 11 | 25, 49 | 7, 13 |
| Smelter | 12 scrap, 8 planks | 50, 33 | 21, 14 | 202, 135 | 36, 24 |

- **Upgrades:** `by_kind.raise` 1 / 1.25 / 1.4 / 1.5 (was 1 / 2 / 2.2 / 2.5).
- **Skills:** each learned skill makes the next 1% dearer (was 5%), at most 40% in all (`dearer_most`). In every skill price, what is above 12 of a good was halved. Endless skills ×1.2 a step (was 1.35).
- **Scrap:** more heaps lie about as the town grows: from 6 people on, 0.34 more a time and half a heap more in all for each person.
- **Room:** Drop points no longer add to storage (they held 40 / 50 / 60). In an older game the total shrinks by that much; what does not fit then waits in the cache.

- **2026-12-26, yards** (owner: "bump the numbers of scrap yard and lumber yards they are very slow"): `wood_yard` and `scrap_yard` `alone` = 2, 4, 7, 11, 16 (were 1, 2, 4, 6.5, 10). Prices, the 85% start pace, the 50% for the right land and the further speed of levels 6 to 8 did not change.

- **2026-12-27, floor and ceiling** (owner: "50 floor and 200 ceiling ... the game calculates this as a %"): `jobs.raw_share` and `jobs.stock_share` are now weights. The goods a town uses share 80 % of the storage by them; no good gets more than its old share, and most get less as soon as the weights add up to more than 0.8 (they did to 1.59 with everything). In a small store a ceiling is never below the price of the dearest building that can be put up, up to a fifth of the store. With 2,000 storage and 11 goods: wood 90 / 362, planks 49 / 195, metal 35 / 139, tools 17 / 70.
- **2026-12-27, the wagon:** load 100 (was 40) and 25 more a level of the Trading post at home, 5 m/s (was 3), 10 s in the other town (was 30). Round trip 64 s instead of 106 s over 81 m; at least 186 goods a day each way instead of 45.
- **The maths of all chains and ways to play:** `python3 tools/balance/chains.py`, results in [19](19_EVERY_RUN_ITS_OWN.md) §10.

- **2026-12-27, friends by volume** (owner: "If we trade a lot it gives more levels / So volume matters"): `neighbors.json` `friendship` `levels` 150, 500, 1,200, 2,500 with a figure for each level in `sell`, `buy` and `firm`; `trade.json` `growth` 500 / 1,200 / 2,500 coins, 0.75 in size and 0.35 in use a level.
- **2026-12-27, luck** (owner: "Let the magic of randomness hit, like the concept of a god seed"): `trade.json` `eager` (`chance` 0.2 a village, `pay`, `pay_cheap`, `pay_far`, `rare` = how seldom the high end is), `nests.json` `moods` and `tough_chance`, `land.json` `home_mixes` (12), `places_home` (a list to draw from) and `places_outer` 2 to 6.
- **2026-12-27, nests** (owner: "make tough nests give me more and colour code them"): `nests.json` `grades` (points of all who live there, from 0, 7, 14, 22). What a nest pays goes by its grade and no longer by where it lies.
- **2026-12-27, thick hides:** `combat.json` `hides`. All tables in [19](19_EVERY_RUN_ITS_OWN.md) §14f.
- **2026-12-27, a run that goes somewhere** (owner: "fix all"): `combat.json` `raids.danger` (level every 480 s, `tougher` 0.18, `more` 0.08, `kinds` = level that brings a kind; in real runs this replaces the minute `from` of each enemy) and `hides.steps.from`, now a danger level; `steps.json` (steps and gifts), `warden.json` `weak`, `trade.json` `swaps`, `land.json` `jobs` and `with_it`, Fight costs in `skills.json`. Tables in [19](19_EVERY_RUN_ITS_OWN.md) §15.
- **2026-12-27, every chain on its own** (owner: "more revising for how it is all connected"): recipes metal 3 scrap, tools 2 metal, steel 3 metal, bricks 3 stone → 1 (value 12, was 7), bread 3 food → 2, furniture 4 planks, powder 3 sulphur → 2, scrap melt 4 scrap → 2. Levels, weapons and skills are paid in the goods of one chain; the figures and the reasons are in [19](19_EVERY_RUN_ITS_OWN.md) §16. `skills.json` `coin_share_of`: how much of a branch coins may pay. `combat.json` weapon `marks`: what its own two marks cost.

## Strong moves, forks, steel rounds (2026-12-28, all reckoned, not played)
- With `move_every` 4 the hero hits about 15 % harder on one enemy with a machete (3 plain + 1.6), 25 % with the long rifle; against a group far more. Practice at level 2 (every 2nd) makes that 30 % and 50 %.
- Hot blood 10/16/24 % a kill, five at most: up to +120 %. Volley 60/100/150 % of a shot of every Guard; those shots take ammo as usual.
- Drill costs about what Drill and Fit Guards of the same level cost, minus a quarter. `skills.json` "gone": what a level of a skill that is gone is paid back with, in coins.
- Steel rounds: 1 steel (9 scrap) → 10 rounds, 12 s of work; worth 4 each; the town keeps 20, or 4 % of its storage. Against a thick hide a wrong gun does 35 % and with a steel round all.
- Fast +40 % pace, fine +33 % goods from the same raw goods (`sim_styles.gd`).

## Jobs by what holds things up, improving, crowds (2026-12-28, measured by bots, not played)
- `sim_autostaff.gd`: a look every 40 steps over all machines; averages of about half a minute; one person in 12 moves a minute (two where it brings twice as much) when it brings 1.25 times as much; more than 30% of a job with nothing to do counts as "brings nothing"; raw goods nobody waits for count a quarter of their value while the store has room.
- **Raw goods in a crowded store:** a quarter of the store is kept free. With less than a day left of a raw good, people who gather and yards that need nobody may now use half of that room. Before, Smelters stood still for scrap beside a Scrap yard that had stopped (free 277, scrap 8).
- **Goods made** (value, 80 seconds to 8 minutes of a made-up town without attacks, one run each, `8c2ec53` → now): 29 people 7344 → 9761, 6831 → 10979; 44 people 9686 → 15719, 9045 → 16880, 9045 → 17650. Homes without supplies about the same (79 → 84 and 227 → 215 counts).
- `masters.json` `more` 0.1, `better`: `gives` 0.05, `seconds` 240 (of one Engineer), `longer` 1.08, `share` 0.2 of the highest level's cost, `dearer` 1.08.
- `combat.json` `raids.crowd`: `of` walker and runner, `from` [2, 5, 8], `most` 40, `hp` 0.65 and `damage` 0.65 of what the one had, for all of them together. They also come in closer behind each other.
- **Attacks with and without crowds** (same towns, towers, walls and Guards; three attacks each): bodies 18 → 33, 37 → 69, 45 → 93, 62 → 100. All held both ways; ammunition 1573 → 1450 in all; buildings lost 0/0/2/1 → 0/0/1/0.

## Weapons that pay, stages, land levels (2026-12-28)
- Fast clears (`nests.json` "fast"): Weak 6 s, Strong 8, Tough 15, Deadly 22. Measured with a bot that runs from one to the next and never dies: Machete I 3 to 4 / 4 to 8 / 10 to 30 / 19 to 35 s, Machete III 2 / 2 to 4 / 5 to 14 / 8 to 17, Rifle I 4 to 7 / 5 to 7 / 10 to 20 / 18 to 39, Rifle III 2 to 3 / 3 to 4 / 3 to 7 / 8 to 9. A person is slower than that bot.
- Land price: x0.75 after a fast clear, x0.7 after a Pioneer, both together, never below 40%.
- Guns past III: 6 gun parts, x1.25 each time (`combat.json` "marks_on").
- Heat: x1.5 for 1 fuel in 60 s of work of one machine (`sim_heat.gd`). It counts as used and raises what the town wants to have of fuel.
- Trips: points +4, provisions +25%, coins +50%, one part more for each stage. Motor x1.5, then +0.3 each tier; Solar +1 person, then +0.8; Fine gauge every 3rd, 2nd, every batch, then one more each. Tower: rate x the speed of its Motor. Wagons: half of what the Motor adds. Your weapon: strong move +30% each tier.
- Land levels: Work +10% pace and +0.15 regrowth, Homes half a bed, Stores +25%, Guard +5% reach and +10% damage. First cost 10 planks 3 tools / 14 planks 4 cloth / 12 planks 6 bricks / 8 bricks 6 metal, x1.3 each time; 60 s of an Engineer, x1.12 each time.
- What happens by itself and takes goods (raising land, more Engineers at a machine, heating) makes the town keep more of them: what always stays plus one time the cost, at most an eighth of all storage for each good (`sim_chores.wish`). Extra fuel only with wood to spare.
- Measured in made-up towns with a buyer who takes all above 40 of each good but fuel, 10 minutes after 2 of settling in, two seeds, no attacks. Worth of goods taken, nothing of this on / all of it on: 6 lands 20 people 148 and 158 / 264 and 182; 12 lands 45 people 21.5k and 23.9k / 32.9k and 33.5k. Nearly all of it is the one level each land got. Heating alone +1 to 2% in the bigger town, none or slightly less in the small one (116 and 140), where the figures are small and swing.

## Prizes, materials and powers of nests (2026-12-28)
- `nests.json` `prizes`: weights goods 4, coins 2, people 2, part 2, weapon 2 (part and weapon from Strong on). Worth of a hoard 120 / 240 / 480 / 900, coins 80 / 160 / 320 / 600, people 1 to 4, parts of tier 1 / 2 / 3, weapons of mark II / III / IV.
- `materials`: level n takes 5 x (1 + 2 + ... + n). Sinew +4% walking and +6% striking each, Thick plate +8%, Burst gland +12% harm and +4% width.
- `powers`: twelve, `great` 3 (that many of the strongest nests of a land give one, whatever their grade). Over 8 lands before that rule there were 0 to 11 Deadly nests, usually 1 to 4.
- Village orders had sizes for three friend levels of five; now 80 / 140 / 200 / 260 / 320.

## Forms of weapons (2026-12-28)
- `combat.json` `forms` of each weapon: damage, reach, windup, recover, splash and `move` are factors, `arc`, `cleave`, `look`, `shots`, `ammo`, `push` take the place of the plain figure. 6 units of one material each; 50 coins for a missing unit.
- Harm a second at mark III with strong moves, `tests/forms_tests.gd`, against one / against 24 packed round the hero (plain, big, crowd): Machete 43 57 41 / 310 204 390; Spear 54 66 37 / 117 156 222; Hammer 62 81 40 / 603 327 735; Shotgun 35 44 31 / 309 194 350; Rifle 103 117 86 / 103 158 205; Long rifle 75 97 69 / 225 122 296; Grenades 112 154 73 / 525 249 858.

## Trips, each place its own thing (2026-12-28)
- Old barracks: 2 nests, danger 10, 105 s, 6 bread, 2 medicine, 3 metal; 6 gun parts, 25 coins. Rail tunnel: 3 of each material, 50 coins. Power dam: 6 steel, 6 components, 4 furniture, 80 coins. The other three as before; the practice land has the old finds (`plain`).
- A stage or an Engineer more: one part, or half as much more of goods and materials. All dangers handled: x1.5, rounded up. Not measured yet: how fast this makes a town richer; the long runs wait for the end of the audit.

## What attackers leave (2026-12-28)
- `combat.json` raids `leaves`: clean x1.5 rounded up; the lot 3 gun parts, 2 machine part, 5 nothing; gun parts 3 + strength / 20; the part one tier better every 4 danger levels. Materials as in `nests.json`, counted before a crowd is split up; those a Brood mother hatches leave nothing.
- "Bring them now" was there before and now also brings the prize sooner; it moves the clock and the danger forward as if the player had waited. Not measured yet.

## Fine goods (2026-12-28)
- `trade.json` `fine`: share of batches 2% at level 3, +0.5% a level (4.5% at 8), Master +1.5%, each improvement +0.3%, way "Fine" x1.5, 12% at most. 20 of a good at most. Weapon: up to 3 of the dearest good. Pays x2.
- So selling a good brings 2 to 12% more at most, less for goods that come two in a batch. A weapon at II saves 5 steel and 5 tools (spear, hammer, grenades: their own price) and the Master. Not measured in a long run yet.

## Skills: fewer, bigger (2026-12-28)
- `skills.json`: 74 skills with 239 levels worth 156412 coins in goods became 44 with 132 levels worth 189894 (without what goes on after level 3). A level 1 of the first row is worth about 70, level 3 of the last row 2600 to 4500. Every level makes the others 2% dearer (was 1%), 40% at most. Two levels of a skill are worth about four of the old ones. Not measured in a long run yet.
- List: up to 30% of the store of a good is brought in for the first one (`LIST_MOST`).

## The Stoneback (2026-12-29)
`data/combat.json` "stoneback": 90 health, 15 harm, 3 points (as a Stomper with 88), `crust` 6. `sim_crust.gd`: a light blow takes 1, a weapon made for blows 2, a strong move twice that; `OPEN` 2.6 s, `SOFT` 1.5; the butt of a gun 7 harm every 0.71 s. Measured (headless, standing still): machete 1.5 s to break it, butt 4.3 s. Towers and blasts: `OTHERS` a fifth goes through, the crust loses one for every 12 % of its health that it swallowed. Eight tower shots of a fifth of its health each, where one without stone takes five; from the front a Shield bearer takes more. Nothing else in the economy changed.

## Lands that add up, and the right weapon (2026-12-29)
- `data/land.json` `one_land` {price 0.7, danger 0.55}: before, a double land cost 1.25 and each of its squares counted 0.5. `bonus` {share 0.4 of each belt, `likes`: weights by kind of land}. `jobs` and `traits` hold what ONE land adds (0.1 = 10 %), `sim_land.MOST` how far all of them go together.
- Gathering: `LAND_STEP` 0.15 a land, most 1.5 (was 0.25 for a double land, most 1.0); neighbours of one kind 0.05, most 0.75 (was 0.1, 1.0). Machines: `YARD_STEP` 0.25, `HOME_STEP` 0.15 a land for the whole town (was 1.5 and 1.25 times on that land only). `OWN_REGROW` 2.0; before, land grew at 1.0 whoever owned it.
- `land.json` `steps` {at 2, 4, 7, 11, 16, 22; work 0.04}: an addend of `housing.work_bonus`. `expansion.most_steps` 6: a claim costs at most 54 wood, 32 scrap, 6 food before the factor 0.7.
- An Engineer is not sent any more to a land whose bonus is at its end for the town (`land.full`).
- **Machines that wait in a late town** (`tests/audit/haul_probe.gd`, desktop, lands 12 / 23 / 7, 24 lands, 70 buildings, 42 people, six minutes). Before: 30 / 43 / 27 % of the machines that take goods waited for them, 17 / 20 / 14 % while the goods lay in the store; Haulers idle 2 to 4 %, 5.9 of 9 carried. Two causes: walking, and `for_machines`: a further product left half of what the stores aim at (metal: hundreds). Now `workers.hauler` {carry 8 more, speed 1.3, stops 6} and `SIDE_MOST` 40: 18 / 25 / 15 % wait. A faster walk (1.5) or ordering at three quarters instead of half brought about two points more and was left out.
- `data/combat.json` `fits`: right 1.5, wrong 0.65. `habit` of each weapon. Machete `keep` 2.8 s, so that the slow Cleaver keeps its cuts. Forms for crowds: Quake hammer 0.72, Blunderbuss 0.98, Storm rifle 0.68 of the harm. Shotgun `push` 0.9 for the hero (was 2.2, still so for Guards).
- Desktop probe before the land grid changed (three Guards, nests of 60 lands): every fight won without the table of right weapons was won with it.
