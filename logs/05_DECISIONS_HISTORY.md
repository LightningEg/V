> **Superseded (2026-12-08)** by [`../design/outpost_pack/OUTPOST_MASTER.md`](../design/outpost_pack/OUTPOST_MASTER.md) and [`../logs/13_R1_EXECUTION_PLAN.md`](../logs/13_R1_EXECUTION_PLAN.md) where they disagree. Keep this file for history and detail only.

# Design decisions and milestone history
Original detailed approval record: [DECISIONS.md](../DECISIONS.md). This is a compact chronological map; later decisions supersede earlier implementation details.

## Owner-approved principles
D01 fixed elevated camera/follow; D02 stop-to-gather, explicit combat with optional auto; D03 finite single weapon/bag/armor loadout with melee fallback; D04 delivery/assignment/construction before claim, no required combat; D05 hybrid adjacent territory claims and free placement within grid; D06 stop-loss, protected reserves, healthy floor; D07 muted original low-poly industrial art; D08 provisional starting balance. Initial Windows-first was superseded by Android-first portrait after owner asked to emulate Last Stronghold. P1.1 approved bounded cache/confirmed discard, physical guided retreat, nearest eligible stationary auto-aim and surviving enemies' physical return with HP preserved. Owner asked to fix all P3 review recommendations, then P4 and whole-game coherence, P5, P6 and deep polish, then P7–P11.

| Milestone | What shipped |
|---|---|
| P0 | Godot foundation, config, generated map, bootstrap tests |
| P1 | movement, gathering/deposit, optional melee nest |
| P1.1 | cache/overflow recovery, physical retreat, target-aware combat, feedback |
| P2 | recruits, physical gather/carry/deposit, finite market and contract |
| P2m | Android-first portrait, joystick, contextual touch/HQ panel, APK |
| P3 | shared-budget upgrades, finite ammo and equipment, hybrid construction and expansion |
| P3.1 | demolition/refund, ammo locker, worker-safe routing and recovery |
| P3.2 | gold shortfall closure, region benefits, stock targets, staffed guards, versioned saves |
| P4 | finite raids, optional patrol/sites, capped injury/casualty/gate/resource losses, recovery, full coherence |
| P5 | policy trade/repair/withdrawal, bounded worker speed and objective runs, save schema 3 |
| P6 | v0.10 demo: original art/theme, map/guide/physical routes, multitouch, full live journey |
| Deep polish | v0.11: camera/locator, minimap, feedback, improved guide, layered audio, touch cancellation |
| P7 | optimized geometry, equivalent nav computation/cache, display profiles |
| P8 | adversarial ledger and save validation, interruption recovery and long simulation |
| P9 | 240 seeded model openings; kept defaults pending human playtest |
| P10 | loadout-aware visual models, worker role tints and art optimization |
| P11 | v0.20 packaged release candidate, signatures/checksums, full regression evidence |

## Historical pitfalls fixed (do not regress)
- Full bag + full stock prevented opening objective → cache, protected discard, partial transfers.
- Instant normal retreat trivialized logistics → guided return; emergency stop-loss remains instant.
- Stacked enemies and auto attacks facing away → separation and target-aware logic.
- Finite lifetime gold exhausted expansion → direct material substitution and claim-milestone offers.
- Irreversible poor placement → confirmed capacity-safe demolition.
- Blocked entrance rounding and route crossing arena → validated endpoint clearance and worker-safe grid.
- Removed depot accepted remote deposits → replan and active dropoff checks.
- Ammo capacity change after clearing arena → bounded HQ locker and optional practice.
- Empty guard post counted as defense → exclusive assignment and actual arrival.
- Stock targets filled whole HQ → reserve backpack headroom, count in-flight cargo.
- Danger before persistence → local saves moved earlier, validated backup and migration.
- Mobile overlay and stuck touch risks → independent fingers, cancellation, safe area, render checks.
- Interrupted first write and arithmetic overflow → validated orphan recovery, bounded numeric operations.

## Values requiring review
Exact tuning (prices, intervals, thresholds, role efficiency, refunds, risk rewards) is provisional within design contract. Major changes to player promise, risk caps, automation, monetization, platform, asset policy or release on main require owner approval. Do not interpret successful CI as approval of a commercial launch.


## Phase 1 decisions (owner-approved scope: SONNET_PROMPT_PHASE1.md)
- 2026-12-07 Milestone A: extracted `scripts/sim/` (SimWorld, SimWorker, SimEnemy, SimClock, commands). Recruit/Walker became views that forward to sim objects so existing tests keep their access paths. Chose a fixed 0.1 s step with an integer-microsecond accumulator (no float drift in step counts). Chose to persist each worker's remaining route in save v4 for exact continuation (legacy saves recompute it). Owner directive recorded: stress-free, plays itself, no offline simulation, all future pressure on simulated time.
- Enemy combat remains scene/hero-driven; only its state lives in the sim. Hero movement is intentionally not part of the sim.

## Phase 2 decisions
- 2026-12-07 M1: gold, treasury, market and supply contract removed; barter arrives with caravans. Raid exposure stays wood/scrap/food. The brief says "v4 → v5"; the live schema was v7 so the migration is v7 → v8.
- Removed P5 buy/sell/budget/gold-floor policy tests (the policies no longer exist); replaced by repair/keep-level, removed-command rejection and v8 migration tests (`barter_tests`).
- 2026-12-07 M2: the Workshop is now the tools station and the v0.20 ammo bench is its own building (v8 workshops migrate to ammo benches; unfinished workshop sites stay workshops). The ranged/armor gear gate accepts a workshop or an ammo bench. Well and Fishery are operated source stations (no input) rather than a new gather role. Huts are storage holders limited to their good. Building tier unlocks (Settlers/Engineers) arrive with M3; only the lab (Pioneers) and blueprints gate placement now.
- 2026-12-07 M3: housing, supplies and tiers live in `sim_housing.gd`; effective tier is derived (earned tier while supplied). Goods recruiting removed in favour of wanderers. Founders have no trait; the 15% no-bed slowdown is deferred (owner question). Smelter placement unlocks at Settlers (operation still needs Engineers; the hero can run it) to avoid a tools-for-Engineers deadlock.
- 2026-12-07 M4: night is a rest rule evaluated from work points (resource goals, stations, sites, transport endpoints) against burning lamps, cached every 10 steps; people finish their delivery before sleeping. Lamps burn at dusk, one fuel per lamp per night. Heating is stocked from the day before winter. `daynight.enabled` exists so long-run fixtures that are not about night stay readable.
- 2026-12-07 M5: routes are per-transporter data (route_def) consulted by the job board; keep rules generalised to any holder; path tiers are derived from counted steps and applied the next step (not on a timer) so saves continue identically; backpacks are gear items in an HQ store, produced by a multi-recipe workshop (recipe switch only when empty). Route/rule/backpack UI is deferred to M6 with the people panel.
- 2026-12-07 Owner decisions on the open-items list (unnumbered items take my recommendation): founders stay trait-less until after M7; no 15% bedless slowdown; smelter placement stays at Settlers; carrying speed drops to about 2.2 m/s (M7 rebalance); the top HUD is rebuilt around icons in M6; routes/rules/filters/backpacks get a Logistics tab; overnight rest in a bed heals for free; the Pioneers tier stays locked until Phase 4.
- Owner: gatherers with cargo choose a station that asks for that good over a warehouse ("depends on distance, smarter later": for now the nearest asking station always wins).
- Owner: **time is never a resource.** Progress must come from people working at a rate (stations, gatherers, builders), never from waiting on timers or gates; the player must never be made to wait. The "Settlers in about 20 minutes" and "Engineers in about 1.5 h" figures are measurements of the reference bot's efficient play (M7), not pacing gates; fast-forward (1-16x) and "run until" stay the answer to long runs. Seasons, caravan visits and the day cycle are world rhythm, never a lock on progress.

## Owner decisions of 2026-12-08 (master §2; supersede earlier entries above)
- 2026-12-08 Population: **no cap**; beds in supplied houses are the only limit (the cap of 12 is gone; implemented in M0-03). No crowd LOD, no FPS work: the owner reports lag if any.
- 2026-12-08 Fishery removed; building placement is a sandbox (any building on any owned land). Food comes from gathering and farms (M0-04).
- 2026-12-08 Night is cosmetic only and lamp posts are removed (PD-20; design decided, implementation in M0-02 is pending, see `tasks/STATUS.md`).
- 2026-12-08 Year about 46 minutes (seasons 6/6/5/6 days of 2 min, winter about 12 min); a shortage stops growth but the tier stays (PD-18, PD-19, applied in M0-01).
- 2026-12-08 Staffing: five jobs (Gatherer, Hauler, Maker, Trader, Guard) plus an optional pin; unassigned people help where stock is lowest; Camps pull Gatherers and one Camp replaces the three hut kinds.
- 2026-12-08 Caravans removed; a wanderer's line gives the direction hint. Villages open on the hero's first visit; friendship 150 / 500; trade routes are drawn Anno style (R1: route cards plus a read-only line, see `logs/13`).
- 2026-12-08 Guards are one job with roles; clearing a nest is by preparation (strength words, Guards, medicine, Retreat keeps progress). Decorations, festivals and celebrations removed. Goal of the game: expansion, no final goal.
- 2026-12-08 Nests never act on Relaxed; Drifters roam only the wilds; calm rules C1-C7 apply to every change; no spoilage ever (I11).

## Owner decisions of 2026-12-20
- 2026-12-20 **Free play:** "do not limit or tell me how to progress." On by default: no goal row, no first-steps teaching, no how-to hint lines, every bottom tab from the start and every blueprint owned. Menu → Settings → Free play turns the guided start back on (blueprints already granted stay). Costs, storage, reserves, adjacent claims and worker routes are unchanged. Supersedes the goal-row teaching of master §6.3/M2-12 and the blueprint gates for default play.
- 2026-12-20 **Art direction:** stay low-poly and make it prettier; no Minecraft or voxel style ("don't copy Minecraft art, just beautify it a little from low polygons"). Answers logs/14 Q6 only as far as "keep low-poly"; warm or bright palette is still open.
- 2026-12-20 **Gather on the move:** "I want to be able to gather resources as I am moving as long as I am in range, I want a smoother gameplay experience." The swing charges while no node is in reach and lands as soon as one comes in, so passing by gathers. Cadence stays at one swing per interval.
- 2026-12-20 **Limits are goods and blueprints only:** "I want no limits on how to play the game outside of i cannot build smth because of resource shortage or blueprints", "I want easier way to get blueprints and clearer". Owner choices: (1) every blueprint can be bought from its Build card with goods from storage (`blueprint_cost` in `data/buildings.json`; reserves and site promises stay protected; villages and frontier finds still give blueprints too); (2) the one-per-town caps on Workshop and Armoury are gone. Asked and kept for now: claim rules (fog, nest, touching land), land types (farmland, hills, meadow) and the R2-closed Gunsmith, Barracks and Armoury. (The Electronics Lab's `locked_until` field is not enforced; m2_tests checks it builds before Pioneers.)

## Owner request of 2026-12-22
- **Explain everything:** "when I open the build tab, I have no idea what things does ... what is the input, what is the output", "I have no idea what things does or what's needed from me, and I cannot plan it because I don't have information". Every building carries one `about` sentence, and the Build cards show inputs, output, rate and cost by name.
- **Warehouse and drop points:** "a bigger holding item, and then ... distribution points where I can just deposit there ... it routes things to the warehouse automatically. So I can plan my warehouse somewhere far away". Implementation choice (not stated by the owner): each Drop point has its own cart that walks real routes, so a far Warehouse costs time but no Hauler, and nothing teleports. The old store is now called Depot.
- The needs line is shown in free play. It states what is stuck and one way out; it is not a goal and nothing is gated by it (2026-12-20 rule kept).
- **Machines run themselves (approved):** "machines can be automated at like a certain level ... That would free up the population to do other stuff." Chosen: level 2 half speed, level 3 full speed.
- **Input-only hauling:** "I want hauling to be input only, output is auto deposited."
- **Simple menus:** "menus are not simple at all especially trading / Too much text that explains nothing."
- **Drop points keep their short delay:** "it takes some seconds to deposit in shared warehouse is a good system for me."
- **Slower hero:** "Slow down my character a little in terms of speed and gathering, I want the upgrades to matter." Fieldcraft now also adds walking speed (implementation choice).
- **Nearest store:** "Haulers can get material from nearest drop point or warehouse."
- **Speed matters:** "look for code optimization, I want the game to be fast." This replaces the "no FPS work" note of 2026-12-08.
- **At the machine (2026-12-22):** "I should work the closest one, and if I am there, I am speeding things up if a worker is already working on it." The hero always adds one person's work on top; leaving only takes that away, and the batch keeps its progress.
- **Next big step (2026-12-22):** "look at the biggest next improvement ... trade or combat or making things more beautiful or gameplay itself, like production chains and stuff, and just start working on it." Chosen by the assistant: comforts for Houses ("Good life"), because Bread and Clothes had no use in the town. Amounts and the 10% are first values, open for the owner's play.

- **Production goals, then looks (2026-12-22):** "start with the production goals, then beautify the plain buildings." This approves the proposal it answers: a town feast that uses several goods, and a choice for each machine (faster, or uses less). It replaces "no festivals" of 2026-12-08 for this feature only: the feast uses goods and changes how fast people work, it is not a decoration. Amounts and bonuses are first values by the assistant, open for the owner's play.

- **Orders, skills, simpler screen, walking through, speed (2026-12-22):** "pr and merge then start item 2" (item 2: villages ask for big orders with a special reward); "I want small stations allow me to go through them"; "focus on strategic decisions like focusing on production versus gathering speed versus combat versus trading, and build a better trait system, something like cyperpunk, make it expand making the production chain more valuable, because i now want to unlock x or y to do z"; "a small map on top left"; "simplify more, hide things behind a pop up"; then "a comprhensive look for code optimisation". After the plan: "go ahead and build it all, then merge". This approves the new systems. Small requests and hero training are replaced. Numbers, names and gifts are the assistant's first values, open for the owner's play.

- **Trips and land looks (2026-12-22):** "Merge it then do item 3 and 4 / Test at the end not at every round." Item 3: "Combat: expeditions that bring back things you can't make"; item 4: "Beauty: several newer buildings, like the Bakery, are still plain boxes." This approves trips and machine parts as a new system. The buildings of item 4 were already done, so the assistant took what still looked plain: nests, scrap piles, bushes, open ground and borders. Places, amounts and the three parts are first values, open for the owner's play. Tests are run once at the end of a piece of work.

## Owner decisions of 2026-12-22: the run-based game (supersede earlier entries that disagree)
- **Runs:** "I can make a run and then restart, and this is how I enjoy the game." "I dont want path, the path is the skills plus luck of what i found / The run has no end i can keep expanding to infinity but i will probably just reset." "Do not add cards ... or fixed pass." "my strategy gets formalized based on how I spend my resources." "Runs can be 20-40 minutes." "a stress-free environment, not completely stress-free."
- **Answers:** "Real attacks"; "every resource is precious"; "I want to start where I do everything then delegate overtime but quickly not like after 10 mins"; "I want the trees but access with resources or gold ... deeper unlocks is with deeper production chain"; "Break things kill people so i want guardtowers and gates"; strength grows with "Time"; "I can help, but don't have to". Remove feasts, village gifts, home comforts and the Fast or Thrifty choice.
- **Build it:** "yes merge it then build the first version." Smooth combat; "a slightly bigger attack range so skill matters"; one durable item with a slash, then guns; inventory with armour and shoes; "guards are completely different than people. People cannot be guards"; "other factions that I can recruit"; "a guard tower always comes with a person inside that does not count"; "People can die outside, but once we get inside the base, they heal back up, always"; "Items are durable, but they can be fixed using materials."
- This replaces "nobody dies", "no enemy enters your land" and the calm rules where they conflict.
- **Chosen by the assistant, open for play:** all numbers, the five kinds of Guard, 20 seconds down on your own land, Auto jobs at minute 5, HQ keeping its reserve.
- **Testing:** "Stop doing the gate test we have a lot to do we will test when I say we finished." No test runs until the owner says the work is finished; changes made without tests are named in the changelog.

- **After the first run (owner, 2026-12-22):** "I dislike that I have to fight something every 5 minutes. I want it to be random in smaller chunks. It does not have to be progressive, like 3 enemies comes from one side, 2 enemies comes from another, and then like one big wave that comes every like big interval of time." "having small enemies will encourage me to hire like at least 1 guard." "every time I buy something, the guards and gates will be pushed to the other side." "gathering is way faster than production ... The balance had 17 gatherers versus 3 makers." "I want a strip that has at least the icons of what we have." "at 30 enemies it was super laggy." This approves small groups, the rare big wave, moving walls and the strip. Half price for rebuilding, the wave every ten minutes and all numbers were chosen by the assistant.
- **Next steps (owner, 2026-12-22):** "Do all 5": difficulty and recovery, new enemies, different land each run, more weapons and towers, trade as a defence. Then "a big sweep on animation and UI again."
- **Trade (owner, 2026-12-22):** "Trading isnot easy to do at all." The page with villages, routes and rules was replaced: choose goods, Traders do the rest. **Chosen by the assistant, open for play:** a Trading post finds its first village by itself; what is kept at home is set per good.
- **Guards at home (owner, 2026-12-23):** "I want guards staying at home to run at danger to fight, make sure it does." They leave the land for it. **Chosen by the assistant, open for play:** badly hurt ones come back to heal (outside they can die for good); sleeping nests are left alone.
- **Polish round (owner, 2026-12-23):** "Do all": first ten minutes, messages, fights, big waves, end of a run, sound. **Chosen by the assistant, open for play:** the price of the first Guard; a wave that nobody hits leaves by itself (30 s + 2.2 s per point, no coins); first waves about twice as strong, late growth flatter; paying off the first wave costs about 38 coins (was about 20); cannon damage doubled; 20 % of storage stays free from gathering.
- **Second run (owner, 2026-12-23):** "The game is very addictive." "Let things grow randomly if the block is empty, outside of that remove the 3 nodes of food wood and scrap that keep reappearing." "I want the resource gathering to be one shot ... just one swing gets the tree or the food or the scrap", balanced by a faster spawn rate. The wave at a random moment every 10 to 15 minutes: "nothing at all, it just notifies that something is happening, i need to open the map to check where". Building over a resource is allowed. Walls and gates by side, not one by one. Trade "semi automated ... set how many traders and when to buy or sell in terms of price fair or not". A strip with town stock and own bag. "I don't want to actually build like 15 sawmills. I want to keep upgrading them." **Chosen by the assistant, open for play:** units per node and growing times, 10% per land, 25% on liked land, levels 4 and 5 and their prices, no goods from what is built over. A higher price for a second machine of a kind was offered and is not built.
- **Veins (owner, 2026-12-23):** "think of like multiple variations, like veins, one-on-ones, like stacks, so that it feels a little bit satisfying to like get that whole vein in once as well." **Chosen by the assistant, open for play:** the shares of each shape, one swing for the whole vein, backpack 30.
- **Edge, combined pieces, growth (owner, 2026-12-23):** "Make sure that defence can only be built at the edge of each land and preserve it for them no one can build on it." "A gate, or a tower can be built on top of the wall. So basically like they combine together." "I want the enemies to be a constant pressure on me not to expand too quickly or I will get eaten. So the enemy's goal in this game is to balance my growth." Boss prizes were turned down as added complexity. **Chosen by the assistant, open for play:** all numbers of the growth; raising a tower raises its wall too; at the end of the valley no wall is needed.
- **Chains (owner, 2026-12-23):** "group the production chain together, here is what planks evolve, here is the scrap, group them somehow together next to each other."
- **One side of one square, pieces on planned walls (owner, 2026-12-23):** "i would rather pick a specific side of the square not the entire north + the gates and other items donot work, gates and other items can stand alone or merge with the wall if a wall exist or would exist." Replaces walls by whole side. **Chosen by the assistant, open for play:** only one automatic gate for all squares that look the same way.
- **Two swings, damage, new enemies (owner, 2026-12-23):** "Lets make gathering like two hits not one then I can upgrade to one, i think currently it is too easy, I also think I am doing too much dmg." "Now you can work on bosses and new enemies." **Chosen by the assistant, open for play:** the skill and its price, weapons about a third weaker, 60% for those standing beside, guards as strong as before, which three infected and two bosses, no new prizes.
